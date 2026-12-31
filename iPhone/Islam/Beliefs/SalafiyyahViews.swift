import SwiftUI

/// Tawhid: the Oneness of Allah. The first subject of the religion, the message of every prophet,
/// and the meaning of the testimony. Placed at the head of the Salafiyyah section because everything
/// after it (shirk, kufr, bid'ah) is measured against it.
struct TawhidView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: tawḥīd is to single Allah out in everything that belongs to Him alone: in His lordship, in His worship, and in His names and attributes. It is why the messengers were sent and the meaning of “there is no deity except Allah.” Its opposite, shirk, is the one sin Allah has said He will never forgive for the one who dies upon it.")
                    ArticleRootCard("tawhid")
                    #if os(iOS)
                    ArticleFigureCard("tawhidThree").articleCardRow()
                    #endif
                }

                Section(header: ArticleHeader("WHAT IS TAWḤĪD?")) {
                    ArticleParagraph(articleMarkdown: "**Tawḥīd (تَوحِيد)** is the verbal noun of **waḥḥada**, from the root **و-ح-د**, “to make one” or “to single out.” It does not mean believing that Allah exists, nor merely that He is one in number. It means to single Him out in everything that is His right alone, and to give none of it to anyone else.")

                    ArticleParagraph(verbatim: "The word is the Prophet’s own. When he sent Muʿādh ibn Jabal (may Allah be pleased with him) to Yemen, he named tawḥīd as the first thing to be called to, before prayer and before zakāh:")
                    ScriptureQuote(hadith: "bukhari:7372", cite: "Ṣaḥīḥ al-Bukhārī 7372", arabic: 49...102, english: 12...62)

                    ArticleParagraph(verbatim: "So tawḥīd is not one topic among many. It is the foundation that everything else is built on, and it is the first thing a person is asked about and the first thing he is taught.")

                    ArticleTreeCard("Tawḥīd", arabic: "تَوحِيد", note: "Singling Allah out in everything that belongs to Him alone", branches: [
                        ArticleBranch("Ar-Rubūbiyyah", arabic: "الرُّبُوبِيَّة", "His lordship: Allah alone creates, owns, provides and controls all that happens."),
                        ArticleBranch("Al-Ulūhiyyah", arabic: "الأُلُوهِيَّة", "His worship: every act of worship belongs to Him and to no one else."),
                        ArticleBranch("Al-Asmāʾ wa-ṣ-Ṣifāt", arabic: "الأَسمَاء وَالصِّفَات", "His names and attributes: He is described as He described Himself."),
                    ])
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("WHY THE MESSENGERS CAME")) {
                        ArticleParagraph(verbatim: "Allah (Glorified and Exalted be He) states the purpose of creation itself in one verse:")
                        ScriptureQuote(quran: "51:56")

                        ArticleParagraph(verbatim: "And He states that every messenger, without exception, came with this one message:")
                        ScriptureQuote(quran: "16:36", words: 0...10)
                        ScriptureQuote(quran: "21:25")

                        ArticleParagraph(verbatim: "Allah said it to Mūsā (peace be upon him) at the first moment of his prophethood:")
                        ScriptureQuote(quran: "20:14")

                        ArticleParagraph(verbatim: "Every prophet from Nūḥ to Muḥammad (peace be upon them all) opened with the same sentence, and every nation that rejected them rejected it. The messengers differed in law; they never differed in tawḥīd.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("WHY THE MESSENGERS CAME")) {
                        ArticleParagraph(verbatim: "Allah (Glorified and Exalted be He) states the purpose of creation itself in one verse:")
                        ScriptureQuote(quran: "51:56")

                        ArticleParagraph(verbatim: "And He states that every messenger, without exception, came with this one message:")
                        ScriptureQuote(quran: "16:36", words: 0...10)

                        ArticleParagraph(verbatim: "Every prophet from Nūḥ to Muḥammad (peace be upon them all) opened with the same sentence, and every nation that rejected them rejected it. The messengers differed in law; they never differed in tawḥīd.")
                    }
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("1. TAWḤĪD AR-RUBŪBIYYAH")) {
                        ArticleParagraph(articleMarkdown: "**Tawḥīd ar-rubūbiyyah (تَوحِيد الرُّبُوبِيَّة)**, from **ر-ب-ب**, the root of **Rabb**, Lord, owner, and nurturer: Allah alone creates, owns, provides, gives life and death, and controls all that happens. Nobody shares any of it with Him.")
                        ScriptureQuote(quran: "39:62")
                        ScriptureQuote(quran: "7:54")

                        ArticleParagraph(verbatim: "Here is the point most people miss: the pagans of Makkah already believed this. They were not atheists. Allah repeatedly puts the question to them and reports their own answer:")
                        ScriptureQuote(quran: "29:61")
                        ScriptureQuote(quran: "10:31")
                        ScriptureQuote(quran: "43:87")

                        ArticleParagraph(verbatim: "Yet Allah still called them disbelievers and fought them, and their blood and wealth were not protected by that belief. Affirming the Creator, on its own, saves nobody. Iblīs affirms it. This is why a religion that only argues that God exists has not yet reached the subject.")
                        ArticleChainDiagram([
                            ArticleChainLink("The pagans of Makkah already believed in Allah’s lordship", "They were not atheists. Allah puts the question to them and reports their own answer."),
                            ArticleChainLink("Allah still called them disbelievers", "Their blood and wealth were not protected by that belief."),
                            ArticleChainLink("Affirming the Creator, on its own, saves nobody", "Iblīs affirms it."),
                        ], caption: "The point most people miss")
                        ArticleParagraph(verbatim: "It is the first of the three pillars of tawḥīd, and its proofs and what breaks it today have their own page:")
                        ArticleDoorRow(door: .article("RububiyyahView"))
                    }

                    Section(header: ArticleHeader("2. TAWḤĪD AL-ULŪHIYYAH")) {
                        ArticleParagraph(articleMarkdown: "**Tawḥīd al-ulūhiyyah (تَوحِيد الأُلُوهِيَّة)**, from **أ-ل-ه**, the root of **ilāh**, a deity, the one turned to in worship: Allah alone is worshipped. Every act of worship, outward or inward, belongs to Him and to no one else. It is also called **tawḥīd al-ʿibādah (تَوحِيد العِبَادَة)**, the tawḥīd of worship, and it is where the dispute between the prophets and their peoples always lay.")
                        ScriptureQuote(quran: "1:5")
                        ScriptureQuote(quran: "2:21")
                        ScriptureQuote(quran: "4:36", words: 1...6)
                        ScriptureQuote(quran: "17:23", words: 1...6)
                        ScriptureQuote(quran: "72:18")

                        ArticleParagraph(verbatim: "Allah commands that the whole of a life be handed over, not only its rituals:")
                        ScriptureQuote(quran: "6:162-163")

                        ArticleParagraph(verbatim: "The excuse the pagans gave is the same excuse given today, and Allah answered it:")
                        ScriptureQuote(quran: "39:3", words: 4...32)

                        ArticleParagraph(verbatim: "They did not believe their idols created anything. They believed they carried their requests upward. That is the shirk the Quran came to destroy. And this is exactly what they refused when the word of tawḥīd was put to them:")
                        ScriptureQuote(quran: "37:35-36")
                        ScriptureQuote(quran: "38:5")

                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) put the whole matter to Muʿādh (may Allah be pleased with him) in a single sentence:")
                        ScriptureQuote(hadith: "bukhari:2856", cite: "Ṣaḥīḥ al-Bukhārī 2856, Ṣaḥīḥ Muslim 30a", arabic: 40...82, english: 50...85)

                        ArticleParagraph(verbatim: "The kinds of worship, the two conditions of every deed, and how the Sunnah guards this pillar are on its own page:")
                        ArticleDoorRow(door: .article("UluhiyyahView"))
                    }

                    Section(header: ArticleHeader("3. TAWḤĪD AL-ASMĀʾ WA-Ṣ-ṢIFĀT")) {
                        ArticleParagraph(articleMarkdown: "**Tawḥīd al-asmāʾ wa-ṣ-Ṣifāt (تَوحِيد الأَسمَاء وَالصِّفَات)**, the tawḥīd of the names and attributes: Allah is described the way He described Himself and the way His Messenger (peace be upon him) described Him, without denying any of it, without twisting its meaning, without asking how, and without likening Him to His creation.")
                        ScriptureQuote(quran: "7:180", words: 0...9)
                        ScriptureQuote(quran: "42:11", words: 13...18)

                        ArticleParagraph(verbatim: "That one verse holds the whole rule: “There is nothing like unto Him” denies any resemblance, and “the Hearing, the Seeing” affirms real attributes. Whoever denies the attributes has contradicted the second half; whoever likens Him to creation has contradicted the first. Sūrah al-Ikhlāṣ states it in four verses, which is why the Prophet (peace be upon him) said it equals a third of the Quran:")
                        ScriptureQuote(quran: "112:1-4")
                        ScriptureQuote(hadith: "bukhari:5015", cite: "Ṣaḥīḥ al-Bukhārī 5015", arabic: 49...53, english: 50...72)

                        ArticleParagraph(verbatim: "A man used to end every rakʿah with it, and when the Prophet (peace be upon him) asked why, he said it is the description of the Most Merciful and he loved to recite it:")
                        ScriptureQuote(hadith: "bukhari:7375", cite: "Ṣaḥīḥ al-Bukhārī 7375", arabic: 95...98, english: 94...99)

                        // Imam Malik's rule (Abu, 2026-11-24: "mention imam malik quote in bidah too and other
                        // salafiyyah stuff if it works").
                        ArticleParagraph(verbatim: "Imām Mālik (may Allah have mercy on him) gave the rule for every attribute when a man asked him how Allah rose over the Throne:")
                        ScriptureQuote(text: "“The rising is not unknown, the ‘how’ is not comprehensible, believing in it is obligatory, and asking about it is an innovation” (al-Bayhaqī, al-Asmāʾ wa-ṣ-Ṣifāt 867; al-Lālakāʾī 664).", arabic: "الِاستِوَاءُ غَيرُ مَجهُولٍ، وَالكَيفُ غَيرُ مَعقُولٍ، وَالإِيمَانُ بِهِ وَاجِبٌ، وَالسُّؤَالُ عَنهُ بِدعَةٌ", dimmed: true)
                        ArticleParagraph(verbatim: "The meaning is known and the how is not: the Salaf affirmed what the word says and left its manner to Allah, in the rising and in every other attribute. The rules they walked by, the four errors, and Allah’s being above His creation are on this pillar’s own page:")
                        ArticleDoorRow(door: .article("AsmaSifatView"))
                    }

                    Section(header: ArticleHeader("WHERE THE THREE CATEGORIES COME FROM")) {
                        ArticleParagraph(verbatim: "The three headings are not a new creed and nobody claims they were revealed as a list. They are a description of what the Quran itself contains, arrived at by gathering its verses, exactly as “the five pillars” is a description of a hadith and “the sciences of hadith” is a description of the Sunnah. One verse carries all three at once:")
                        ScriptureQuote(quran: "19:65")

                        ArticleParagraph(verbatim: "“Lord of the heavens and the earth” is rubūbiyyah; “so worship Him” is ulūhiyyah; “Do you know of any similarity to Him?” is the names and attributes. Sūrat al-Fātiḥah does the same: “Lord of the worlds” is the first, “It is You we worship” is the second, “the Entirely Merciful, the Especially Merciful” is the third.")

                        ArticleTableCard("The three categories in the Quran", columns: ["Category", "Quran 19:65", "Sūrat al-Fātiḥah"], rows: [
                            ["Rubūbiyyah", "“Lord of the heavens and the earth”", "“Lord of the worlds”"],
                            ["Ulūhiyyah", "“so worship Him”", "“It is You we worship”"],
                            ["Names and attributes", "“Do you know of any similarity to Him?”", "“the Entirely Merciful, the Especially Merciful”"],
                        ])

                        ArticleParagraph(verbatim: "The division is reported from the Salaf in meaning long before it was a heading: Ibn ʿAbbās, Mujāhid and others read the pagans’ own admission of the Creator against their refusal to worship Him alone, which is the whole point of the distinction. Ibn Jarīr aṭ-Ṭabarī, Ibn Baṭṭah, Ibn ʿAbd al-Barr and Ibn Taymiyyah all argue on exactly this basis, and Ibn al-Qayyim set it out in Madārij as-Sālikīn. What matters is that the meaning is Quranic, however it is arranged.")
                    }

                    Section(header: ArticleHeader("THE WORD: LĀ ILĀHA ILLĀ LLĀH")) {
                        ArticleParagraph(articleMarkdown: "**Lā ilāha illā llāh (لَا إِلَٰهَ إِلَّا اللَّه)** is not “there is no god but God.” **Ilāh** means the one who is worshipped, so the sentence is: there is nothing rightly worshipped except Allah. It has two halves: **nafy (نَفي)**, negation, “there is no deity,” which rejects everything worshipped besides Him; and **ithbāt (إِثبَات)**, affirmation, “except Allah,” which gives all of it back to Him alone.")

                        ArticleVersus(ArticleVersus.Side("Nafy: negation", arabic: "نَفي", caption: "“There is no deity” rejects everything worshipped besides Allah."),
                                      ArticleVersus.Side("Ithbāt: affirmation", arabic: "إِثبَات", caption: "“Except Allah” gives all worship back to Him alone."), quranic: false)

                        ArticleParagraph(verbatim: "Ibrāhīm (peace be upon him) said it as both halves, and Allah called it the word he left behind him:")
                        ScriptureQuote(quran: "43:26-28")

                        ArticleParagraph(verbatim: "Allah made the rejection of false objects of worship part of the handhold itself:")
                        ScriptureQuote(quran: "2:256", words: 9...20)

                        ArticleParagraph(verbatim: "And He commanded knowledge of it before He commanded anything else of it:")
                        ScriptureQuote(quran: "47:19", words: 0...7)
                    }

                    Section(header: ArticleHeader("THE CONDITIONS OF THE TESTIMONY")) {
                        ArticleParagraph(verbatim: "The scholars gathered from the Quran and the Sunnah the conditions without which the word is only a sound on the tongue. They are not extra duties added to it; each one is a verse.")

                        ArticleParagraph(articleMarkdown: "**1. Knowledge (عِلم)** of what it negates and what it affirms, the opposite of ignorance:")
                        ScriptureQuote(quran: "47:19", words: 0...5)

                        ArticleParagraph(articleMarkdown: "**2. Certainty (يَقِين)**, the opposite of doubt:")
                        ScriptureQuote(quran: "49:15")

                        ArticleParagraph(articleMarkdown: "**3. Acceptance (قَبُول)**, the opposite of rejection. The pagans understood the word and refused it:")
                        ScriptureQuote(quran: "37:35")

                        ArticleParagraph(articleMarkdown: "**4. Submission (إِنقِيَاد)**, the opposite of leaving it unacted upon:")
                        ScriptureQuote(quran: "31:22", words: 1...11)

                        ArticleParagraph(articleMarkdown: "**5. Truthfulness (صِدق)**, the opposite of hypocrisy:")
                        ScriptureQuote(quran: "29:2-3")

                        ArticleParagraph(articleMarkdown: "**6. Sincerity (إِخلَاص)**, the opposite of showing off:")
                        ScriptureQuote(quran: "98:5")

                        ArticleParagraph(articleMarkdown: "**7. Love (مَحَبَّة)** of it and of its people, the opposite of hating what it requires:")
                        ScriptureQuote(quran: "2:165", words: 0...15)

                        ArticleParagraph(verbatim: "Wahb ibn Munabbih (may Allah have mercy on him) was asked whether the key to Paradise is not “there is no deity except Allah,” and he answered: “Yes, but every key has teeth. If you come with a key that has teeth, it will open for you; if not, it will not open” (mentioned by al-Bukhārī without a chain in the Book of Funerals, in the chapter heading over Ṣaḥīḥ al-Bukhārī 1237). The conditions are those teeth.")

                        ArticleTableCard("The seven conditions of the testimony", columns: ["Condition", "The opposite of"], rows: [
                            ["Knowledge", "Ignorance"],
                            ["Certainty", "Doubt"],
                            ["Acceptance", "Rejection"],
                            ["Submission", "Leaving it unacted upon"],
                            ["Truthfulness", "Hypocrisy"],
                            ["Sincerity", "Showing off"],
                            ["Love", "Hating what it requires"],
                        ], note: "The scholars gathered them from the Quran and the Sunnah; each one is a verse.")
                    }

                    Section(header: ArticleHeader("WHAT TAWḤĪD EARNS")) {
                        ArticleParagraph(verbatim: "Allah promised safety and guidance to the one whose faith is unmixed with shirk:")
                        ScriptureQuote(quran: "6:82")

                        ArticleParagraph(verbatim: "Ibn Masʿūd (may Allah be pleased with him) reports the promise in the plainest terms:")
                        ScriptureQuote(hadith: "bukhari:6683", cite: "Ṣaḥīḥ al-Bukhārī 6683", arabic: 32...49, english: 12...62)
                        ScriptureQuote(hadith: "muslim:26a", cite: "Ṣaḥīḥ Muslim 26a", arabic: 43...53, english: 15...29)

                        ArticleParagraph(verbatim: "And no one who carried it, however little he carried with it, remains in the Fire forever:")
                        ScriptureQuote(hadith: "bukhari:44", cite: "Ṣaḥīḥ al-Bukhārī 44", arabic: 20...64, english: 4...100)

                        ArticleParagraph(verbatim: "ʿUbādah ibn aṣ-Ṣāmit (may Allah be pleased with him) narrates the fullest form of the promise:")
                        ScriptureQuote(hadith: "bukhari:3435", cite: "Ṣaḥīḥ al-Bukhārī 3435", arabic: 34...71, english: 4...81)

                        ArticleParagraph(verbatim: "But the Prophet (peace be upon him) forbade Muʿādh to announce this to the people so that they would not rely on it and abandon deeds (Ṣaḥīḥ al-Bukhārī 128). The promise is for the one who realises the word, not for the one who leans on it.")
                        ScriptureQuote(hadith: "bukhari:128", cite: "Ṣaḥīḥ al-Bukhārī 128, Ṣaḥīḥ Muslim 32", arabic: 56...90, english: 50...114)

                        ArticleParagraph(verbatim: "And the seventy thousand who enter Paradise without reckoning are described by their tawḥīd, not by the volume of their worship:")
                        ScriptureQuote(hadith: "muslim:220a", cite: "Ṣaḥīḥ Muslim 220", arabic: 220...230, english: 410...435)
                        #if os(iOS)
                        ArticleFigureCard("faithWeights")
                        #endif
                    }

                    Section(header: ArticleHeader("WHAT BREAKS IT: SHIRK")) {
                        ArticleParagraph(articleMarkdown: "**Shirk (شِرك)**, from **ش-ر-ك**, to share or make a partner, is to give any of Allah’s right to another. Major shirk takes a person out of Islam, and if he dies upon it there is no forgiveness:")
                        ScriptureQuote(quran: "4:48", words: 0...12)
                        ScriptureQuote(quran: "5:72", words: 18...32)

                        ArticleParagraph(verbatim: "It destroys the deeds that went before it, even those of a prophet had he fallen into it:")
                        ScriptureQuote(quran: "39:65", words: 7...10)
                        ScriptureQuote(quran: "6:88", words: 9...15)

                        ArticleParagraph(verbatim: "Luqmān’s first counsel to his son was against it, and Allah called it the greatest injustice:")
                        ScriptureQuote(quran: "31:13", words: 6...13)

                        ArticleParagraph(verbatim: "Those called upon besides Allah own nothing and hear nothing:")
                        ScriptureQuote(quran: "35:13", words: 20...27)
                        ScriptureQuote(quran: "46:5-6")

                        ArticleParagraph(articleMarkdown: "**Minor shirk (الشِّرك الأَصغَر)** does not take a person out of Islam but is more serious than any major sin, and the Prophet (peace be upon him) feared it for his nation more than he feared the Dajjāl:")
                        ScriptureQuote(hadith: "ibnmajah:4204", cite: "Sunan Ibn Mājah 4204; graded ḥasan by al-Albānī", arabic: 44...74, english: 18...58)
                        ScriptureQuote(hadith: "muslim:2985", cite: "Ṣaḥīḥ Muslim 2985", arabic: 34...51, english: 0...36)

                        ArticleParagraph(verbatim: "It also includes swearing by other than Allah, and speech that puts a creature alongside the Creator:")
                        ScriptureQuote(hadith: "tirmidhi:1535", cite: "Jāmiʿ at-Tirmidhī 1535; graded Ṣaḥīḥ by al-Albānī", arabic: 41...48, english: 31...42)
                        ScriptureQuote(hadith: "ibnmajah:2117", cite: "Sunan Ibn Mājah 2117; graded ḥasan ṣaḥīḥ by al-Albānī", arabic: 30...46, english: 0...29)

                        ArticleTreeCard("Shirk", arabic: "شِرك", note: "To give any of Allah’s right to another", branches: [
                            ArticleBranch("Major shirk", arabic: "الشِّرك الأَكبَر", "Takes a person out of Islam. If he dies upon it there is no forgiveness."),
                            ArticleBranch("Minor shirk", arabic: "الشِّرك الأَصغَر", "Does not take a person out of Islam, but is more serious than any major sin."),
                        ])

                        ArticleParagraph(verbatim: "The full treatment of shirk, its forms today, and its cure is on the Shirk page.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("1. TAWḤĪD AR-RUBŪBIYYAH")) {
                        ArticleParagraph(articleMarkdown: "**Tawḥīd ar-rubūbiyyah (تَوحِيد الرُّبُوبِيَّة)**, from **ر-ب-ب**, the root of **Rabb**, Lord, owner, and nurturer: Allah alone creates, owns, provides, gives life and death, and controls all that happens. Nobody shares any of it with Him.")
                        ScriptureQuote(quran: "39:62")

                        ArticleParagraph(verbatim: "Here is the point most people miss: the pagans of Makkah already believed this. They were not atheists. Allah repeatedly puts the question to them and reports their own answer:")
                        ScriptureQuote(quran: "29:61")

                        ArticleParagraph(verbatim: "Yet Allah still called them disbelievers and fought them, and their blood and wealth were not protected by that belief. Affirming the Creator, on its own, saves nobody. Iblīs affirms it. This is why a religion that only argues that God exists has not yet reached the subject.")
                        ArticleChainDiagram([
                            ArticleChainLink("The pagans of Makkah already believed in Allah’s lordship", "They were not atheists. Allah puts the question to them and reports their own answer."),
                            ArticleChainLink("Allah still called them disbelievers", "Their blood and wealth were not protected by that belief."),
                            ArticleChainLink("Affirming the Creator, on its own, saves nobody", "Iblīs affirms it."),
                        ], caption: "The point most people miss")
                        ArticleParagraph(verbatim: "It is the first of the three pillars of tawḥīd, and its proofs and what breaks it today have their own page:")
                        ArticleDoorRow(door: .article("RububiyyahView"))
                    }

                    Section(header: ArticleHeader("2. TAWḤĪD AL-ULŪHIYYAH")) {
                        ArticleParagraph(articleMarkdown: "**Tawḥīd al-ulūhiyyah (تَوحِيد الأُلُوهِيَّة)**, from **أ-ل-ه**, the root of **ilāh**, a deity, the one turned to in worship: Allah alone is worshipped. Every act of worship, outward or inward, belongs to Him and to no one else. It is also called **tawḥīd al-ʿibādah (تَوحِيد العِبَادَة)**, the tawḥīd of worship, and it is where the dispute between the prophets and their peoples always lay.")
                        ScriptureQuote(quran: "1:5")
                        ScriptureQuote(quran: "72:18")

                        ArticleParagraph(verbatim: "The excuse the pagans gave is the same excuse given today, and Allah answered it:")
                        ScriptureQuote(quran: "39:3", words: 4...32)

                        ArticleParagraph(verbatim: "They did not believe their idols created anything. They believed they carried their requests upward. That is the shirk the Quran came to destroy.")

                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) put the whole matter to Muʿādh (may Allah be pleased with him) in a single sentence:")
                        ScriptureQuote(hadith: "bukhari:2856", cite: "Ṣaḥīḥ al-Bukhārī 2856, Ṣaḥīḥ Muslim 30a", arabic: 40...82, english: 50...85)

                        ArticleParagraph(verbatim: "The kinds of worship, the two conditions of every deed, and how the Sunnah guards this pillar are on its own page:")
                        ArticleDoorRow(door: .article("UluhiyyahView"))
                    }

                    Section(header: ArticleHeader("3. TAWḤĪD AL-ASMĀʾ WA-Ṣ-ṢIFĀT")) {
                        ArticleParagraph(articleMarkdown: "**Tawḥīd al-asmāʾ wa-ṣ-Ṣifāt (تَوحِيد الأَسمَاء وَالصِّفَات)**, the tawḥīd of the names and attributes: Allah is described the way He described Himself and the way His Messenger (peace be upon him) described Him, without denying any of it, without twisting its meaning, without asking how, and without likening Him to His creation.")
                        ScriptureQuote(quran: "42:11", words: 13...18)

                        ArticleParagraph(verbatim: "That one verse holds the whole rule: “There is nothing like unto Him” denies any resemblance, and “the Hearing, the Seeing” affirms real attributes. Whoever denies the attributes has contradicted the second half; whoever likens Him to creation has contradicted the first.")

                        ArticleParagraph(verbatim: "Imām Mālik (may Allah have mercy on him) gave the rule for every attribute when a man asked him how Allah rose over the Throne:")
                        ScriptureQuote(text: "“The rising is not unknown, the ‘how’ is not comprehensible, believing in it is obligatory, and asking about it is an innovation” (al-Bayhaqī, al-Asmāʾ wa-ṣ-Ṣifāt 867; al-Lālakāʾī 664).", arabic: "الِاستِوَاءُ غَيرُ مَجهُولٍ، وَالكَيفُ غَيرُ مَعقُولٍ، وَالإِيمَانُ بِهِ وَاجِبٌ، وَالسُّؤَالُ عَنهُ بِدعَةٌ", dimmed: true)
                        ArticleParagraph(verbatim: "The meaning is known and the how is not: the Salaf affirmed what the word says and left its manner to Allah, in the rising and in every other attribute. The rules they walked by, the four errors, and Allah’s being above His creation are on this pillar’s own page:")
                        ArticleDoorRow(door: .article("AsmaSifatView"))
                    }

                    Section(header: ArticleHeader("THE WORD: LĀ ILĀHA ILLĀ LLĀH")) {
                        ArticleParagraph(articleMarkdown: "**Lā ilāha illā llāh (لَا إِلَٰهَ إِلَّا اللَّه)** is not “there is no god but God.” **Ilāh** means the one who is worshipped, so the sentence is: there is nothing rightly worshipped except Allah. It has two halves: **nafy (نَفي)**, negation, “there is no deity,” which rejects everything worshipped besides Him; and **ithbāt (إِثبَات)**, affirmation, “except Allah,” which gives all of it back to Him alone.")

                        ArticleVersus(ArticleVersus.Side("Nafy: negation", arabic: "نَفي", caption: "“There is no deity” rejects everything worshipped besides Allah."),
                                      ArticleVersus.Side("Ithbāt: affirmation", arabic: "إِثبَات", caption: "“Except Allah” gives all worship back to Him alone."), quranic: false)

                        ArticleParagraph(verbatim: "Ibrāhīm (peace be upon him) said it as both halves, and Allah called it the word he left behind him:")
                        ScriptureQuote(quran: "43:26-28")
                    }

                    Section(header: ArticleHeader("THE CONDITIONS OF THE TESTIMONY")) {
                        ArticleParagraph(verbatim: "The scholars gathered from the Quran and the Sunnah the conditions without which the word is only a sound on the tongue. They are not extra duties added to it; each one is a verse.")
                        ArticleParagraph(articleMarkdown: "They are seven: **knowledge (عِلم)** of what it negates and what it affirms, the opposite of ignorance; **certainty (يَقِين)**, the opposite of doubt; **acceptance (قَبُول)**, the opposite of rejection; **submission (إِنقِيَاد)**, the opposite of leaving it unacted upon; **truthfulness (صِدق)**, the opposite of hypocrisy; **sincerity (إِخلَاص)**, the opposite of showing off; and **love (مَحَبَّة)** of it and of its people, the opposite of hating what it requires. Of certainty Allah says:")
                        ScriptureQuote(quran: "49:15")

                        ArticleParagraph(verbatim: "Wahb ibn Munabbih (may Allah have mercy on him) was asked whether the key to Paradise is not “there is no deity except Allah,” and he answered: “Yes, but every key has teeth. If you come with a key that has teeth, it will open for you; if not, it will not open” (mentioned by al-Bukhārī without a chain in the Book of Funerals, in the chapter heading over Ṣaḥīḥ al-Bukhārī 1237). The conditions are those teeth.")

                        ArticleTableCard("The seven conditions of the testimony", columns: ["Condition", "The opposite of"], rows: [
                            ["Knowledge", "Ignorance"],
                            ["Certainty", "Doubt"],
                            ["Acceptance", "Rejection"],
                            ["Submission", "Leaving it unacted upon"],
                            ["Truthfulness", "Hypocrisy"],
                            ["Sincerity", "Showing off"],
                            ["Love", "Hating what it requires"],
                        ], note: "The scholars gathered them from the Quran and the Sunnah; each one is a verse.")
                    }

                    Section(header: ArticleHeader("WHAT TAWḤĪD EARNS")) {
                        ArticleParagraph(verbatim: "Allah promised safety and guidance to the one whose faith is unmixed with shirk:")
                        ScriptureQuote(quran: "6:82")

                        ArticleParagraph(verbatim: "And the Prophet (peace be upon him) gave the promise in the plainest terms:")
                        ScriptureQuote(hadith: "muslim:26a", cite: "Ṣaḥīḥ Muslim 26a", arabic: 43...53, english: 15...29)

                        ArticleParagraph(verbatim: "But the Prophet (peace be upon him) forbade Muʿādh to announce this to the people so that they would not rely on it and abandon deeds (Ṣaḥīḥ al-Bukhārī 128). The promise is for the one who realises the word, not for the one who leans on it.")
                        ScriptureQuote(hadith: "bukhari:128", cite: "Ṣaḥīḥ al-Bukhārī 128, Ṣaḥīḥ Muslim 32", arabic: 56...90, english: 50...114)
                        #if os(iOS)
                        ArticleFigureCard("faithWeights")
                        #endif
                    }

                    Section(header: ArticleHeader("WHAT BREAKS IT: SHIRK")) {
                        ArticleParagraph(articleMarkdown: "**Shirk (شِرك)**, from **ش-ر-ك**, to share or make a partner, is to give any of Allah’s right to another. Major shirk takes a person out of Islam, and if he dies upon it there is no forgiveness:")
                        ScriptureQuote(quran: "4:48", words: 0...12)

                        ArticleParagraph(verbatim: "Luqmān’s first counsel to his son was against it, and Allah called it the greatest injustice:")
                        ScriptureQuote(quran: "31:13", words: 6...13)

                        ArticleParagraph(articleMarkdown: "**Minor shirk (الشِّرك الأَصغَر)** does not take a person out of Islam but is more serious than any major sin, and the Prophet (peace be upon him) feared it for his nation more than he feared the Dajjāl:")
                        ScriptureQuote(hadith: "ibnmajah:4204", cite: "Sunan Ibn Mājah 4204; graded ḥasan by al-Albānī", arabic: 44...74, english: 18...58)

                        ArticleTreeCard("Shirk", arabic: "شِرك", note: "To give any of Allah’s right to another", branches: [
                            ArticleBranch("Major shirk", "Takes a person out of Islam. If he dies upon it there is no forgiveness."),
                            ArticleBranch("Minor shirk", "Does not take a person out of Islam, but is more serious than any major sin."),
                        ])

                        ArticleParagraph(verbatim: "The full treatment of shirk, its forms today, and its cure is on the Shirk page.")
                    }
                }

                Section(header: ArticleHeader("HOW TO GUARD IT")) {
                    ArticleParagraph(verbatim: "Learn it, because a person cannot avoid what he cannot recognise; the Prophet (peace be upon him) made tawḥīd the heart of thirteen years of calling in Makkah before most of the detailed law came down in Madinah. Ask Allah for it, as Ibrāhīm (peace be upon him) did after a lifetime upon it: “And keep me and my sons away from worshipping idols” (Quran 14:35). Guard the means, because shirk never begins as shirk; it begins as exaggeration in a righteous man. And say often the words the Prophet (peace be upon him) taught Abū Bakr for it, promising that the little and the much of it would leave the one who says them: “O Allah, I seek refuge in You from associating anything with You knowingly, and I seek Your forgiveness for what I do not know” (al-Adab al-Mufrad 716; graded Ṣaḥīḥ by al-Albānī).")
                    ScriptureQuote(quran: "14:35")

                    ArticleChecklist([
                        "**Learn it:** a person cannot avoid what he cannot recognise.",
                        "**Ask Allah for it,** as Ibrāhīm did after a lifetime upon it.",
                        "**Guard the means:** shirk never begins as shirk; it begins as exaggeration in a righteous man.",
                        "**Say often** the words the Prophet ﷺ taught Abū Bakr, seeking refuge in Allah from associating anything with Him.",
                    ], title: "How to guard tawḥīd")
                    #if os(iOS)
                    ArticleFigureCard("tawhidFirst")
                    #endif
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Is it enough to believe that God exists?**")
                        ArticleParagraph(verbatim: "No, and this is the point the Quran makes against the pagans again and again. They affirmed that Allah created, provided, and controlled, and Allah still called them disbelievers (Quran 29:61, 43:87, quoted above). Belief in a Creator is where tawḥīd begins, not where it ends. What is asked is that He alone be worshipped.")

                        ArticleParagraph(articleMarkdown: "**Why is shirk the one unforgivable sin?**")
                        ArticleParagraph(verbatim: "Because it is not a failure of obedience but a denial of who Allah is: it gives what belongs to the Creator to a creature. Every other sin admits Allah’s right and falls short of it. Allah does forgive it when a person repents in this life, however great it was, for He says of all sins that He “forgives all sins” to those who turn back (Quran 39:53); what is not forgiven is dying upon it (Quran 4:48).")
                        ScriptureQuote(quran: "39:53", words: 12...16)

                        ArticleParagraph(articleMarkdown: "**Are the three categories of tawḥīd an innovation?**")
                        ArticleParagraph(verbatim: "No. A bidʿah is an invented act of worship, not a way of arranging what the Quran already says. The three are a summary, in the way that the five pillars, the six pillars of īmān, and the categories of hadith are summaries. Every one of the three is in the texts, and one verse holds all three (Quran 19:65, quoted above). What is asked of anyone who objects to the arrangement is whether he affirms the content: that Allah alone creates, that Allah alone is worshipped, and that His names and attributes are His as He said them.")

                        ArticleParagraph(articleMarkdown: "**If someone says the shahādah, is he a Muslim?**")
                        ArticleParagraph(verbatim: "Yes, he enters Islam by it and is treated as a Muslim, and his blood and property are protected. But saying it while doing what breaks it is like a key with no teeth: the hypocrites said it (Quran 63:1) and Allah placed them in the lowest depth of the Fire (Quran 4:145). So the word is the door, and living by it is the road.")
                        ScriptureQuote(quran: "63:1")
                        ScriptureQuote(quran: "4:145", words: 0...6)

                        ArticleParagraph(articleMarkdown: "**Is calling on a prophet or a saint really shirk? I am only asking them to ask Allah for me.**")
                        ArticleParagraph(verbatim: "That is exactly the excuse the pagans gave, in their own words as Allah reports them: “We only worship them that they may bring us nearer to Allah in position” (Quran 39:3, quoted above). They did not believe their idols created anything. Duʿāʾ is worship, and the Prophet (peace be upon him) said so (Sunan Abī Dāwūd 1479; Jāmiʿ at-Tirmidhī 2969; graded Ṣaḥīḥ by al-Albānī), so directing it to anyone besides Allah gives an act of worship to other than Him. Asking a living person, present and able, to make duʿāʾ for you is a different matter entirely and is a Sunnah.")
                        ScriptureQuote(hadith: "abudawud:1479", cite: "Sunan Abī Dāwūd 1479; graded Ṣaḥīḥ by al-Albānī", arabic: 25...33, english: 0...23)
                        ScriptureQuote(hadith: "tirmidhi:2969", cite: "Jāmiʿ at-Tirmidhī 2969; graded Ṣaḥīḥ by al-Albānī", arabic: 33...35, english: 33...37)

                        ArticleParagraph(articleMarkdown: "**Does a person’s tawḥīd increase and decrease?**")
                        ArticleParagraph(verbatim: "Yes. Ahl as-Sunnah hold that faith increases with obedience and decreases with sin, and tawḥīd is its heart. Two people may say the same sentence and be worlds apart in their realisation of it. The seventy thousand who enter without reckoning are distinguished by the completeness of their reliance (Ṣaḥīḥ Muslim 220, quoted above), not by a different testimony.")

                        ArticleParagraph(articleMarkdown: "**What is the difference between tawḥīd and simply being a good person?**")
                        ArticleParagraph(verbatim: "Good character is commanded and rewarded, and it is part of the religion. But deeds are accepted on the condition of tawḥīd: Allah says that even a prophet’s works would be worthless with shirk (Quran 39:65, quoted above), and that He will turn to scattered dust the deeds of those who disbelieved (Quran 25:23). Tawḥīd is not one virtue among others; it is the condition on which the others are accepted.")
                        ScriptureQuote(quran: "25:23")

                        ArticleParagraph(articleMarkdown: "**Is asking Allah by His names the same as tawassul through a person?**")
                        ArticleParagraph(verbatim: "No. Allah commanded the first: “And to Allah belong the best names, so invoke Him by them” (Quran 7:180, quoted above). Asking Allah by His names, by one’s own faith and righteous deeds, or by the duʿāʾ of a living righteous person are all established. Calling on the dead, or asking them to carry a request, is not established from anyone and is the substance of what the pagans did. The details are on the Shirk page.")

                        ArticleParagraph(articleMarkdown: "**Did the Companions need this subject explained?**")
                        ArticleParagraph(verbatim: "They were Arabs who knew what ilāh meant in their language, so when they heard “there is no deity except Allah” they knew at once that it demanded they leave their idols, which is why they fought it (Quran 38:5, quoted above). Later generations, further from the language and nearer to the graves of the righteous, needed it explained again. That is why the scholars wrote whole books on this one word.")

                        ArticleParagraph(articleMarkdown: "**Where do I start if I want to learn this properly?**")
                        ArticleParagraph(verbatim: "With al-Uṣūl ath-Thalāthah of Muḥammad ibn ʿAbd al-Wahhāb (may Allah have mercy on him): the three questions every person is asked, in a few pages. Then Kitāb at-Tawḥīd of the same author, which is sixty-six chapters of nothing but Quran, hadith, and the statements of the Salaf, and then al-Qawāʿid al-Arbaʿ and Kashf ash-Shubuhāt, and al-ʿAqīdah al-Wāsiṭiyyah of Ibn Taymiyyah. Read them with the explanations of Ibn Bāz and Ibn al-ʿUthaymīn (may Allah have mercy on them), and with a teacher if you can find one.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Is calling on a prophet or a saint really shirk? I am only asking them to ask Allah for me.**")
                        ArticleParagraph(verbatim: "That is exactly the excuse the pagans gave, in their own words as Allah reports them: “We only worship them that they may bring us nearer to Allah in position” (Quran 39:3, quoted above). They did not believe their idols created anything. Duʿāʾ is worship, and the Prophet (peace be upon him) said so (Sunan Abī Dāwūd 1479; Jāmiʿ at-Tirmidhī 2969; graded Ṣaḥīḥ by al-Albānī), so directing it to anyone besides Allah gives an act of worship to other than Him. Asking a living person, present and able, to make duʿāʾ for you is a different matter entirely and is a Sunnah.")
                        ScriptureQuote(hadith: "abudawud:1479", cite: "Sunan Abī Dāwūd 1479; graded Ṣaḥīḥ by al-Albānī", arabic: 25...33, english: 0...23)
                        ScriptureQuote(hadith: "tirmidhi:2969", cite: "Jāmiʿ at-Tirmidhī 2969; graded Ṣaḥīḥ by al-Albānī", arabic: 33...35, english: 33...37)
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Tawḥīd is to single Allah out in His lordship, His worship, and His names and attributes. Every messenger came with it, the pagans of Makkah accepted the first part and were fought over the second, and the whole of the religion is either a fulfilment of it or a protection of it. Say the word, learn what it negates and what it affirms, act on it, and guard it from everything that competes with Allah in the heart.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Tawḥīd (تَوحِيد)**: the verbal noun of **waḥḥada**, from **و-ح-د**, to make one, to single out. To single Allah out in everything that is His alone. Its opposite is **shirk**.")

                        ArticleParagraph(articleMarkdown: "**Rabb (رَبّ)**: from **ر-ب-ب**, to own, nurture, and bring to completion. It is not simply “lord”: it carries owner, sustainer, and the one who raises a thing stage by stage until it is complete. Hence **rubūbiyyah (رُبُوبِيَّة)**, Allah’s exclusive lordship over creating, owning, providing and disposing.")

                        ArticleParagraph(articleMarkdown: "**Ilāh (إِلَٰه)**: from **أ-ل-ه**, to turn to in longing and need, and from it **ulūhiyyah (أُلُوهِيَّة)**. An ilāh is the one worshipped, not merely a powerful being, which is why “there is no deity except Allah” means there is nothing rightly worshipped except Him. Al-Ilāh with the article became **Allah (اللَّه)**, His proper name, which no created thing has ever borne (Quran 19:65).")

                        ArticleParagraph(articleMarkdown: "**ʿIbādah (عِبَادَة)**: from **ع-ب-د**, to submit and humble oneself; a paved road is called **muʿabbad** because it is made smooth underfoot. Ibn Taymiyyah’s definition in al-ʿUbūdiyyah is the one the scholars use: “a comprehensive name for everything Allah loves and is pleased with, of statements and actions, inward and outward.” So duʿāʾ, fear, hope, reliance, vowing, sacrifice, bowing and asking for rescue are all worship, and directing any of them to other than Allah is shirk.")

                        ArticleParagraph(articleMarkdown: "**Shirk (شِرك)**: from **ش-ر-ك**, to share or associate. **Major shirk (الشِّرك الأَكبَر)** takes a person out of Islam; **minor shirk (الشِّرك الأَصغَر)**, such as showing off and swearing by other than Allah, does not, but is greater than any major sin. **Hidden shirk (الشِّرك الخَفِي)** is the name the Prophet (peace be upon him) gave to riyāʾ in the hadith quoted above (Sunan Ibn Mājah 4204).")

                        ArticleParagraph(articleMarkdown: "**Ṭāghūt (طَاغُوت)**: from **ط-غ-ي**, to exceed all bounds. ʿUmar ibn al-Khaṭṭāb (may Allah be pleased with him) said it is ash-shayṭān (Tafsīr aṭ-Ṭabarī on 2:256), and Ibn al-Qayyim defined it as whatever a servant exceeds his limit with, whether worshipped, followed, or obeyed. Disbelief in it is half of the handhold (Quran 2:256, quoted above).")

                        ArticleParagraph(articleMarkdown: "**Nafy (نَفي)** and **ithbāt (إِثبَات)**: negation and affirmation, the two halves of the testimony. “There is no deity” clears the ground of everything falsely worshipped; “except Allah” gives all of it to Him alone. A word with only the first half is nihilism, and with only the second is the creed of the pagans, who affirmed Allah and worshipped others with Him.")

                        ArticleParagraph(articleMarkdown: "**Ikhlāṣ (إِخلَاص)**: from **خ-ل-ص**, for a thing to become pure and free of what is mixed with it. To intend Allah alone by an act. Its opposite is **riyāʾ (رِيَاء)**, from **ر-أ-ي**, to see: performing an act so that people will see it. Sūrat al-Ikhlāṣ is named for purifying the description of Allah, and the deed is named for purifying the intention.")

                        ArticleParagraph(articleMarkdown: "**Tawakkul (تَوَكُّل)**: from **و-ك-ل**, to entrust an affair to someone. To depend upon Allah with the heart while taking the means He legislated. It is not the abandonment of means: the Prophet (peace be upon him) told a man to tie his camel and then rely on Allah (Jāmiʿ at-Tirmidhī 2517; graded ḥasan by al-Albānī), and he himself wore armour in battle. It is the tawḥīd of the heart, and it is the trait by which the seventy thousand were described (Ṣaḥīḥ Muslim 220, quoted above).")
                        ScriptureQuote(hadith: "tirmidhi:2517", cite: "Jāmiʿ at-Tirmidhī 2517; graded ḥasan by al-Albānī", arabic: 23...37, english: 0...27)

                        ArticleParagraph(articleMarkdown: "**Fiṭrah (فِطرَة)**: from **ف-ط-ر**, to originate or split open something new. The original disposition Allah created every human upon, which knows its Creator before it is taught. The Prophet (peace be upon him) said every child is born upon the fiṭrah and it is his parents who make him otherwise (Ṣaḥīḥ al-Bukhārī 1385).")
                        ScriptureQuote(hadith: "bukhari:1385", cite: "Ṣaḥīḥ al-Bukhārī 1385, Ṣaḥīḥ Muslim 2658", arabic: 31...49, english: 4...44)

                        ArticleParagraph(articleMarkdown: "**Kitāb at-Tawḥīd (كِتَاب التَّوحِيد)**: the best known book on this subject, by Muḥammad ibn ʿAbd al-Wahhāb (d. 1206 AH). Sixty-six short chapters, each one a heading followed by verses, authentic hadith, and statements of the Salaf, with almost no words of the author’s own. **Al-Uṣūl ath-Thalāthah (الأُصُول الثَّلَاثَة)**, the three fundamentals, is his shorter primer built on the three questions of the grave: who is your Lord, what is your religion, and who is your Prophet.")
                    }
                }

                ArticleSourcesSection(article: "TawhidView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("TawHeed: The Oneness of Allah")
        .englishArticle().selectableArticleList(article: "TawhidView")
    }
}

struct SalafiyyahView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "SalafiyyahView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Salafiyyah")
        .englishArticle().selectableArticleList(article: "SalafiyyahView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: Salafiyyah is following the Quran and the Sunnah upon the understanding of the Salaf, the first three generations. It is not a new sect or a party; it is the name for the original Islam, and its creed is the Atharī creed."),
            .root("salaf"),
            .figure("generations"),
        ]),
        ArticleSection("WHO ARE THE SALAF?", [
            .markdown("**Salaf (سَلَف)** means “those who came before.” In the religion it means **as-Salaf aṣ-Ṣāliḥ (السَّلَف الصَّالِح)**, the Righteous Predecessors: the Companions (**Ṣaḥābah**), their students (**Tābiʿūn**), and the students of those (**Atbāʿ at-Tābiʿīn**), the three generations the Prophet (peace be upon him) praised:"),
            .hadith("bukhari:2652", cite: "Ṣaḥīḥ al-Bukhārī 2652", arabic: 29...37, english: [4...23]),
            .tree("As-Salaf aṣ-Ṣāliḥ", arabic: "السَّلَف الصَّالِح", note: "The Righteous Predecessors: the three generations the Prophet ﷺ praised", branches: [
                ArticleBranch("Ṣaḥābah", "The Companions."),
                ArticleBranch("Tābiʿūn", "The students of the Companions."),
                ArticleBranch("Atbāʿ at-Tābiʿīn", "The students of the Tābiʿūn."),
            ]),
            .markdown("A **Salafī (سَلَفِي)** is simply one who ascribes himself to the Salaf: who takes his creed, worship, and understanding from them rather than from later opinions. **Salafiyyah (السَّلَفِيَّة)** is that way. It is another name for **Ahl as-Sunnah wa-l-Jamāʿah (أَهل السُّنَّة وَالجَمَاعَة)**, the people of the Sunnah and of the united body; **Ahl al-Hadith (أَهل الحَدِيث)**, the people of hadith; and **Ahl al-Athar (أَهل الأَثَر)**, the people of narration, from the root أ-ث-ر, a track or trace left behind."),
        ]),
        ArticleSection("WHY THE SALAF?", [
            .text("Because Allah (Glorified and Exalted be He) made their way the standard, and made following anything else a way to the Fire:"),
            .ayah("4:115"),
            .text("“The way of the believers” when this verse came down was the way of the Companions. Allah then declared Himself pleased with them and with those who follow them:"),
            .ayah("9:100", words: 0...12),
            .text("The Prophet (peace be upon him) named the one saved group by exactly this standard:"),
            .hadith("tirmidhi:2641", cite: "Jāmiʿ at-Tirmidhī 2641; graded ḥasan by al-Albānī", arabic: 91...94, english: [47...92]),
            .hadith("abudawud:4607", cite: "Sunan Abī Dāwūd 4607; graded Ṣaḥīḥ by al-Albānī", arabic: 112...132, english: [160...193]),
            .text("The Companions received the Quran as it came down, heard the Sunnah from the mouth of the Prophet (peace be upon him), and watched him live it. Nobody who came later can understand revelation better than those it was revealed among. So whoever wants the religion as it was sent must take it through them."),
        ]),
        ArticleSection("WHAT THE SALAF SAID ABOUT THEIR WAY", [
            .text("ʿAbdullāh ibn Masʿūd (may Allah be pleased with him) said:"),
            .hadith("darimi:207", cite: "Sunan ad-Dārimī 207; al-Haythamī: its narrators are those of the Ṣaḥīḥ, Majmaʿ az-Zawāʾid 1/181", arabic: 23...27, text: "“Follow, and do not innovate, for you have been sufficed”"),
            .text("And he said:"),
            .quote(text: "“Moderation in the Sunnah is better than striving hard in an innovation” (al-Ḥākim, al-Mustadrak 357, with an authentic chain; quoted by al-Albānī in as-Silsilah aṣ-Ṣaḥīḥah 2005).", arabic: "الِاقتِصَادُ فِي السُّنَّةِ أَحسَنُ مِنَ الِاجتِهَادِ فِي البِدعَةِ", dimmed: true),
            .longOnly(.text("Imām al-Awzāʿī (may Allah have mercy on him), the imām of Syria (d. 157 AH), said:")),
            .longOnly(.quote(text: "“Hold to the narrations of those who came before, even if the people reject you, and beware of the opinions of men, even if they beautify them for you with speech” (al-Khaṭīb al-Baghdādī, Sharaf Aṣḥāb al-Hadith 6; al-Ājurrī, ash-Sharīʿah 127).", arabic: "عَلَيكَ بِآثَارِ مَن سَلَفَ وَإِن رَفَضَكَ النَّاسُ، وَإِيَّاكَ وَآرَاءَ الرِّجَالِ وَإِن زَخرَفُوهُ لَكَ بِالقَولِ", dimmed: true)),
            .longOnly(.text("Imām Abū Ḥanīfah (may Allah have mercy on him) said:")),
            .longOnly(.quote(text: "“It is not permitted for anyone to hold our view until he knows where we said it from” (Abū Ḥanīfah and Abū Yūsuf, related by Ibn al-Qayyim in Iʿlām al-Muwaqqiʿīn 2/147; a version is in Ibn ʿAbd al-Barr, al-Intiqāʾ, p. 145).", arabic: "لَا يَحِلُّ لِأَحَدٍ أَن يَقُولَ بِقَولِنَا حَتَّى يَعلَمَ مِن أَينَ قُلنَاهُ", dimmed: true)),
            .longOnly(.text("Imām al-Barbahārī (may Allah have mercy on him) (d. 329 AH) opened his creed with:")),
            .longOnly(.quote(text: "“Know that Islam is the Sunnah and the Sunnah is Islam, and neither of them stands without the other” (al-Barbahārī, Sharḥ as-Sunnah 1).", arabic: "اعلَمُوا أَنَّ الإِسلَامَ هُوَ السُّنَّةُ، وَالسُّنَّةُ هِيَ الإِسلَامُ، وَلَا يَقُومُ أَحَدُهُمَا إِلَّا بِالآخَرِ", dimmed: true)),
            .text("And Shaykh al-Islam Ibn Taymiyyah (may Allah have mercy on him) wrote:"),
            .quote(text: "“There is no blame on the one who manifests the way of the Salaf, ascribes himself to it, and takes pride in it; rather it is obligatory to accept that from him by agreement, for the way of the Salaf can be nothing but the truth” (Majmūʿ al-Fatāwā 4/149).", arabic: "لَا عَيبَ عَلَى مَن أَظهَرَ مَذهَبَ السَّلَفِ وَانتَسَبَ إِلَيهِ وَاعتَزَى إِلَيهِ، بَل يَجِبُ قَبُولُ ذَلِكَ مِنهُ بِالِاتِّفَاقِ، فَإِنَّ مَذهَبَ السَّلَفِ لَا يَكُونُ إِلَّا حَقًّا", dimmed: true),
        ]),
        ArticleSection("THE NAME “SALAFĪ” THROUGH THE CENTURIES", [
            .text("Is the name new? The honest answer has two halves. The ascription “Salafī” itself is not in the Quran, in any hadith, or in the words of the Companions, any more than “Ḥanbalī,” “Ashʿarī,” or even the word “ʿaqīdah” is: the Companions needed no name for following the Companions. What the Quran and the Sunnah do contain is the word salaf, the generations it came to name, and the command to follow them; and the ascription itself was in the scholars’ books centuries before anyone living today. Here is the record, layer by layer."),
            .longOnly(.markdown("**In the Quran.** The root **س-ل-ف** occurs eight times. Seven are verbs: “what has passed,” five times (as in Quran 8:38), and what a soul “sent ahead” of its deeds, twice (as in Quran 69:24).")),
            .longOnly(.ayah("8:38", words: 7...9)),
            .longOnly(.ayah("69:24", words: 3...4)),
            .longOnly(.markdown("The one noun, **salaf**, describes Pharaoh’s people as “a precedent and an example for the later peoples” (Quran 43:56, in the Key Terms), a warning and not a praise. So the Quran does not praise a group by the word “Salaf”; it praises the people the word later came to mean, those who went first in faith, and teaches those who come after them to pray for them:")),
            .longOnly(.ayah("59:10", words: 0...11)),
            .longOnly(.markdown("**In the Sunnah.** The Prophet (peace be upon him) used the word for himself in his last illness, comforting Fāṭimah (may Allah be pleased with her):")),
            .longOnly(.hadith("bukhari:6285", cite: "Ṣaḥīḥ al-Bukhārī 6285, Ṣaḥīḥ Muslim 2450", arabic: 168...175, english: [241...259])),
            .longOnly(.text("An-Nawawī explained that salaf here is the one who goes ahead: “I go before you, and you will come to me” (Sharḥ Ṣaḥīḥ Muslim 16/6–7). The generations the scholars later called the Salaf are the ones he named the best of people (Ṣaḥīḥ al-Bukhārī 2652, quoted above). The words often quoted from the burial of his daughter, “join our righteous salaf, ʿUthmān ibn Maẓʿūn,” are weak (Musnad Aḥmad 2127; al-Albānī, Silsilat al-Aḥādīth aḍ-Ḍaʿīfah 1715), so they are not relied on here.")),
            .longOnly(.markdown("**From the Companions.** They did not call themselves the Salaf, because they were the Salaf. But they told the generation after them to hold to the path of those who went first. Ḥudhayfah (may Allah be pleased with him) said:")),
            .longOnly(.hadith("bukhari:7282", cite: "Ṣaḥīḥ al-Bukhārī 7282", arabic: 14...29, english: [2...37])),
            .longOnly(.text("Ibn Ḥajar explained that Ḥudhayfah was addressing those who had caught the beginning of Islam: if they held to the Book and the Sunnah they would lead in every good, and whoever came after them could not reach them (Fatḥ al-Bārī 13/257). ʿAbdullāh ibn Masʿūd (may Allah be pleased with him) said:")),
            .longOnly(.quote(text: "“Let none of you follow a man blindly in his religion, so that if he believes he believes and if he disbelieves he disbelieves. If you must follow someone, then follow the one who has died, for the one who is living is not safe from trial” (aṭ-Ṭabarānī, al-Muʿjam al-Kabīr 8764; al-Haythamī: its narrators are those of the Ṣaḥīḥ, Majmaʿ az-Zawāʾid 1/180).", arabic: "لَا يُقَلِّدَنَّ أَحَدُكُم دِينَهُ رَجُلًا، فَإِن آمَنَ آمَنَ، وَإِن كَفَرَ كَفَرَ، وَإِن كُنتُم لَا بُدَّ مُقتَدِينَ فَاقتَدُوا بِالمَيِّتِ، فَإِنَّ الحَيَّ لَا يُؤمَنُ عَلَيهِ الفِتنَةُ", dimmed: true)),
            .longOnly(.text("Spoken by a Companion, “the one who has died” points to those who had already passed on upon the guidance before him.")),
            .longOnly(.markdown("**Among the Tābiʿūn and the imāms,** “the Salaf” was already the name for the Companions and those who followed them. Rāshid ibn Saʿd of Syria (d. 113 AH), one of the Tābiʿūn, said:")),
            .longOnly(.quote(text: "“The Salaf used to prefer stallions, because they are faster and bolder” (Rāshid ibn Saʿd, related by al-Bukhārī in the chapter heading over Ṣaḥīḥ al-Bukhārī 2862).", arabic: "كَانَ السَّلَفُ يَستَحِبُّونَ الفُحُولَةَ لِأَنَّهَا أَجرَى وَأَجسَرُ", dimmed: true)),
            .longOnly(.text("Ibn Ḥajar explained “the Salaf” there as the Companions and those after them (Fatḥ al-Bārī 6/66). Al-Bukhārī himself titled a chapter of the Book of Foods “What the Salaf used to store in their houses and on their journeys of food, meat, and other things.” ʿAbdullāh ibn al-Mubārak (d. 181 AH) said before a gathering, as Imām Muslim relates in the introduction to his Ṣaḥīḥ:")),
            .longOnly(.quote(text: "“Leave the hadith of ʿAmr ibn Thābit, for he used to revile the Salaf” (ʿAbdullāh ibn al-Mubārak, Ṣaḥīḥ Muslim Introduction 32).", arabic: "دَعُوا حَدِيثَ عَمرِو بنِ ثَابِتٍ فَإِنَّهُ كَانَ يَسُبُّ السَّلَفَ", dimmed: true)),
            .longOnly(.text("And al-Awzāʿī (d. 157 AH), the imām of Syria, said:")),
            .longOnly(.quote(text: "“Keep yourself patient upon the Sunnah: stop where the people stopped, say what they said, refrain from what they refrained from, and tread the path of your righteous Salaf, for what was wide enough for them will be wide enough for you” (al-Lālakāʾī, Sharḥ Uṣūl Iʿtiqād Ahl as-Sunnah 315; al-Ājurrī, ash-Sharīʿah 294).", arabic: "اصبِر نَفسَكَ عَلَى السُّنَّةِ، وَقِف حَيثُ وَقَفَ القَومُ، وَقُل بِمَا قَالُوا، وَكُفَّ عَمَّا كَفُّوا عَنهُ، وَاسلُك سَبِيلَ سَلَفِكَ الصَّالِحِ، فَإِنَّهُ يَسَعُكَ مَا وَسِعَهُم", dimmed: true)),
            .longOnly(.text("Why did a name appear at all? For the reason Muḥammad ibn Sīrīn (d. 110 AH) gave for the isnād:")),
            .longOnly(.quote(text: "“They did not use to ask about the isnād. When the fitnah came, they said: name your men to us. Then the people of the Sunnah would be looked at and their hadith taken, and the people of innovation would be looked at and their hadith not taken” (Muḥammad ibn Sīrīn, Ṣaḥīḥ Muslim Introduction 27).", arabic: "لَم يَكُونُوا يَسأَلُونَ عَنِ الإِسنَادِ، فَلَمَّا وَقَعَتِ الفِتنَةُ قَالُوا: سَمُّوا لَنَا رِجَالَكُم، فَيُنظَرُ إِلَى أَهلِ السُّنَّةِ فَيُؤخَذُ حَدِيثُهُم، وَيُنظَرُ إِلَى أَهلِ البِدَعِ فَلَا يُؤخَذُ حَدِيثُهُم", dimmed: true)),
            .longOnly(.text("Before the sects, “Muslim” was enough. Once the sects appeared, every one of them still said “Muslim,” so the people of the original way came to be named by what set them apart: Ahl as-Sunnah, Ahl al-Hadith, Ahl al-Athar, and, once the schools of kalām had spread, Salafī.")),
            .shortOnly(.text("In brief: the Quran uses the root for what has passed and for what a soul sent ahead, and it praises not a group called by the word but the people the word later came to mean, those who went first in faith. The Companions did not call themselves the Salaf, because they were the Salaf. Among the Tābiʿūn and the imāms, “the Salaf” was already the name for the Companions and those who followed them. Before the sects, “Muslim” was enough. Once the sects appeared, every one of them still said “Muslim,” so the people of the original way came to be named by what set them apart: Ahl as-Sunnah, Ahl al-Hadith, Ahl al-Athar, and, once the schools of kalām had spread, Salafī.")),
            .markdown("**The ascription “Salafī.”** Abū Saʿd as-Samʿānī (d. 562 AH), whose al-Ansāb is the standard dictionary of the ascriptions Muslims were known by, gave it an entry of its own:"),
            .quote(text: "“As-Salafī, with a fatḥah on the sīn and the lām and a fāʾ at the end: this ascription is to the Salaf and to adopting their way, according to what I have heard” (as-Samʿānī, al-Ansāb 7/168).", arabic: "السَّلَفِيُّ: بِفَتحِ السِّينِ وَاللَّامِ وَفِي آخِرِهَا الفَاءُ، هَذِهِ النِّسبَةُ إِلَى السَّلَفِ وَانتِحَالِ مَذهَبِهِم عَلَى مَا سَمِعتُ", dimmed: true),
            .longOnly(.text("Ibn al-Athīr (d. 630 AH) repeated the entry and added that a group of people were known by it (al-Lubāb fī Tahdhīb al-Ansāb 2/126). The earliest man recorded under it, Abū Bakr ʿAbd ar-Raḥmān ibn ʿAbdullāh as-Sarakhsī as-Salafī, heard hadith from Abū al-Fityān ar-Rawwāsī (d. 503 AH) (Ibn Nuqṭah, Takmilat al-Ikmāl 3/340, from as-Samʿānī). Adh-Dhahabī (d. 748 AH) gave the definition in a line: the Salafī “is the one upon the madhhab of the Salaf” (Siyar Aʿlām an-Nubalāʾ 21/6), and he used the word to praise the imāms. Of the hadith master he wrote:")),
            .longOnly(.quote(text: "“What the hadith master needs is to be pious, intelligent, a grammarian, a linguist, pure, modest, and Salafī” (Siyar Aʿlām an-Nubalāʾ 13/380, in the life of ʿUthmān ibn Khurrazādh).", arabic: "فَالَّذِي يَحتَاجُ إِلَيهِ الحَافِظُ أَن يَكُونَ تَقِيًّا ذَكِيًّا، نَحوِيًّا لُغَوِيًّا، زَكِيًّا، حَيِيًّا، سَلَفِيًّا", dimmed: true)),
            .longOnly(.text("Of ad-Dāraquṭnī (d. 385 AH), the great critic of hadith, he wrote:")),
            .shortOnly(.text("Adh-Dhahabī (d. 748 AH) gave the definition in a line: the Salafī “is the one upon the madhhab of the Salaf” (Siyar Aʿlām an-Nubalāʾ 21/6), and he used the word to praise the imāms. Of ad-Dāraquṭnī (d. 385 AH), the great critic of hadith, he wrote:")),
            .quote(text: "“The man never entered into the science of kalām or disputation, and never plunged into it; rather, he was Salafī” (Siyar Aʿlām an-Nubalāʾ 16/457).", arabic: "لَم يَدخُلِ الرَّجُلُ أَبَدًا فِي عِلمِ الكَلَامِ وَلَا الجِدَالِ، وَلَا خَاضَ فِي ذَلِكَ، بَل كَانَ سَلَفِيًّا", dimmed: true),
            .longOnly(.text("And of Ibn aṣ-Ṣalāh (d. 643 AH), the author of the Muqaddimah in the sciences of hadith:")),
            .longOnly(.quote(text: "“He was Salafī, sound in creed, holding back from the reinterpretation of the theologians, believing in what is established in the texts, neither plunging in nor delving deep” (adh-Dhahabī, Tadhkirat al-Ḥuffāẓ 4/149, in his life).", arabic: "وَكَانَ سَلَفِيًّا حَسَنَ الِاعتِقَادِ، كَافًّا عَن تَأوِيلِ المُتَكَلِّمِينَ، مُؤمِنًا بِمَا ثَبَتَ مِنَ النُّصُوصِ، غَيرَ خَائِضٍ وَلَا مُعَمِّقٍ", dimmed: true)),
            .longOnly(.text("He wrote the same of Yaʿqūb al-Fasawī, “I have only known him as a Salafī” (Siyar 13/183); of the vizier Ibn Hubayrah, “Salafī, Atharī” (Siyar 20/426); and of Muḥammad ibn Yaḥyā az-Zabīdī, “a Ḥanafī, a Salafī” (Siyar 20/317): Ḥanafī in fiqh and Salafī in creed, the pairing explained in “The Madhāhib of ʿAqīdah.” Ibn Taymiyyah’s ruling on whoever takes the name is quoted above, and Ibn Rajab (d. 795 AH) wrote a treatise on the superiority of the Salaf’s knowledge, Faḍl ʿIlm as-Salaf ʿalā ʿIlm al-Khalaf.")),
            .longOnly(.text("One name in the books is not what it looks like. The hadith master Abū Ṭāhir as-Silafī of Isfahan and Alexandria (d. 576 AH) is “Silafī” with a kasrah, from Silafah, a Persian family nickname about a lip; the name has nothing to do with the Salaf, as adh-Dhahabī and Ibn Khallikān both explain (Siyar 21/6; Wafayāt al-Aʿyān 1/107), and it proves nothing either way.")),
            .text("So the record is clear. The Companions were the Salaf; the Tābiʿūn called them by that name; the imāms told their students to tread the path of their Salaf; and once the schools of kalām had spread, the scholars called whoever held to the old way “Salafī.” It is a late word for an early thing, like “Ahl as-Sunnah” before it, and what gives it its worth is not its age but what it points to: the Companions, and “those who followed them with good conduct” (Quran 9:100, quoted above)."),
            .timeline([
                ArticleMoment("In the Quran", "It praises those who went first in faith", "It does not praise a group by the word “Salaf,” but the people the word later came to mean."),
                ArticleMoment("The Companions", "They were the Salaf", "So they did not call themselves by that name."),
                ArticleMoment("Tābiʿūn and imāms", "“The Salaf” is already a name", "It names the Companions and those who followed them."),
                ArticleMoment("Once the sects appeared", "Named by what set them apart", "Every sect still said “Muslim,” so the people of the original way were called Ahl as-Sunnah, Ahl al-Hadith, Ahl al-Athar and, once kalām had spread, Salafī."),
                ArticleMoment("As-Samʿānī, d. 562 AH", "“As-Salafī” has an entry of its own in al-Ansāb", "He defines it as the ascription to the Salaf and to adopting their way."),
                ArticleMoment("Adh-Dhahabī, d. 748 AH", "The Salafī “is the one upon the madhhab of the Salaf”", "He used the word to praise the imāms. Of ad-Dāraquṭnī (d. 385 AH) he wrote: “he was Salafī” (Siyar Aʿlām an-Nubalāʾ 16/457; the definition above is at 21/6)."),
            ], title: "The name “Salafī” through the centuries"),
            .figure("salafWord"),
        ]),
        ArticleSection("AHL AL-HADITH AND THE OTHER NAMES", [
            .text("Salafiyyah is one way with several names, and the scholars used them for the same people. Each looks at that way from a different side: what is followed (the Sunnah, the hadith, the narrations), or who was followed (the Salaf)."),
            .tree("One way, several names", branches: [
                ArticleBranch("Ahl as-Sunnah wa-l-Jamāʿah", arabic: "أَهل السُّنَّة وَالجَمَاعَة", "The people of the Sunnah and of the united body: named after his way, and after staying together upon it."),
                ArticleBranch("Ahl al-Hadith", arabic: "أَهل الحَدِيث", "The people of hadith, also said Aṣḥāb al-Hadith: named after his words, which they learn and live by."),
                ArticleBranch("Ahl al-Athar", arabic: "أَهل الأَثَر", "The people of the narrations, and so “Atharī”: named after what was handed down from him and his Companions."),
                ArticleBranch("As-Salafiyyah", arabic: "السَّلَفِيَّة", "Those upon the way of the Salaf: named after the first generations."),
                ArticleBranch("The Aided Group, the Saved Sect, the Strangers", "Not names they chose, but descriptions from his own hadith ﷺ."),
            ]),
            .text("Who used each name first? Nobody can prove the first time a word was spoken, so this table gives the earliest use that could be traced in the books, and the year that person died."),
            .table("The earliest use traced for each name", columns: ["Name", "Used by", "Died"], rows: [
                ["Ahl as-Sunnah", "Muḥammad ibn Sīrīn, of Baṣrah", "110 AH (729 CE)"],
                ["Aṣḥāb al-Hadith, the people of hadith", "Az-Zuhrī, of Madinah, as it is reported", "124 AH (742 CE)"],
                ["Ṣāḥib hadith, a man of hadith", "Ayyūb as-Sakhtiyānī, of Baṣrah, with a sound chain", "131 AH (about 749 CE)"],
                ["Ahl as-Sunnah wa-l-Jamāʿah", "Related from Sufyān ath-Thawrī, of Kūfah", "161 AH (778 CE)"],
                ["Ahl al-Athar", "Abū Ḥātim ar-Rāzī, of Rayy", "277 AH (890 CE)"],
                ["As-Salafī, of one man", "ʿAbd ar-Raḥmān as-Sarakhsī, recorded by as-Samʿānī", "After 503 AH (1110 CE)"],
                ["As-Salafiyyah, of the group", "Ibn Taymiyyah, of Damascus", "728 AH (1328 CE)"],
            ], note: "Ṣaḥīḥ Muslim Introduction 27 and 90; ar-Rāmahurmuzī, al-Muḥaddith al-Fāṣil 1/397; al-Lālakāʾī 50 and 323; Ibn Nuqṭah, Takmilat al-Ikmāl 3/340; Majmūʿ al-Fatāwā 33/177. An earlier use may still be found."),
            .longOnly(.text("The first name on the list is in Ibn Sīrīn’s words on the isnād, quoted above (Ṣaḥīḥ Muslim Introduction 27). The longer form, with “al-Jamāʿah,” is related from Sufyān ath-Thawrī through a narrator whose memory was criticized (al-Lālakāʾī, Sharḥ Uṣūl Iʿtiqād 50), and a century later it is written plainly by at-Tirmidhī (d. 279 AH), who says of a point of belief that it is “the saying of the people of knowledge from Ahl as-Sunnah wa-l-Jamāʿah” (Jāmiʿ at-Tirmidhī, after hadith 662).")),
            .markdown("**Ahl al-Hadith** belongs to the time of the Tābiʿūn. Az-Zuhrī is reported to have come out from the caliph Hishām and called, “Where are you, people of hadith?” (ar-Rāmahurmuzī, al-Muḥaddith al-Fāṣil 1/397). Then Ayyūb as-Sakhtiyānī, one of the younger Tābiʿūn, used the same word when Farqad was mentioned to him, a man known for his worship and weak in what he narrated:"),
            .quote(text: "“Farqad is not a man of hadith” (Ayyūb as-Sakhtiyānī, Ṣaḥīḥ Muslim Introduction 90).", arabic: "إِنَّ فَرقَدًا لَيسَ صَاحِبَ حَدِيثٍ", dimmed: true),
            .longOnly(.text("There it still means someone who carries hadith and knows it. Within a generation or two it was the name of a people, and a praise. Sufyān ath-Thawrī said:")),
            .longOnly(.quote(text: "“The angels are the guards of the sky, and the people of hadith are the guards of the earth” (al-Khaṭīb al-Baghdādī, Sharaf Aṣḥāb al-Hadith p. 44).", arabic: "المَلَائِكَةُ حُرَّاسُ السَّمَاءِ، وَأَصحَابُ الحَدِيثِ حُرَّاسُ الأَرضِ", dimmed: true)),
            .longOnly(.text("And ash-Shāfiʿī (d. 204 AH) said:")),
            .longOnly(.quote(text: "“When I see a man of the people of hadith, it is as if I saw the Prophet (peace be upon him) alive” (al-Khaṭīb al-Baghdādī, Sharaf Aṣḥāb al-Hadith p. 46).", arabic: "إِذَا رَأَيتُ رَجُلًا مِن أَصحَابِ الحَدِيثِ فَكَأَنِّي رَأَيتُ النَّبِيَّ ﷺ حَيًّا", dimmed: true)),
            .text("By the third century it was the name the imāms gave to the group the Prophet (peace be upon him) had promised would always remain:"),
            .hadith("tirmidhi:2192", cite: "Jāmiʿ at-Tirmidhī 2192; graded Ṣaḥīḥ by al-Albānī", arabic: 31...43, english: [16...47]),
            .text("After it, at-Tirmidhī relates from his teacher al-Bukhārī that ʿAlī ibn al-Madīnī (d. 234 AH) said: “They are the people of hadith.” Aḥmad ibn Ḥanbal (d. 241 AH) said: “If they are not the people of hadith, then I do not know who they are” (al-Ḥākim, Maʿrifat ʿUlūm al-Hadith p. 2; Ibn Ḥajar called its chain sound in Fatḥ al-Bārī)."),
            .text("So is the name only for specialists in hadith? Ibn Taymiyyah answered:"),
            .quote(text: "“By Ahl al-Hadith we do not mean only those who hear it, write it, or narrate it. We mean everyone who is most worthy of preserving it, knowing it, and understanding it, outwardly and inwardly, and of following it, inwardly and outwardly” (Majmūʿ al-Fatāwā 4/95).", arabic: "وَنَحنُ لَا نَعنِي بِأَهلِ الحَدِيثِ المُقتَصِرِينَ عَلَى سَمَاعِهِ أَو كِتَابَتِهِ أَو رِوَايَتِهِ، بَل نَعنِي بِهِم كُلَّ مَن كَانَ أَحَقَّ بِحِفظِهِ وَمَعرِفَتِهِ وَفَهمِهِ ظَاهِرًا وَبَاطِنًا، وَاتِّبَاعِهِ بَاطِنًا وَظَاهِرًا", dimmed: true),
            .longOnly(.markdown("**Ahl al-Athar** is clear in the creed of Abū Ḥātim ar-Rāzī, one of the great critics of hadith:")),
            .longOnly(.quote(text: "“Our way and our choice is to follow the Messenger of Allah (peace be upon him), his Companions, and the Tābiʿūn... and to hold to the way of the people of the narrations, such as Abū ʿAbdillāh Aḥmad ibn Ḥanbal” (al-Lālakāʾī, Sharḥ Uṣūl Iʿtiqād 323).", arabic: "مَذهَبُنَا وَاختِيَارُنَا اتِّبَاعُ رَسُولِ اللَّهِ ﷺ وَأَصحَابِهِ وَالتَّابِعِينَ… وَالتَّمَسُّكُ بِمَذهَبِ أَهلِ الأَثَرِ مِثلِ أَبِي عَبدِ اللَّهِ أَحمَدَ بنِ حَنبَلٍ", dimmed: true)),
            .markdown("**As-Salafiyyah**, as the name of the whole group and not of one man, came last. The earliest book it could be traced in is from Ibn Taymiyyah, who used it in passing, without stopping to explain it:"),
            .quote(text: "“As for the Salafiyyah, they are upon what al-Khaṭṭābī, Abū Bakr al-Khaṭīb, and others related. They said: the way of the Salaf is to take the hadith and the āyāt of the attributes upon their apparent meaning, while denying any ‘how’ and any likeness in them” (Majmūʿ al-Fatāwā 33/177).", arabic: "وَأَمَّا السَّلَفِيَّةُ فَعَلَى مَا حَكَاهُ الخَطَّابِيُّ وَأَبُو بَكرٍ الخَطِيبُ وَغَيرُهُمَا، قَالُوا: مَذهَبُ السَّلَفِ إِجرَاءُ أَحَادِيثِ الصِّفَاتِ وَآيَاتِ الصِّفَاتِ عَلَى ظَاهِرِهَا، مَعَ نَفيِ الكَيفِيَّةِ وَالتَّشبِيهِ عَنهَا", dimmed: true),
            .text("So Ahl al-Hadith is the older name, by about six centuries, and Salafiyyah the later one, and both point at the same people: those who take their religion from the Prophet’s hadith as his Companions understood it. What counts is being upon that way, whichever of its names is used."),
        ]),
        ArticleSection("WHY THE ATHARĪ CREED IS THE TRUTH", [
            .markdown("The creed of Salafiyyah is the **Atharī** creed, the creed of narration (see “The Madhāhib of ʿAqīdah”). It is the truth for four reasons."),
            .markdown("**1. Creed can only come from revelation.** The existence and perfection of the Creator are known by the fiṭrah and by reason, but the detail of His names, His attributes, the unseen, and the Hereafter can only be told; it is revealed, or it is not known. So the only sound creed is the one taken from the texts as they are:"),
            .ayah("53:3-4"),
            .markdown("**2. The religion was completed in the Companions’ time.** Whatever belief they did not hold was not part of Islam then, and cannot be part of it now:"),
            .ayah("5:3", words: 39...49),
            .markdown("**3. It is the creed of every prophet.** Allah said the same thing to Nūḥ, Ibrāhīm, Mūsā, ʿĪsā, and Muḥammad (peace be upon them all): worship Allah alone, believe in what He revealed, without addition:"),
            .ayah("16:36", words: 0...10),
            .longOnly(.markdown("**4. It is what the four imāms believed.** Abū Ḥanīfah, Mālik, ash-Shāfiʿī, and Aḥmad all affirmed the attributes as they came, said the Quran is Allah’s uncreated speech, and condemned kalām. Imām ash-Shāfiʿī (may Allah have mercy on him) said:")),
            .longOnly(.quote(text: "“For a servant to be afflicted with everything Allah has forbidden, except shirk, is better for him than kalām. I have come across things from the people of kalām that I never thought a Muslim would say” (Ibn Abī Ḥātim, Adab ash-Shāfiʿī wa-Manāqibuh, p. 182, from his student Yūnus ibn ʿAbd al-Aʿlā).", arabic: "لَأَن يُبتَلَى العَبدُ بِكُلِّ مَا نَهَى اللَّهُ عَنهُ سِوَى الشِّركِ خَيرٌ لَهُ مِنَ الكَلَامِ، وَلَقَدِ اطَّلَعتُ مِن أَصحَابِ الكَلَامِ عَلَى شَيءٍ مَا ظَنَنتُ أَنَّ مُسلِمًا يَقُولُ ذَلِكَ", dimmed: true)),
            .longOnly(.text("The line often quoted from him, “I believe in Allah and in what came from Allah as Allah intended,” is given by Ibn Qudāmah in Lumʿat al-Iʿtiqād without a chain. Its meaning is true, as Ibn Taymiyyah said (Majmūʿ al-Fatāwā 6/354), but the words above are the ones that reach him through his students.")),
            .longOnly(.text("And when a man asked Imām Mālik (may Allah have mercy on him) how Allah rose over His Throne, he gave the rule all four imāms followed in every attribute:")),
            .shortOnly(.markdown("**4. It is what the four imāms believed.** Abū Ḥanīfah, Mālik, ash-Shāfiʿī, and Aḥmad all affirmed the attributes as they came, said the Quran is Allah’s uncreated speech, and condemned kalām. When a man asked Imām Mālik (may Allah have mercy on him) how Allah rose over His Throne, he gave the rule all four imāms followed in every attribute:")),
            .quote(text: "“The rising is not unknown, the ‘how’ is not comprehensible, believing in it is obligatory, and asking about it is an innovation” (al-Bayhaqī, al-Asmāʾ wa-ṣ-Ṣifāt 867; al-Lālakāʾī 664).", arabic: "الِاستِوَاءُ غَيرُ مَجهُولٍ، وَالكَيفُ غَيرُ مَعقُولٍ، وَالإِيمَانُ بِهِ وَاجِبٌ، وَالسُّؤَالُ عَنهُ بِدعَةٌ", dimmed: true),
            .text("Every other creed appeared later, is named after a man or a movement, and changes the texts to fit an argument. The way of the Salaf changes nothing and adds nothing."),
            .checklist([
                "**Creed can only come from revelation:** it is revealed, or it is not known.",
                "**The religion was completed in the Companions’ time:** a belief they did not hold cannot be part of Islam now.",
                "**It is the creed of every prophet:** worship Allah alone and believe in what He revealed, without addition.",
                "**It is what the four imāms believed:** Abū Ḥanīfah, Mālik, ash-Shāfiʿī, and Aḥmad.",
            ], title: "Four reasons the Atharī creed is the truth"),
        ]),
        ArticleSection("WHAT SALAFIYYAH IS NOT", [
            .text("It is not a political party, a modern movement, or a school named after a founder; nobody founded it. It is not harshness; the Salaf were the most merciful of people to the believers. It is not takfīr of Muslims; that is the way of the Khawārij, whom the Salaf fought. And it is not a claim that a particular group of people are saved by their label; it is a standard that every person, including the one who calls himself Salafī, is measured against."),
            .ayah("12:108"),
            .table("What Salafiyyah is not", columns: ["It is not", "In fact"], rows: [
                ["A party or modern movement", "Nor a school named after a founder: nobody founded it"],
                ["Harshness", "The Salaf were the most merciful of people to the believers"],
                ["Takfīr of Muslims", "That is the way of the Khawārij, whom the Salaf fought"],
                ["Being saved by a label", "It is a standard every person is measured against"],
            ]),
        ]),
        ArticleSection("SHAYKH MUḤAMMAD IBN ʿABD AL-WAHHĀB", [
            .text("No name is attached to Salafiyyah more often, or more unfairly, than his, so it is worth stating plainly who he was and what he actually said."),
            .longOnly(.text("Muḥammad ibn ʿAbd al-Wahhāb (may Allah have mercy on him) was born in 1115 AH (1703 CE) in al-ʿUyaynah in Najd, in the centre of the Arabian Peninsula, into a house of Ḥanbalī judges: his father was the judge of the town and his grandfather a jurist before him. He memorised the Quran young, studied in Makkah, Madinah, Baṣrah and al-Aḥsāʾ, and returned to a land where the religion had thinned to a shell. People sought children and cures at the tomb of Zayd ibn al-Khaṭṭāb (may Allah be pleased with him), women came to a tree called the tree of Abū Dujānah to hang cloth on it for a husband, sacrifices were offered to the jinn at the caves, and soothsayers were consulted. He wrote later that the greater part of what he called people to was simply the meaning of “there is no deity except Allah.”")),
            .longOnly(.text("He founded no madhhab. His books are almost entirely other people’s words: Kitāb at-Tawḥīd is sixty-six chapters of verses, authentic hadith, and statements of the Salaf with barely a sentence of his own; al-Uṣūl ath-Thalāthah is three questions and their evidences; al-Qawāʿid al-Arbaʿ, Kashf ash-Shubuhāt, Nawāqiḍ al-Islam and Masāʾil al-Jāhiliyyah are the same in miniature. He set out his own position in his letter to the people of al-Qāsim, which begins by naming the creed of the Salaf and not a creed of his own:")),
            .shortOnly(.text("Muḥammad ibn ʿAbd al-Wahhāb (may Allah have mercy on him) was born in 1115 AH (1703 CE) in al-ʿUyaynah in Najd, into a house of Ḥanbalī judges. He studied in Makkah, Madinah, Baṣrah and al-Aḥsāʾ, and returned to a land where people sought children and cures at a tomb, hung cloth on a tree for a husband, offered sacrifices to the jinn, and consulted soothsayers. He wrote later that the greater part of what he called people to was simply the meaning of “there is no deity except Allah.” He founded no madhhab: Kitāb at-Tawḥīd is sixty-six chapters of verses, authentic hadith, and statements of the Salaf with barely a sentence of his own. He set out his own position in his letter to the people of al-Qāsim:")),
            .quote(text: "“I call Allah to witness, and the angels present with me, and I call you to witness, that I believe what the Saved Sect, Ahl as-Sunnah wa-l-Jamāʿah, believes” (ad-Durar as-Saniyyah 1/29, his letter of creed to the people of al-Qāsim).", arabic: "أُشهِدُ اللَّهَ وَمَن حَضَرَنِي مِنَ المَلَائِكَةِ وَأُشهِدُكُم أَنِّي أَعتَقِدُ مَا اعتَقَدَتهُ الفِرقَةُ النَّاجِيَةُ أَهلُ السُّنَّةِ وَالجَمَاعَةِ", dimmed: true),
            .longOnly(.text("In his letters he stated that he was, by Allah’s grace, a follower and not an innovator; that in the branches of fiqh he was upon the madhhab of Imām Aḥmad; and that he did not censure anyone who followed one of the four imāms (ad-Durar as-Saniyyah, vol. 1). The accusations circulated against him are answered by his own pen in the same collection: he denied claiming prophethood, denied denying the intercession of the Prophet (peace be upon him), denied burning books of praise for the Prophet, and denied making takfīr of the Muslims in general, writing that he did not declare a person a disbeliever except where the proof had been established against him, and calling such reports the invention of his enemies.")),
            .shortOnly(.text("In his letters he stated that he was a follower and not an innovator, upon the madhhab of Imām Aḥmad in the branches of fiqh, and he denied the charges circulated against him, among them making takfīr of the Muslims in general, calling such reports the invention of his enemies (ad-Durar as-Saniyyah, vol. 1).")),
            .versus(ArticleVersus.Side("What opponents reported", caption: "The charges circulated against him, among them making takfīr of the Muslims in general."),
                    ArticleVersus.Side("What he wrote himself", caption: "He stated that he was a follower and not an innovator, and denied the charges, calling such reports the invention of his enemies."), quranic: false, correct: .right),
            .text("He is judged, as any scholar is, by his own books and letters, not by what later men did in his name, and not by what his opponents reported of him. That is the rule Allah gave for accepting any report:"),
            .ayah("49:6", words: 0...7),
            .ayah("17:36"),
            .longOnly(.text("And the rule for judging anyone, friend or opponent:")),
            .longOnly(.ayah("5:8", words: 0...18)),
            .longOnly(.text("A Salafī still does not accept the label “Wahhābī,” for the two reasons given in the Key Terms: al-Wahhāb is a name of Allah, not of the Shaykh, and Salafiyyah is ascribed to the Salaf and to no later man however great. He was one of many revivers of the call, not its founder, and the same call was made before him by Ibn Taymiyyah, and before him by Ibn Baṭṭah and al-Barbahārī, and before them by Imām Aḥmad.")),
            .shortOnly(.text("So a Salafī does not accept the label “Wahhābī” that his opponents coined: al-Wahhāb is a name of Allah, not of the Shaykh, and Salafiyyah is ascribed to the Salaf and to no later man however great. He was one of many revivers of the call, not its founder, and the same call was made before him by Ibn Taymiyyah, and before him by Ibn Baṭṭah and al-Barbahārī, and before them by Imām Aḥmad.")),
            .figure("najdMap"),
        ]),
        ArticleSection("“BUT THE HORN OF SATAN RISES FROM NAJD”", [
            .text("The commonest objection raised against him is a hadith. It is authentic, it is in Ṣaḥīḥ al-Bukhārī, and it says nothing of what is claimed for it."),
            .hadith("bukhari:1037", cite: "Ṣaḥīḥ al-Bukhārī 1037", arabic: 19...51, english: [3...59]),
            .longOnly(.markdown("**First: Najd is not a proper name in this hadith.** **Najd (نَجد)**, from **ن-ج-د**, is any raised ground; its opposite is **Ghawr (غَور)**, low ground, which is why Tihāmah and Makkah within it are called Ghawr. Every land has a Najd, and the word is relative to where the speaker stands. Ibn Hājar (may Allah have mercy on him) says exactly this in Fatḥ al-Bārī on this hadith, and quotes al-Khaṭṭābī (d. 388 AH): Najd is in the direction of the east, and for the one in Madinah, its Najd is the desert of Iraq and its regions, for that is the east of the people of Madinah. The Prophet (peace be upon him) was speaking in Madinah.")),
            .shortOnly(.markdown("**First: Najd is not a proper name in this hadith.** **Najd (نَجد)**, from **ن-ج-د**, is any raised ground, and the word is relative to where the speaker stands. Ibn Hājar (may Allah have mercy on him) quotes al-Khaṭṭābī in Fatḥ al-Bārī on this hadith: for the one in Madinah, its Najd is the desert of Iraq and its regions, for that is the east of the people of Madinah. The Prophet (peace be upon him) was speaking in Madinah.")),
            .markdown("**Second: he named the direction himself.** The same Companion, Ibn ʿUmar (may Allah be pleased with them), narrates the other half of the hadith, and there is no guessing in it:"),
            .hadith("bukhari:7093", cite: "Ṣaḥīḥ al-Bukhārī 7093", arabic: 30...39, english: [0...26]),
            .longOnly(.hadith("bukhari:3511", cite: "Ṣaḥīḥ al-Bukhārī 3511", arabic: 36...50, english: [0...28])),
            .longOnly(.hadith("muslim:2905d", cite: "Ṣaḥīḥ Muslim 2905", arabic: 31...44, english: [0...23])),
            .longOnly(.text("In another wording he said it while standing at the door of Ḥafṣah (may Allah be pleased with her), pointing his hand toward the east (Ṣaḥīḥ Muslim 2905). The rooms of the wives stood on the eastern side of the mosque, so the gesture, the direction and the words all agree.")),
            .longOnly(.markdown("**Third: the man who received the hadith applied it to Iraq.** Sālim ibn ʿAbdullāh ibn ʿUmar (may Allah have mercy on him), the son of the narrator and one of the great jurists of Madinah, counted by some among its seven fuqahāʾ, addressed the people of Iraq with it directly:")),
            .longOnly(.hadith("muslim:2905f", cite: "Ṣaḥīḥ Muslim 2905", arabic: 35...84, english: [0...66])),
            .longOnly(.text("If anyone knew what the hadith meant, it was the student of the Companion who narrated it.")),
            .longOnly(.markdown("**Fourth: the history matches.** The rebellion that ended in the killing of ʿUthmān (may Allah be pleased with him) was raised from Egypt and Iraq. The Khawārij first split off at Ḥarūrāʾ near Kūfah and ʿAlī (may Allah be pleased with him) fought them at Nahrawān in Iraq. Al-Ḥusayn (may Allah be pleased with him) was betrayed and killed at Karbalāʾ in Iraq by the very people who had written to him. The extremists who deified ʿAlī appeared in Kūfah. Maʿbad al-Juhanī began the denial of the decree in Baṣrah, Wāṣil ibn ʿAṭāʾ began the Muʿtazilah there, Jahm ibn Ṣafwān came out of Khurāsān, and the Bāṭiniyyah and the Qarāmiṭah rose in Iraq. That is the fitnah the hadith describes, and it came from where he pointed.")),
            .longOnly(.table("Where the trials emerged", columns: ["Trial", "Where"], rows: [
                ["Killing of ʿUthmān", "The rebellion was raised from Egypt and Iraq"],
                ["The Khawārij", "First split off at Ḥarūrāʾ near Kūfah; ʿAlī fought them at Nahrawān in Iraq"],
                ["Killing of al-Ḥusayn", "Betrayed and killed at Karbalāʾ in Iraq"],
                ["Deifying ʿAlī", "The extremists appeared in Kūfah"],
                ["Denying the decree", "Begun by Maʿbad al-Juhanī in Baṣrah"],
                ["The Muʿtazilah", "Begun by Wāṣil ibn ʿAṭāʾ in Baṣrah"],
                ["Jahm ibn Ṣafwān", "Came out of Khurāsān"],
                ["Bāṭiniyyah, Qarāmiṭah", "Rose in Iraq"],
            ], note: "That is the fitnah the hadith describes, and it came from where he pointed.")),
            .longOnly(.markdown("**Fifth: a place is not a verdict on a man.** The hadith names no person and no century, so applying it to a named man a thousand years later is speaking about the unseen (Quran 17:36, quoted above). And it is not a curse on a people either: about the very tribes of that region the Prophet (peace be upon him) said:")),
            .longOnly(.hadith("bukhari:2543", cite: "Ṣaḥīḥ al-Bukhārī 2543", arabic: 74...78, english: [27...39])),
            .longOnly(.text("The same balance runs the other way. Iraq is where the fitnah began, and Iraq is also where Abū Ḥanīfah, Sufyān ath-Thawrī, Aḥmad ibn Ḥanbal and countless imāms of the Sunnah lived and taught, and the east beyond it gave the ummah al-Bukhārī, Muslim, at-Tirmidhī and an-Nasāʾī. The hadith speaks of where trials emerge, not of the worth of a people; no land is condemned and no land is a proof.")),
            .longOnly(.markdown("**Sixth: the argument proves nothing either way.** Makkah held three hundred and sixty idols and produced Abū Jahl, and it produced the Messenger of Allah (peace be upon him). Geography settles nothing. A caller is judged by what he calls to, measured against the Book and the Sunnah, which is the whole method of this article. Read Kitāb at-Tawḥīd: if what is in it is the tawḥīd of the Quran, the objection is answered, and if it is not, no hadith about a region was needed to reject it.")),
            .shortOnly(.markdown("**Third: the history matches.** The rebellion that ended in the killing of ʿUthmān (may Allah be pleased with him) was raised from Egypt and Iraq, the Khawārij first split off near Kūfah, al-Ḥusayn (may Allah be pleased with him) was killed at Karbalāʾ, and the denial of the decree and the Muʿtazilah began in Baṣrah. That is the fitnah the hadith describes, and it came from where he pointed.")),
            .shortOnly(.markdown("**Fourth: a place is not a verdict on a man.** The hadith names no person and no century, so applying it to a named man a thousand years later is speaking about the unseen (Quran 17:36, quoted above). Makkah held three hundred and sixty idols and produced Abū Jahl, and it produced the Messenger of Allah (peace be upon him). A caller is judged by what he calls to, measured against the Book and the Sunnah. Read Kitāb at-Tawḥīd: if what is in it is the tawḥīd of the Quran, the objection is answered, and if it is not, no hadith about a region was needed to reject it.")),
            .longOnly(.checklist([
                "**Najd is not a proper name here:** it is any raised ground, and for one in Madinah that is the desert of Iraq and its regions.",
                "**He named the direction himself,** pointing his hand toward the east.",
                "**The man who received the hadith applied it to Iraq:** Sālim, the son of the narrator.",
                "**The history matches:** the fitnah came from where he pointed.",
                "**A place is not a verdict on a man:** the hadith names no person and no century.",
                "**The argument proves nothing either way:** a caller is judged by what he calls to.",
            ], title: "Six answers to the objection")),
        ]),
        ArticleSection("COMMON QUESTIONS", [
            .markdown("**Is Salafiyyah a new sect or group?**"),
            .text("No. A sect is something that split off from the original; Salafiyyah is the original that the sects split off from. Every sect is named after a man or an idea that appeared after the Companions: the Jahmiyyah after Jahm ibn Ṣafwān (d. 128 AH); the Muʿtazilah after the withdrawal (iʿtizāl) of Wāṣil ibn ʿAṭāʾ from the circle of al-Ḥasan al-Baṣrī, as ash-Shahrastānī relates in al-Milal wa-n-Niḥal; the Ashʿariyyah after Abū al-Ḥasan al-Ashʿarī (may Allah have mercy on him), who himself ended upon the creed of Imām Aḥmad, as he declared in al-Ibānah. Salafiyyah is named after nobody but the first generations, whom Allah praised in the verses quoted above (Quran 9:100, 4:115). The name is old, as its history above shows, and it is a description, not a membership, as Ibn Taymiyyah explained above. Allah forbade being like the sects:"),
            .ayah("3:105"),
            .ayah("6:159"),
            .text("Imām Mālik (may Allah have mercy on him) said that the last of this nation will not be rectified except by what rectified its first (related by al-Qāḍī ʿIyāḍ in ash-Shifāʾ 2/88)."),
            .longOnly(.markdown("**Is “Salafī” the same as “Wahhābī”?**")),
            .longOnly(.text("“Wahhābī” is not a name anyone chose for himself; it was coined by opponents for the followers of Shaykh Muḥammad ibn ʿAbd al-Wahhāb (may Allah have mercy on him) (d. 1206 AH), whose call and whose own words are set out above. What the label points to is simply Salafiyyah: the tawḥīd of the Quran and the creed of Imām Aḥmad. A Salafī still does not accept it, for two reasons. First, al-Wahhāb, “the Bestower,” is a name of Allah (Quran 38:9), and ʿAbd al-Wahhāb was the Shaykh’s father, not the caller. Second, Salafiyyah is ascribed to the Salaf, not to any later scholar however great; a Salafī honours the Shaykh as one of many who revived the call, not as its founder.")),
            .longOnly(.markdown("**Doesn’t the hadith about Najd refer to him?**")),
            .longOnly(.text("No, and the hadith itself says so, as the section above sets out: the Prophet (peace be upon him) pointed east and named the east (Ṣaḥīḥ al-Bukhārī 3511, Ṣaḥīḥ al-Bukhārī 7093), Ibn Ḥajar and al-Khaṭṭābī identify the Najd of a speaker in Madinah as the desert of Iraq, the son of the narrator addressed the hadith to the people of Iraq (Ṣaḥīḥ Muslim 2905), and the fitnah of the Khawārij, Nahrawān, Karbalāʾ, the Qadariyyah and the Muʿtazilah all came from there. Beyond that, the hadith names no person and no century, and the Quran forbids speaking of what one has no knowledge of (Quran 17:36).")),
            .longOnly(.markdown("**Did Muḥammad ibn ʿAbd al-Wahhāb declare other Muslims disbelievers?**")),
            .longOnly(.text("He denied it in his own letters, writing that the charge was the invention of his enemies and that he did not declare a person a disbeliever except where the proof had been established against him (ad-Durar as-Saniyyah, vol. 1). Salafiyyah holds what the Salaf held: takfīr is a ruling of the Sharīʿah, not a weapon; the ruling is on the deed, and the ruling on a particular person requires that its conditions be met and its impediments removed, which belongs to the scholars. Making it loose is the way of the Khawārij, whom the Salaf fought; denying that any deed can break Islam is the opposite error of the Murjiʾah. The details are on the Kufr page.")),
            .markdown("**Why not just say “Muslim”?**"),
            .text("“Muslim” is the name Allah gave us, and it comes first:"),
            .ayah("22:78", words: 17...23),
            .text("But every sect also says “Muslim.” The Khawārij who fought ʿAlī, the Jahmiyyah who denied the attributes of Allah, and the Rāfiḍah who curse the Companions all call themselves Muslims. So when the Prophet (peace be upon him) foretold the splitting, he did not say “the saved ones are the Muslims”; he gave a description that separates the truth from the sects:"),
            .hadith("abudawud:4597", cite: "Sunan Abī Dāwūd 4597; graded ḥasan by al-Albānī", arabic: 56...83, english: [10...64]),
            .longOnly(.text("When Ḥudhayfah (may Allah be pleased with him) asked what to do if he lived to see callers at the gates of Hell who were “of our skin and speak our tongue,” the Prophet (peace be upon him) answered with the same word:")),
            .longOnly(.hadith("bukhari:3606", cite: "Ṣaḥīḥ al-Bukhārī 3606, Ṣaḥīḥ Muslim 1847", arabic: 137...140, english: [199...207])),
            .text("And in the narration quoted above he described that group as “what I and my Companions are upon.” “Salafī” is nothing but this description in one word. The Jamāʿah is not a matter of numbers. ʿAbdullāh ibn Masʿūd (may Allah be pleased with him) said:"),
            .quote(text: "“The Jamāʿah is what agrees with the truth, even if you are alone” (al-Lālakāʾī, Sharḥ Uṣūl Iʿtiqād Ahl as-Sunnah 160; Ibn al-Qayyim, Ighāthat al-Lahfān 1/70).", arabic: "الجَمَاعَةُ مَا وَافَقَ الحَقَّ وَإِن كُنتَ وَحدَكَ", dimmed: true),
            .longOnly(.markdown("**Do Salafīs reject the scholars or the madhhabs?**")),
            .longOnly(.text("No. Following the scholars is a command of Allah:")),
            .longOnly(.ayah("16:43", words: 8...14)),
            .longOnly(.ayah("4:59")),
            .longOnly(.text("The commentators explained “those in authority” as the scholars and the rulers; both are obeyed in what agrees with Allah and His Messenger, which is why the verse ends by returning every dispute to the two. And the Prophet (peace be upon him) tied the survival of knowledge to the scholars:")),
            .longOnly(.hadith("bukhari:100", cite: "Ṣaḥīḥ al-Bukhārī 100", arabic: 32...60, english: [6...71])),
            .longOnly(.text("The great Salafī scholars were themselves men of the madhhabs: Ibn Qudāmah, Ibn Taymiyyah, Ibn al-Qayyim, Ibn Rajab, Muḥammad ibn ʿAbd al-Wahhāb, Ibn Bāz, and Ibn al-ʿUthaymīn were Ḥanbalīs; adh-Dhahabī and Ibn Kathīr were Shāfiʿīs. Ibn Taymiyyah even wrote a treatise, Rafʿ al-Malām ʿan al-Aʾimmah al-Aʿlām, excusing the imāms whenever an authentic hadith seems to contradict one of their opinions. What a Salafī refuses is to put any man’s opinion above an authentic text, and that is exactly what the four imāms commanded. Imām ash-Shāfiʿī (may Allah have mercy on him) said:")),
            .longOnly(.quote(text: "“If the hadith is authentic, then it is my madhhab” (an-Nawawī, al-Majmūʿ 1/63).", arabic: "إِذَا صَحَّ الحَدِيثُ فَهُوَ مَذهَبِي", dimmed: true)),
            .longOnly(.text("And Imām Aḥmad (may Allah have mercy on him) said:")),
            .longOnly(.quote(text: "“Do not blindly follow me, nor Mālik, nor ath-Thawrī, nor al-Awzāʿī; take from where they took” (Aḥmad, related by Ibn al-Qayyim in Iʿlām al-Muwaqqiʿīn 2/139).", arabic: "لَا تُقَلِّدنِي وَلَا تُقَلِّد مَالِكًا وَلَا الثَّورِيَّ وَلَا الأَوزَاعِيَّ، وَخُذ مِن حَيثُ أَخَذُوا", dimmed: true)),
            .longOnly(.text("So a Salafī studies fiqh through the madhhabs, respects their imāms, and follows a scholar he trusts; but when the evidence is clear and an opinion contradicts it, the evidence wins, because that is what the imāms themselves said.")),
            .longOnly(.markdown("**Is everyone who is not Salafī a disbeliever?**")),
            .longOnly(.text("No. Whoever testifies that none has the right to be worshipped but Allah and that Muḥammad is His Messenger, prays our prayer, and faces our qiblah is a Muslim, and his errors and innovations, however serious, do not put him outside Islam unless they reach clear disbelief and the proof has been established against him. The Prophet (peace be upon him) said:")),
            .longOnly(.hadith("bukhari:391", cite: "Ṣaḥīḥ al-Bukhārī 391", arabic: 31...50, english: [4...40])),
            .longOnly(.hadith("bukhari:6103", cite: "Ṣaḥīḥ al-Bukhārī 6103, Ṣaḥīḥ Muslim 60a", arabic: 40...49, english: [4...23])),
            .longOnly(.text("Allah forbade denying the faith of one who shows Islam, and He named the people of the qiblah brothers even when they fight one another:")),
            .longOnly(.ayah("4:94", words: 9...16)),
            .longOnly(.ayah("49:10", words: 0...5)),
            .longOnly(.text("Shaykh al-Islam Ibn Taymiyyah (may Allah have mercy on him), who refuted every sect of his time, wrote:")),
            .longOnly(.quote(text: "“I am among the greatest of people in forbidding that a specific person be charged with disbelief, sin, or disobedience, unless it is known that the proof of the message has been established against him” (Majmūʿ al-Fatāwā 3/229).", arabic: "وَأَنَا مِن أَعظَمِ النَّاسِ نَهيًا عَن أَن يُنسَبَ مُعَيَّنٌ إِلَى تَكفِيرٍ وَتَفسِيقٍ وَمَعصِيَةٍ إِلَّا إِذَا عُلِمَ أَنَّهُ قَد قَامَت عَلَيهِ الحُجَّةُ الرِّسَالِيَّةُ", dimmed: true)),
            .longOnly(.text("A Salafī names the error an error and the innovation an innovation, and still calls its holder his brother, prays for him, and hopes for his guidance. Takfīr of Muslims for sins and errors is the mark of the Khawārij, not of the Salaf.")),
            .longOnly(.markdown("**Is Salafiyyah about appearance: the beard, the thawb, the garment above the ankles?**")),
            .longOnly(.text("The Sunnah is followed in everything, and these are part of it. The Prophet (peace be upon him) said:")),
            .longOnly(.hadith("bukhari:5892", cite: "Ṣaḥīḥ al-Bukhārī 5892", arabic: 28...33, english: [7...22])),
            .longOnly(.hadith("bukhari:5787", cite: "Ṣaḥīḥ al-Bukhārī 5787", arabic: 27...34, english: [4...17])),
            .longOnly(.text("But they are branches, not the root. The first thing the Prophet (peace be upon him) told Muʿādh to call to was tawḥīd, not clothing (Ṣaḥīḥ al-Bukhārī 1395).")),
            .longOnly(.hadith("bukhari:1395", cite: "Ṣaḥīḥ al-Bukhārī 1395, Ṣaḥīḥ Muslim 19a", arabic: 34...90, english: [0...98])),
            .longOnly(.text("A man with a beard and an innovated creed is far from the Salaf, and a man who has just accepted Islam and knows nothing yet of these matters is nearer to them than he. The core of Salafiyyah is the tawḥīd of Allah and ittibāʿ (إِتِّبَاع, from ت-ب-ع, to follow) of His Messenger; appearance follows from that and never replaces it:")),
            .longOnly(.ayah("49:13", words: 11...15)),
            .longOnly(.hadith("muslim:2564c", cite: "Ṣaḥīḥ Muslim 2564", arabic: 28...39, english: [0...20])),
            .longOnly(.markdown("**Is Salafiyyah the way of the Khawārij or of extremists?**")),
            .longOnly(.text("It is their opposite. The Khawārij declare Muslims disbelievers for sins and rebel against the rulers; Salafiyyah forbids both. The Prophet (peace be upon him) described the Khawārij:")),
            .longOnly(.hadith("bukhari:6930", cite: "Ṣaḥīḥ al-Bukhārī 6930, Ṣaḥīḥ Muslim 1066", arabic: 63...88, english: [63...110])),
            .longOnly(.text("Ibn ʿUmar (may Allah be pleased with them both) considered them the worst of Allah’s creation, and explained their method in words al-Bukhārī placed at the head of his chapter on them:")),
            .longOnly(.quote(text: "“They went to verses that were revealed about the disbelievers and applied them to the believers” (Ibn ʿUmar, related by al-Bukhārī in the chapter heading over Ṣaḥīḥ al-Bukhārī 6930).", arabic: "إِنَّهُمُ انطَلَقُوا إِلَى آيَاتٍ نَزَلَت فِي الكُفَّارِ فَجَعَلُوهَا عَلَى المُؤمِنِينَ", dimmed: true)),
            .longOnly(.text("Salafiyyah takes the other road: patience with the rulers, advice without rebellion, and no takfīr without proof. The Prophet (peace be upon him) said:")),
            .longOnly(.hadith("bukhari:7053", cite: "Ṣaḥīḥ al-Bukhārī 7053, Ṣaḥīḥ Muslim 1849", arabic: 22...36, english: [4...44])),
            .longOnly(.hadith("muslim:1855a", cite: "Ṣaḥīḥ Muslim 1855", arabic: 56...69, english: [50...76])),
            .longOnly(.hadith("bukhari:7055", cite: "Ṣaḥīḥ al-Bukhārī 7055, Ṣaḥīḥ Muslim 1709", arabic: 65...79, english: [122...146])),
            .longOnly(.text("When the Khawārij raised their slogan “no judgement but Allah’s” against ʿAlī (may Allah be pleased with him), he said: a word of truth by which falsehood is intended (Ṣaḥīḥ Muslim 1066). That is the Salafī reading of every extremist who quotes the Quran: the verse is true, the application is false.")),
            .longOnly(.markdown("**How should a Salafī treat Muslims who differ with him?**")),
            .longOnly(.text("With justice, gentleness, and brotherhood, and with the truth stated plainly. Allah commanded:")),
            .longOnly(.ayah("5:8", words: 8...18)),
            .longOnly(.ayah("16:125", words: 0...10)),
            .longOnly(.ayah("49:11", words: 0...12)),
            .longOnly(.text("The verse before it, quoted above, calls the believers brothers (Quran 49:10), and the Prophet (peace be upon him) said:")),
            .longOnly(.hadith("muslim:2699a", cite: "Ṣaḥīḥ Muslim 2699", arabic: 78...87, english: [69...88])),
            .longOnly(.hadith("muslim:2586a", cite: "Ṣaḥīḥ Muslim 2586", arabic: 27...44, english: [0...30])),
            .longOnly(.text("Disagreement in a ruling of fiqh is not disagreement in the religion; the Companions differed in such matters and stayed brothers. Where a Muslim has fallen into an innovation, the Salafī way is to clarify the evidence, to hope for him, and never to lie about him or wrong him, because a man who wrongs his opponent has himself left the Sunnah.")),
            .longOnly(.markdown("**Does Salafiyyah reject reason?**")),
            .longOnly(.text("No. The Quran is full of commands to think, and it counts the people of understanding among the best of the believers:")),
            .longOnly(.ayah("3:190")),
            .longOnly(.ayah("3:191", words: 0...11)),
            .longOnly(.ayah("47:24")),
            .longOnly(.text("What Salafiyyah rejects is putting reason above revelation. Reason is the tool by which a person recognises that the Quran is from Allah and that Muḥammad (peace be upon him) is His Messenger; once it has established that, it submits to what they say, because the One who revealed knows and it does not. ʿUmar (may Allah be pleased with him) showed the balance at the Black Stone:")),
            .longOnly(.hadith("bukhari:1597", cite: "Ṣaḥīḥ al-Bukhārī 1597", arabic: 28...46, english: [11...42])),
            .longOnly(.text("His reason told him a stone does nothing; his reason also told him that the Prophet (peace be upon him) is followed. Ibn Taymiyyah devoted his book Darʾ Taʿāruḍ al-ʿAql wa-n-Naql to one principle: sound reason never contradicts authentic revelation, so wherever the two seem to clash, either the report is not authentic or the reasoning is not sound.")),
            .longOnly(.markdown("**Why call to Salafiyyah at all? Why not leave people as they are?**")),
            .longOnly(.text("Because the Prophet (peace be upon him) commanded it precisely for a time of differing:")),
            .longOnly(.hadith("tirmidhi:2676", cite: "Jāmiʿ at-Tirmidhī 2676; graded Ṣaḥīḥ by al-Albānī", arabic: 61...80, english: [47...88])),
            .longOnly(.text("And then, in the narration quoted above, “hold fast to my Sunnah and the Sunnah of the rightly guided caliphs” (Sunan Abī Dāwūd 4607). Calling to Salafiyyah is calling to that: not to a group, but to the Quran and the Sunnah as the Companions carried them. Allah made the call an obligation on the nation and an honour for the caller:")),
            .longOnly(.ayah("3:104")),
            .longOnly(.ayah("41:33")),
            .longOnly(.text("And the Prophet (peace be upon him) said:")),
            .longOnly(.hadith("muslim:2674", cite: "Ṣaḥīḥ Muslim 2674", arabic: 34...51, english: [0...29])),
            .longOnly(.text("The Prophet (peace be upon him) called with insight, “I and those who follow me,” as the verse quoted above says (Quran 12:108). Whoever follows him carries the same call.")),
            .longOnly(.markdown("**Is it arrogance to say “I am Salafī”?**")),
            .longOnly(.text("Not when it is said as the Salaf said it: as a statement of whom one follows and a commitment to be held to. The Prophet (peace be upon him) was commanded to say “I and those who follow me” (Quran 12:108), and the caller to Allah says “Indeed, I am of the Muslims” (Quran 41:33); neither is a boast. Ibn Taymiyyah, quoted above, said it is obligatory to accept the ascription from whoever makes it. What is forbidden is claiming purity for oneself:")),
            .longOnly(.ayah("53:32", words: 24...30)),
            .longOnly(.text("So the name is a claim that deeds must match. Whoever takes pride in the label while opposing the way of the Salaf in creed, worship, or manners has the name without the thing; and whoever follows their way has the thing, whatever he is called.")),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("Salafiyyah is the original Islam: the Quran and the Sunnah as the Companions understood them, the Atharī creed, and nothing added. The articles that follow lay out its foundations and answer the paths that departed from it."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .markdown("**Salaf (سَلَف)**: from the root س-ل-ف, “salafa,” to go before, to precede. Whatever has passed is “salaf,” and a man’s forefathers are his “aslāf.” The Quran uses the word for people who went ahead and became an example for those who came after them:"),
            .ayah("43:56"),
            .text("The Prophet (peace be upon him) used the same word for himself when he told Fāṭimah (may Allah be pleased with her) that his death was near (Ṣaḥīḥ al-Bukhārī 6285, quoted above under The Name “Salafī”). In the religion, “the Salaf” are the Righteous Predecessors named above: the Companions, the Tābiʿūn, and their followers, together with every scholar after them who kept to their path."),
            .markdown("**Salafī (سَلَفِي)** and **Salafiyyah (السَّلَفِيَّة)**: the ascription (نِسبَة) to the Salaf, exactly as “Madanī” is the ascription to Madinah and “Ḥanbalī” the ascription to Imām Aḥmad ibn Ḥanbal. It names a methodology, not a party: taking the Quran and the Sunnah with the understanding of the first generations. Nobody founded it, nobody owns it, and nobody joins it by registering; a person is Salafī to the extent that he actually follows the Salaf. That is why Ibn Taymiyyah said there is no blame on one who manifests the way of the Salaf and ascribes himself to it, for their way can be nothing but the truth (Majmūʿ al-Fatāwā 4/149, quoted earlier in this article)."),
            .markdown("**Khalaf (خَلَف)**: from the root خ-ل-ف, to come after, to succeed. The Khalaf are the later generations, and in the books of creed the word usually means those later scholars who left the plain method of the Salaf for the methods of kalām. The saying “the way of the Salaf is safer, but the way of the Khalaf is more knowledgeable and wiser” is the saying Shaykh al-Islam Ibn Taymiyyah (may Allah have mercy on him) refuted in al-Fatwā al-Ḥamawiyyah: whoever is safest is also the most knowing and the wisest, because safety in the religion comes only from knowledge. The Quran uses the related word “khalf” for successors who went astray:"),
            .ayah("19:59"),
            .markdown("**Ahl as-Sunnah wa-l-Jamāʿah (أَهل السُّنَّة وَالجَمَاعَة)**: “the People of the Sunnah and the Congregation.” Sunnah is the way of the Prophet (peace be upon him); Jamāʿah, from ج-م-ع, to gather, is the body of the Companions and whoever gathers upon what they were upon. The name is taken from the Prophet’s own description of the one group that is saved:"),
            .hadith("ibnmajah:3993", cite: "Sunan Ibn Mājah 3993; graded Ṣaḥīḥ by al-Albānī", arabic: 29...50, english: [0...29]),
            .markdown("**Ahl al-Hadith (أَهل الحَدِيث)** and **Ahl al-Athar (أَهل الأَثَر)**: “the People of Hadith” and “the People of Narration.” Athar, from أ-ث-ر, is a trace or footprint, and so a transmitted report from the Prophet (peace be upon him) or from the Salaf. These are the names the early imāms used for those who built their religion on transmitted reports rather than on opinion. When at-Tirmidhī recorded the hadith of the aided group, he related that his teacher Imām al-Bukhārī said, from his own teacher ʿAlī ibn al-Madīnī (may Allah have mercy on them both):"),
            .quote(text: "“They are the people of hadith” (Jāmiʿ at-Tirmidhī, the words of al-Bukhārī from ʿAlī ibn al-Madīnī recorded after hadiths 2192 and 2229).", arabic: "هُم أَصحَابُ الحَدِيثِ", dimmed: true),
            .text("Imām Aḥmad (may Allah have mercy on him) said the same: if the aided group is not the people of hadith, he did not know who they are (al-Ḥākim, Maʿrifat ʿUlūm al-Hadith p. 2; al-Khaṭīb al-Baghdādī, Sharaf Aṣḥāb al-Hadith p. 27)."),
            .markdown("**Aṭ-Ṭāʾifah al-Manṣūrah (الطَّائِفَة المَنصُورَة)**: “the Aided Group,” from Ṭāʾifah, a group, and naṣr, help and victory. The Prophet (peace be upon him) said:"),
            .hadith("bukhari:3641", cite: "Ṣaḥīḥ al-Bukhārī 3641, Ṣaḥīḥ Muslim 1920", arabic: 26...47, english: [6...53]),
            .markdown("**Al-Firqah an-Nājiyah (الفِرقَة النَّاجِيَة)**: “the Saved Sect,” from faraqa, to split apart, and naja, to be saved. It is the one group of the seventy-three that the Prophet (peace be upon him) called the Jamāʿah in the narration quoted above. Abū Hurayrah (may Allah be pleased with him) narrated the prophecy of the splitting:"),
            .hadith("abudawud:4596", cite: "Sunan Abī Dāwūd 4596; graded ḥasan ṣaḥīḥ by al-Albānī", arabic: 26...47, english: [4...35]),
            .markdown("**Al-Ghurabāʾ (الغُرَبَاء)**: “the Strangers,” plural of gharīb, one who is far from home and unfamiliar to those around him. The Prophet (peace be upon him) foretold that those who hold to the original Islam would one day look like strangers even among the Muslims:"),
            .hadith("muslim:145", cite: "Ṣaḥīḥ Muslim 145", arabic: 39...47, english: [0...21]),
            .markdown("**Manhaj (مَنهَج)**: from ن-ه-ج; a “nahj” is a clear, open road. In the religion the manhaj is the method by which a person receives, understands, and practises Islam: where he takes his creed from, how he reads the texts, how he treats rulers, scholars, and opponents. The Salafī manhaj is the Companions’ method. Allah used the word for the path He laid down:"),
            .ayah("5:48", words: 24...28),
            .markdown("**Ittibāʿ (اتِّبَاع)**: following, from ت-ب-ع, to walk in someone’s footsteps: accepting a matter of religion because the Prophet (peace be upon him) said it or did it, together with its evidence. Its opposite is ibtidāʾ, inventing. Allah made ittibāʿ the proof of love for Him:"),
            .ayah("3:31"),
            .markdown("**“Wahhābī” (وَهَّابِي)**: a label coined by opponents for the followers of Shaykh Muḥammad ibn ʿAbd al-Wahhāb (may Allah have mercy on him) (d. 1206 AH), the scholar of Najd who called the people back to the tawḥīd of the Quran and to the creed of Imām Aḥmad. He founded no school and named nothing after himself, and the name is not even his own: ʿAbd al-Wahhāb was his father, who was not the caller. Al-Wahhāb, “the Bestower,” is one of the names of Allah:"),
            .ayah("38:9"),
            .markdown("**Ḥizbiyyah (حِزبِيَّة)**: partisanship, from Ḥizb, a party or faction: loyalty and enmity for the sake of a group, its leader, or its label instead of for the sake of the truth. Allah counted it among the marks of those who divided their religion:"),
            .ayah("30:32"),
            .ayah("23:53"),
            .text("The only party a Muslim belongs to is the one Allah named:"),
            .ayah("58:22", words: 37...50),
            .markdown("**Bidʿah (بِدعَة)**: innovation, from ب-د-ع, to bring something into being with no prior example; Allah is al-Badīʿ, “Originator of the heavens and the earth” (Quran 2:117)."),
            .ayah("2:117", words: 0...2),
            .markdown("In the religion, ash-Shāṭibī (may Allah have mercy on him) defined it in al-Iʿtiṣām as an invented way in the religion that imitates the legislated way and is followed in order to draw near to Allah. The Prophet (peace be upon him) said:"),
            .hadith("bukhari:2697", cite: "Ṣaḥīḥ al-Bukhārī 2697, Ṣaḥīḥ Muslim 1718", arabic: 29...38, english: [4...22]),
            .markdown("**Sunnah (سُنَّة)**: from س-ن-ن; a way or established practice. In the language it can be good or bad, which is why the Prophet (peace be upon him) spoke of “whoever sets a good sunnah in Islam” and “whoever sets a bad sunnah” (Ṣaḥīḥ Muslim 1017)."),
            .hadith("muslim:1017a", cite: "Ṣaḥīḥ Muslim 1017", arabic: 179...220, english: [277...346]),
            .markdown("In the religion it is his way: his sayings, actions, and approvals, and, in the books of creed, the whole of Islam as he left it, the opposite of bidʿah. He said of those who wanted a worship other than his:"),
            .hadith("bukhari:5063", cite: "Ṣaḥīḥ al-Bukhārī 5063", arabic: 119...124, english: [143...161]),
            .markdown("**Al-Qurūn ath-Thalāthah (القُرُون الثَّلَاثَة)**: “the three generations.” A qarn is the people of one age. The three are the Companions, the Tābiʿūn, and the Atbāʿ at-Tābiʿīn, whom the Prophet (peace be upon him) called the best of people in the hadith quoted above (Ṣaḥīḥ al-Bukhārī 2652). Their era is the reference point of Salafiyyah: whatever was not religion then is not religion now."),
        ]),
    ]
}

struct QuranSunnahView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: the Quran and the authentic Sunnah are the two sources of Islam; both are revelation, both are binding, and everything else is judged by them.")
                }

                Section(header: ArticleHeader("THE QURAN")) {
                    ArticleRootCard("quran")

                    ArticleParagraph(articleMarkdown: "The **Quran (القُرآن)** is the speech of Allah, revealed to Muḥammad (peace be upon him) through Jibrīl, preserved letter by letter, and protected by Allah Himself:")
                    ScriptureQuote(quran: "15:9")

                    ScriptureQuote(quran: "4:82")

                    ArticleParagraph(verbatim: "It is the first source, the criterion, and the thing every Muslim is commanded to follow:")
                    ScriptureQuote(quran: "7:3")
                }

                Section(header: ArticleHeader("THE SUNNAH")) {
                    ArticleRootCard("sunnah")

                    ArticleParagraph(articleMarkdown: "The **Sunnah (السُّنَّة)** is the way of the Prophet (peace be upon him): his sayings, actions, and approvals, transmitted in the hadith. It is revelation too, for he did not speak the religion from himself:")
                    ScriptureQuote(quran: "53:3-4")

                    ArticleParagraph(verbatim: "Obeying him is obeying Allah, and his rulings are binding exactly like the Quran’s:")
                    ScriptureQuote(quran: "4:80", words: 0...5)

                    ScriptureQuote(quran: "59:7", words: 23...36)

                    ScriptureQuote(quran: "4:65")

                    ScriptureQuote(quran: "33:36", words: 0...15)

                    ArticleParagraph(verbatim: "The Sunnah explains the Quran. The Quran commands prayer, zakāh, and Ḥajj; the Sunnah shows how to pray, how much to pay, and what to do at each station. Allah gave the Prophet (peace be upon him) that role:")
                    ScriptureQuote(quran: "16:44", words: 2...9)

                    ArticleTableCard("The Sunnah explains the Quran", columns: ["The Quran commands", "The Sunnah shows"], rows: [
                        ["Prayer", "How to pray"],
                        ["Zakāh", "How much to pay"],
                        ["Ḥajj", "What to do at each station"],
                    ])

                    ArticleParagraph(verbatim: "The Prophet (peace be upon him) said:")
                    ScriptureQuote(hadith: "bukhari:7280", cite: "Ṣaḥīḥ al-Bukhārī 7280", arabic: 26...49, english: 4...42)
                    #if os(iOS)
                    ArticleFigureCard("obeyWord")
                    #endif
                }

                Section(header: ArticleHeader("THE TWO ARE NEVER SEPARATED")) {
                    ArticleParagraph(verbatim: "Anyone who says “the Quran is enough” has rejected the Quran, because the Quran commands obedience to the Messenger in dozens of verses. And anyone who accepts hadith but reinterprets the Quran by opinion has left the Sunnah, because the Sunnah is the explanation of the Quran. The Prophet (peace be upon him) foretold both errors:")
                    ScriptureQuote(hadith: "bukhari:7288", cite: "Ṣaḥīḥ al-Bukhārī 7288, Ṣaḥīḥ Muslim 1337", arabic: 21...44, english: 4...58)

                    ArticleVersus(ArticleVersus.Side("“The Quran is enough”", caption: "Whoever says it has rejected the Quran, because the Quran commands obedience to the Messenger in dozens of verses."),
                                  ArticleVersus.Side("The Quran by opinion", caption: "Whoever accepts hadith but reinterprets the Quran by opinion has left the Sunnah, because the Sunnah is the explanation of the Quran."), quranic: false)

                    ArticleParagraph(verbatim: "Allah tied the answer to every dispute to the two together:")
                    ScriptureQuote(quran: "4:59", words: 0...17)

                    ArticleParagraph(verbatim: "Referring to Allah is referring to His Book, and referring to the Messenger after his passing is referring to his Sunnah. Whoever has these two, understood as the Companions understood them, has the whole religion.")
                    #if os(iOS)
                    ArticleFigureCard("sunnahDetails")
                    #endif
                }

                Section(header: ArticleHeader("HOW A HADITH IS TRUSTED")) {
                    ArticleParagraph(articleMarkdown: "The Sunnah was preserved through chains of narrators (**isnād**) examined man by man. A hadith is **Ṣaḥīḥ** (authentic) when every narrator is trustworthy and precise, the chain is connected, and the text has no hidden defect or contradiction of stronger reports; **ḥasan** (good) when slightly below that; **Ḍaʿīf** (weak) when a condition fails; and **mawḍūʿ** (fabricated) when it is a lie. Only Ṣaḥīḥ and ḥasan reports are evidence. Every hadith quoted in these pages is from those two grades, with the collection and number given so that it can be checked.")

                    ScriptureQuote(hadith: "bukhari:108", cite: "Ṣaḥīḥ al-Bukhārī 108", arabic: 27...34, english: 20...35)

                    ArticleTreeCard("The grades of a hadith", note: "Only Ṣaḥīḥ and ḥasan reports are evidence", branches: [
                        ArticleBranch("Ṣaḥīḥ", "**Authentic:** every narrator is trustworthy and precise, the chain is connected, and the text has no hidden defect or contradiction of stronger reports."),
                        ArticleBranch("Ḥasan", "**Good:** slightly below that."),
                        ArticleBranch("Ḍaʿīf", "**Weak:** a condition fails."),
                        ArticleBranch("Mawḍūʿ", "**Fabricated:** it is a lie."),
                    ])
                    #if os(iOS)
                    ArticleFigureCard("sahihTests")
                    #endif
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Is the Sunnah revelation?**")
                        ArticleParagraph(verbatim: "Yes. The verse quoted above says the Prophet (peace be upon him) does not speak from inclination (Quran 53:3-4), and he said so himself:")
                        ScriptureQuote(hadith: "abudawud:4604", cite: "Sunan Abī Dāwūd 4604; graded Ṣaḥīḥ by al-Albānī", arabic: 37...42, english: 4...14)

                        ArticleParagraph(verbatim: "The Quran calls this second revelation “wisdom” and mentions it beside the Book:")
                        ScriptureQuote(quran: "4:113", words: 18...27)

                        ArticleParagraph(verbatim: "Imām ash-Shāfiʿī (may Allah have mercy on him) wrote in ar-Risālah that the people of knowledge of the Quran whom he trusted said the “wisdom” here is the Sunnah of the Messenger of Allah; the same pairing of “the Book and wisdom” runs through the Quran (Quran 2:129, 33:34, 62:2). The difference between the two is in the wording, not in the authority: the Quran is the very words of Allah, recited and inimitable; the Sunnah is the meaning from Allah in the words of the Prophet (peace be upon him).")
                        ScriptureQuote(quran: "2:129", words: 8...10)
                        ScriptureQuote(quran: "33:34", words: 0...8)
                        ScriptureQuote(quran: "62:2", words: 11...13)

                        ArticleParagraph(articleMarkdown: "**Can a Muslim follow the Quran alone?**")
                        ArticleParagraph(verbatim: "No, because the Quran itself commands obedience to the Messenger, as the verses quoted above show (Quran 4:80, 59:7, 4:65, 16:44). Whoever drops the Sunnah has disobeyed the Quran. The Prophet (peace be upon him) foretold the very words such a person would use:")
                        ScriptureQuote(hadith: "abudawud:4604", cite: "Sunan Abī Dāwūd 4604; graded Ṣaḥīḥ by al-Albānī", arabic: 44...64, english: 16...55)

                        ArticleParagraph(verbatim: "A woman from Banū Asad once told ʿAbdullāh ibn Masʿūd (may Allah be pleased with him) that she had read the whole Quran and not found in it the curse he narrated. The exchange is the Companions’ answer to the whole idea:")
                        ScriptureQuote(hadith: "bukhari:4886", cite: "Ṣaḥīḥ al-Bukhārī 4886, Ṣaḥīḥ Muslim 2125", arabic: 45...88, english: 77...150)

                        ArticleParagraph(verbatim: "And in practice it cannot be done. The Quran commands prayer but does not give the number of its units, the words of its bowing and prostration, or its times in detail; it commands zakāh but not the amounts and thresholds; it commands Ḥajj but not its rites station by station. All of that is in the Sunnah, and the Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:631", cite: "Ṣaḥīḥ al-Bukhārī 631", arabic: 73...76, english: 98...104)
                        ScriptureQuote(hadith: "muslim:1297", cite: "Ṣaḥīḥ Muslim 1297", arabic: 43...53, english: 20...43)

                        ArticleParagraph(verbatim: "A “Quran-only” prayer does not exist.")

                        ArticleParagraph(articleMarkdown: "**How do we know a hadith is authentic?**")
                        ArticleParagraph(verbatim: "By the isnād, the chain of narrators, examined man by man for honesty and precision, and by comparing the text with what the other reliable narrators transmitted. The Salaf treated this as part of the religion itself. Muḥammad ibn Sīrīn (may Allah have mercy on him), the student of the Companions, said:")
                        ScriptureQuote(hadith: "muslim:26", cite: "Muqaddimah of Ṣaḥīḥ Muslim 26", arabic: 29...36, english: 62...75)

                        ArticleParagraph(verbatim: "And ʿAbdullāh ibn al-Mubārak (may Allah have mercy on him) said:")
                        ScriptureQuote(hadith: "muslim:#7399", cite: "Muqaddimah of Ṣaḥīḥ Muslim 32", arabic: 24...33, english: 0...23)

                        ArticleParagraph(verbatim: "The result is the grading described above: Ṣaḥīḥ, ḥasan, Ḍaʿīf, mawḍūʿ. It is not guesswork; the biographies of many thousands of narrators, with their teachers, students, dates, and travels, were recorded and cross-checked, and a narrator found to lie in hadith was rejected.")

                        ArticleParagraph(articleMarkdown: "**Is a hadith narrated by a single chain (āḥād) accepted in creed?**")
                        ArticleParagraph(verbatim: "Yes, when it is authentic. The Prophet (peace be upon him) sent single Companions to teach entire peoples their creed, and the greatest matter of creed first of all:")
                        ScriptureQuote(hadith: "bukhari:1395", cite: "Ṣaḥīḥ al-Bukhārī 1395, Ṣaḥīḥ Muslim 19a", arabic: 28...56, english: 9...28)

                        ArticleParagraph(verbatim: "The Companions acted on a single man’s report in the middle of the prayer:")
                        ScriptureQuote(hadith: "bukhari:403", cite: "Ṣaḥīḥ al-Bukhārī 403", arabic: 21...55, english: 0...58)

                        ArticleParagraph(verbatim: "Al-Bukhārī gave this its own book in his Ṣaḥīḥ, Kitāb Akhbār al-Āḥād, on accepting the report of a single truthful narrator in the adhān, the prayer, fasting, inheritance, and rulings. The Companions did not divide the Prophet’s words into what binds in action and what may be doubted in belief; whatever was established from him was believed and acted upon. That is the way of the Salaf, and the later distinction is an innovation of the people of kalām.")

                        ArticleParagraph(articleMarkdown: "**Can reason or taste override an authentic hadith?**")
                        ArticleParagraph(verbatim: "No. The verses quoted above leave a believer no choice once Allah and His Messenger have decided (Quran 33:36, 4:65), and Allah warned:")
                        ScriptureQuote(quran: "24:63", words: 15...26)

                        ArticleParagraph(verbatim: "Imām ash-Shāfiʿī (may Allah have mercy on him) said:")
                        ScriptureQuote(text: "“The Muslims are agreed that whoever has the Sunnah of the Messenger of Allah (peace be upon him) made clear to him may not leave it for the saying of anyone among the people” (ash-Shāfiʿī, related by Ibn al-Qayyim in Iʿlām al-Muwaqqiʿīn 1/6).", arabic: "أَجمَعَ المُسلِمُونَ عَلَى أَنَّ مَنِ استَبَانَت لَهُ سُنَّةُ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ لَم يَكُن لَهُ أَن يَدَعَهَا لِقَولِ أَحَدٍ مِنَ النَّاسِ", dimmed: true)

                        ArticleParagraph(verbatim: "And Imām Aḥmad (may Allah have mercy on him) said:")
                        ScriptureQuote(text: "“Whoever rejects a hadith of the Messenger of Allah (peace be upon him) is on the brink of destruction” (Ibn al-Jawzī, Manāqib al-Imām Aḥmad, p. 249).", arabic: "مَن رَدَّ حَدِيثَ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ فَهُوَ عَلَى شَفَا هَلَكَةٍ", dimmed: true)

                        ArticleParagraph(verbatim: "A hadith may be examined for authenticity, and its meaning may be understood in the light of other texts; that is scholarship. But “it does not suit my reason” or “it does not suit my taste” is not an argument against revelation; it is a description of the speaker.")

                        ArticleParagraph(articleMarkdown: "**Is the Quran preserved letter by letter?**")
                        ArticleParagraph(verbatim: "Yes, as Allah promised in the verse quoted above (Quran 15:9). It was memorised by the Companions in the Prophet’s lifetime, written down as it came, and reviewed with Jibrīl every year:")
                        ScriptureQuote(hadith: "bukhari:4998", cite: "Ṣaḥīḥ al-Bukhārī 4998", arabic: 17...35, english: 0...27)

                        ArticleParagraph(verbatim: "After the Prophet’s death, Abū Bakr had it collected from the written pieces and the memories of the Ḥuffāẓ, with Zayd ibn Thābit (may Allah be pleased with them) in charge:")
                        ScriptureQuote(hadith: "bukhari:4986", cite: "Ṣaḥīḥ al-Bukhārī 4986", arabic: 184...191, english: 302...331)

                        ArticleParagraph(verbatim: "ʿUthmān (may Allah be pleased with him) then had that text copied and sent a copy to every region (Ṣaḥīḥ al-Bukhārī 4987), and every Quran in the world today is that text.")
                        ScriptureQuote(hadith: "bukhari:4987", cite: "Ṣaḥīḥ al-Bukhārī 4987", arabic: 71...142, english: 109...218)
                        ArticleParagraph(verbatim: "The variant readings (qirāʾāt) are not corruption; they are readings drawn from the seven modes (aḥruf) in which it was revealed, each carried by unbroken chains back to the Prophet (peace be upon him):")
                        ScriptureQuote(hadith: "bukhari:4991", cite: "Ṣaḥīḥ al-Bukhārī 4991", arabic: 39...52, english: 4...48)

                        ArticleParagraph(verbatim: "When ʿUmar heard Hishām ibn Ḥakīm (may Allah be pleased with them) recite Sūrat al-Furqān differently from how he had learnt it, the Prophet (peace be upon him) heard both and said of each, “thus it was revealed,” and told them the Quran was revealed upon seven modes (Ṣaḥīḥ Muslim 818).")
                        ScriptureQuote(hadith: "muslim:818a", cite: "Ṣaḥīḥ Muslim 818, Ṣaḥīḥ al-Bukhārī 2419", arabic: 27...133, english: 0...171)

                        ArticleParagraph(articleMarkdown: "**What is abrogation (naskh)?**")
                        ArticleParagraph(verbatim: "Abrogation is Allah replacing one ruling with a later one, by His knowledge and wisdom, the way a physician changes the dose as the patient grows. He announced it in the Quran:")
                        ScriptureQuote(quran: "2:106")

                        ArticleParagraph(verbatim: "The qiblah was changed from Jerusalem to the Kaʿbah (Quran 2:144).")
                        ScriptureQuote(quran: "2:144", words: 9...13)
                        ArticleParagraph(verbatim: "And the Prophet (peace be upon him) abrogated some of his own earlier rulings:")
                        ScriptureQuote(hadith: "muslim:977a", cite: "Ṣaḥīḥ Muslim 977", arabic: 55...59, english: 0...11)

                        ArticleParagraph(verbatim: "Three rules keep it in its place. Only revelation abrogates revelation: no scholar, ruler, or age abrogates anything. Abrogation is known only by a text or by the report of the Companions, never by someone deciding that a ruling is out of date. And abrogation ended with the Prophet’s death, because revelation ended with it.")

                        ArticleParagraph(articleMarkdown: "**What is a hadith qudsī, and how does it differ from the Quran?**")
                        ArticleParagraph(articleMarkdown: "A **hadith qudsī (حَدِيث قُدسِي)** is a report in which the Prophet (peace be upon him) relates words from his Lord, such as:")
                        ScriptureQuote(hadith: "muslim:2577a", cite: "Ṣaḥīḥ Muslim 2577", arabic: 49...60, english: 0...21)

                        ArticleParagraph(verbatim: "Its meaning is from Allah and it is attributed to Him, but it is not Quran. The Quran is the very words of Allah, transmitted by mass narration with no doubt in a single letter, recited in prayer, a miracle in its wording, and, in the view of the four madhhabs, not to be touched without purification. A hadith qudsī is transmitted like any other hadith, through an isnād that is graded Ṣaḥīḥ, ḥasan, or weak; it is not recited in prayer and carries no claim of inimitable wording. So the Quran is in a class by itself, and a hadith qudsī is in the class of the Sunnah.")

                        ArticleParagraph(articleMarkdown: "**What is the punishment for fabricating hadith?**")
                        ArticleParagraph(verbatim: "A seat in the Fire. The threat quoted above, that whoever lies upon the Prophet (peace be upon him) intentionally should take his seat in the Fire (Ṣaḥīḥ al-Bukhārī 108), was narrated by so many Companions that the scholars count it mutawātir. And he (peace be upon him) extended it to whoever passes a lie on:")
                        ScriptureQuote(hadith: "ibnmajah:38", cite: "Sunan Ibn Mājah 38; graded Ṣaḥīḥ by al-Albānī", arabic: 35...45, english: 4...22)

                        ArticleParagraph(verbatim: "Lying about him is worse than lying about anyone else, because it is a lie about the religion of Allah that misleads everyone who hears it. This is why the scholars of hadith named the fabricators openly in the books of weak narrators, and why the Salaf considered exposing a liar in hadith an act of sincere advice to the Muslims, not backbiting.")

                        ArticleParagraph(articleMarkdown: "**Do the grades (Ṣaḥīḥ, ḥasan, Ḍaʿīf, mawḍūʿ) mean the Sunnah is uncertain?**")
                        ArticleParagraph(verbatim: "No; they mean the opposite. The grades exist because the Muslims refused to accept anything about their Prophet without proof. Allah commanded that very care:")
                        ScriptureQuote(quran: "49:6", words: 0...7)

                        ArticleParagraph(verbatim: "Muḥammad ibn Sīrīn (may Allah have mercy on him) described how the isnād became the standard:")
                        ScriptureQuote(hadith: "muslim:27", cite: "Muqaddimah of Ṣaḥīḥ Muslim 27", arabic: 17...41, english: 0...44)

                        ArticleParagraph(verbatim: "No other nation can trace the words of its prophet man by man back to his mouth; Ibn Ḥazm wrote that the transmission of a trustworthy narrator from a trustworthy narrator, connected all the way to the Prophet (peace be upon him), is something Allah gave to the Muslims alone among all the religions (al-Fiṣal), and as-Suyūṭī gathered such statements in Tadrīb ar-Rāwī. A weak hadith is not “the Sunnah being uncertain”; it is the Sunnah being guarded, a report that failed the test and was set aside so that what passed could be trusted completely. The authentic Sunnah, preserved through this science, is as certain as the religion itself.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Is the Sunnah revelation?**")
                        ArticleParagraph(verbatim: "Yes. The verse quoted above says the Prophet (peace be upon him) does not speak from inclination (Quran 53:3-4), and he said so himself:")
                        ScriptureQuote(hadith: "abudawud:4604", cite: "Sunan Abī Dāwūd 4604; graded Ṣaḥīḥ by al-Albānī", arabic: 37...42, english: 4...14)

                        ArticleParagraph(articleMarkdown: "**Can a Muslim follow the Quran alone?**")
                        ArticleParagraph(verbatim: "No, because the Quran itself commands obedience to the Messenger, as the verses quoted above show (Quran 4:80, 59:7, 4:65, 16:44). Whoever drops the Sunnah has disobeyed the Quran. The Prophet (peace be upon him) foretold the very words such a person would use:")
                        ScriptureQuote(hadith: "abudawud:4604", cite: "Sunan Abī Dāwūd 4604; graded Ṣaḥīḥ by al-Albānī", arabic: 44...64, english: 16...55)

                        ArticleParagraph(verbatim: "And in practice it cannot be done. The Quran commands prayer but does not give the number of its units, the words of its bowing and prostration, or its times in detail; it commands zakāh but not the amounts and thresholds; it commands Ḥajj but not its rites station by station. All of that is in the Sunnah, and the Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:631", cite: "Ṣaḥīḥ al-Bukhārī 631", arabic: 73...76, english: 98...104)
                        ScriptureQuote(hadith: "muslim:1297", cite: "Ṣaḥīḥ Muslim 1297", arabic: 43...53, english: 20...43)

                        ArticleParagraph(verbatim: "A “Quran-only” prayer does not exist.")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Two sources, both revelation, both binding: the Book of Allah and the Sunnah of His Messenger. Whatever agrees with them is accepted, and whatever contradicts them is rejected, whoever said it.")
                }

                ArticleSourcesSection(article: "QuranSunnahView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Quran and Sunnah")
        .englishArticle().selectableArticleList(article: "QuranSunnahView")
    }
}

struct ShirkView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "ShirkView")
            }
            .themedListRowBackground()
        }
        .navigationTitle(AppLanguage.article("Shirk"))
        .englishArticle().selectableArticleList(article: "ShirkView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: shirk is giving any of Allah's rights to other than Him. It is the one sin Allah does not forgive if a person dies upon it, and the opposite of the tawḥīd every prophet called to."),
            .root("shirk"),
        ]),
        ArticleSection("WHAT IS SHIRK?", [
            .markdown("**Shirk (شِرك)** means “association”: making a partner (**sharīk**) for Allah in what belongs only to Him. Its opposite is **tawḥīd (تَوحِيد)**, singling Allah out. Tawḥīd has three parts, and shirk can enter each:"),
            .markdown("• **In lordship (rubūbiyyah)**: believing that anyone besides Allah creates, provides, or controls the universe."),
            .markdown("• **In worship (ulūhiyyah)**: directing any act of worship to other than Allah: supplication, sacrifice, vows, prostration, fear, hope, reliance, seeking help from the dead or absent in what only Allah can do."),
            .markdown("• **In names and attributes**: giving creation what belongs to Allah alone, such as knowledge of the unseen, or giving Allah the qualities of creation."),
            .tree("Shirk", arabic: "شِرك", note: "It can enter each of the three parts of tawḥīd", branches: [
                ArticleBranch("In lordship", "Believing that anyone besides Allah creates, provides, or controls the universe."),
                ArticleBranch("In worship", "Directing any act of worship to other than Allah."),
                ArticleBranch("In names and attributes", "Giving creation what belongs to Allah alone, or giving Allah the qualities of creation."),
            ]),
            .text("The pagans of Makkah already believed Allah was the Creator; their shirk was in worship, praying to others so that they would bring them near to Him:"),
            .ayah("39:3", words: 4...32),
            .ayah("31:25"),
            .versus(ArticleVersus.Side("What the pagans believed", caption: "The pagans of Makkah already believed Allah was the Creator."),
                    ArticleVersus.Side("Where their shirk was", caption: "In worship: praying to others so that they would bring them near to Him."), quranic: false),
        ]),
        ArticleSection("THE GRAVEST OF ALL SINS", [
            .ayah("4:48"),
            .ayah("31:13"),
            .ayah("5:72", words: 18...32),
            .ayah("39:65"),
            .text("Ibn Masʿūd (may Allah be pleased with him) asked the Prophet (peace be upon him) which sin is the greatest in the sight of Allah. He said:"),
            .hadith("bukhari:4477", cite: "Ṣaḥīḥ al-Bukhārī 4477", arabic: 33...38, english: [16...28]),
            .hadith("bukhari:4497", cite: "Ṣaḥīḥ al-Bukhārī 4497", arabic: 30...39, english: [14...31]),
            .text("And Jābir (may Allah be pleased with him) narrated:"),
            .hadith("muslim:93a", cite: "Ṣaḥīḥ Muslim 93", arabic: 36...50, english: [12...37]),
            .figure("shirkScale"),
            .figure("shirkWord"),
        ]),
        ArticleSection("THE RIGHT OF ALLAH", [
            .text("Muʿādh ibn Jabal (may Allah be pleased with him) was riding behind the Prophet (peace be upon him) when he asked him:"),
            .hadith("bukhari:2856", cite: "Ṣaḥīḥ al-Bukhārī 2856", arabic: 40...82, english: [18...85]),
            .text("This is why every prophet began with tawḥīd before anything else, and why the Prophet (peace be upon him) told Muʿādh, when he sent him to Yemen, to make it the first thing he called to (Ṣaḥīḥ al-Bukhārī 7372)."),
            .hadith("bukhari:7372", cite: "Ṣaḥīḥ al-Bukhārī 7372, Ṣaḥīḥ Muslim 19a", arabic: 49...64, english: [0...39]),
        ]),
        ArticleSection("FORMS OF SHIRK TODAY", [
            .markdown("**Major shirk (الشِّرك الأَكبَر)** takes a person out of Islam. It includes: calling upon the dead, saints, or prophets for help, rescue, or children; sacrificing or vowing to other than Allah; prostrating to a grave or a shaykh; believing that anyone besides Allah knows the unseen or controls the universe; and giving anyone the right to make lawful and unlawful in place of Allah:"),
            .ayah("46:5"),
            .ayah("9:31"),
            .tree("Major shirk", arabic: "الشِّرك الأَكبَر", note: "Takes a person out of Islam", branches: [
                ArticleBranch("Calling upon the dead", "Or saints, or prophets, for help, rescue, or children."),
                ArticleBranch("Sacrifice and vows", "To other than Allah."),
                ArticleBranch("Prostration", "To a grave or a shaykh."),
                ArticleBranch("The unseen and the universe", "Believing that anyone besides Allah knows the unseen or controls the universe."),
                ArticleBranch("Lawful and unlawful", "Giving anyone the right to make lawful and unlawful in place of Allah."),
            ]),
            .markdown("**Minor shirk (الشِّرك الأَصغَر)** does not take one out of Islam but is greater than every other sin: showing off in worship (**riyāʾ (رِيَاء)**, from ر-أ-ي, to see: doing an act so that people will see it), swearing by other than Allah, and saying “what Allah wills and you will.” The Prophet (peace be upon him) said:"),
            .hadith("ahmed:23630", cite: "Musnad Aḥmad 23630; graded Ṣaḥīḥ by al-Albānī, Ṣaḥīḥ al-Jāmiʿ 1555", arabic: 23...38, text: "“The thing I fear most for you is minor shirk.” They said: And what is minor shirk, O Messenger of Allah? He said: “Showing off”"),
            .tree("Minor shirk", arabic: "الشِّرك الأَصغَر", note: "Does not take one out of Islam, but is greater than every other sin", branches: [
                ArticleBranch("Showing off", "In worship (riyāʾ): doing an act so that people will see it."),
                ArticleBranch("Swearing", "By other than Allah."),
                ArticleBranch("Saying", "“What Allah wills and you will.”"),
            ]),
            .text("Amulets, charms, omens, and going to fortune-tellers also fall under shirk, because they attach the heart to other than Allah for benefit and protection."),
        ]),
        ArticleSection("THE CURE", [
            .text("The cure for shirk is knowing Allah: that He alone creates, provides, hears, answers, and is near, so that the heart has no reason to turn to anyone else:"),
            .ayah("2:186"),
            .ayah("72:18"),
        ]),
        ArticleSection("COMMON QUESTIONS", [
            .markdown("**Is calling upon the dead or the saints for help shirk?**"),
            .text("Yes, when it is for what only Allah can give: cure, provision, children, rescue from distress, forgiveness. This is the very shirk of the people of Makkah, who did not believe their idols created the world but called on them as intercessors and helpers (see 39:3 above). Allah described the dead and absent who are called upon:"),
            .ayah("35:13-14", words: 20...41),
            .ayah("46:6"),
            .ayah("27:62"),
            .longOnly(.text("Allah also commanded, in the āyah quoted above, that no one be invoked with Him (72:18), and the Prophet (peace be upon him) said that whoever dies calling on a rival to Allah enters the Fire (Ṣaḥīḥ al-Bukhārī 4497, above). It makes no difference whether the one called upon is an idol, a prophet, or a righteous walī (وَلِي, from و-ل-ي, nearness: one close to Allah): the righteous themselves seek nearness to Allah and hope for His mercy (17:57). A living person may be asked for what he is able to do; the dead, even if they heard, could not answer (Quran 35:14, above), and nothing gives them the power to grant it.")),
            .shortOnly(.text("Allah also commanded, in the āyah quoted above, that no one be invoked with Him (72:18), and the Prophet (peace be upon him) said that whoever dies calling on a rival to Allah enters the Fire (Ṣaḥīḥ al-Bukhārī 4497, above). It makes no difference whether the one called upon is an idol, a prophet, or a righteous walī (وَلِي, from و-ل-ي, nearness: one close to Allah). A living person may be asked for what he is able to do; the dead, even if they heard, could not answer (Quran 35:14, above), and nothing gives them the power to grant it.")),
            .markdown("**Which tawassul is allowed and which is shirk?**"),
            .longOnly(.markdown("**Tawassul (تَوَسُّل)**, from و-س-ل, to seek a means of drawing near, is seeking a means to Allah. Allowed, as the Key Terms explain: by Allah’s names and attributes, by one’s own faith and righteous deeds, and by asking a living righteous person to make duʿāʾ (دُعَاء, from د-ع-و, to call upon) for you. Forbidden and shirk: calling on the dead or absent themselves, asking them for needs, or making them intermediaries who carry requests to Allah, for that is exactly what the pagans did. Between the two lies asking Allah “by the right” or “by the status” of the Prophet or a saint. The Companions did not do it after his death, the scholars differed over it, and Ibn Taymiyyah in Qāʿidah Jalīlah and al-Albānī in at-Tawassul held it to be an innovation rather than shirk in itself, while warning that it is the door through which shirk enters. Allah answered those who took the righteous as a means:")),
            .shortOnly(.markdown("**Tawassul (تَوَسُّل)**, from و-س-ل, to seek a means of drawing near, is seeking a means to Allah. Allowed: by Allah’s names and attributes, by one’s own faith and righteous deeds, and by asking a living righteous person to make duʿāʾ (دُعَاء, from د-ع-و, to call upon) for you. Forbidden and shirk: calling on the dead or absent themselves, asking them for needs, or making them intermediaries who carry requests to Allah, for that is exactly what the pagans did. Between the two lies asking Allah “by the right” or “by the status” of the Prophet or a saint. The Companions did not do it after his death, the scholars differed over it, and Ibn Taymiyyah in Qāʿidah Jalīlah and al-Albānī in at-Tawassul held it to be an innovation rather than shirk in itself, while warning that it is the door through which shirk enters. Allah answered those who took the righteous as a means:")),
            .ayah("17:56-57"),
            .longOnly(.markdown("**Are amulets shirk?**")),
            .longOnly(.text("Yes. The Prophet (peace be upon him) said, as quoted in the Key Terms below, that whoever hangs an amulet has committed shirk (Musnad Aḥmad 17422; graded Ṣaḥīḥ by al-Albānī), and the Key Terms explain when that is major shirk and when it is minor. Amulets made from the Quran are not excepted: the companions of Ibn Masʿūd disliked them all (reported by Ibn Abī Shaybah in al-Muṣannaf 25011), and this is the view chosen by Ibn Bāz and Ibn al-ʿUthaymīn (may Allah have mercy on them), because it closes the door to the rest and because the Quran was revealed to be recited, not hung. Protection is sought through the ruqyah the Sunnah taught, the morning and evening remembrances, and reliance on Allah:")),
            .longOnly(.ayah("39:38", words: 8...35)),
            .markdown("**Is visiting graves shirk?**"),
            .text("No. Visiting graves to remember death and to make duʿāʾ for the dead is Sunnah. The Prophet (peace be upon him) said:"),
            .hadith("muslim:977a", cite: "Ṣaḥīḥ Muslim 977", arabic: 55...59, english: [0...11]),
            .longOnly(.hadith("muslim:976b", cite: "Ṣaḥīḥ Muslim 976", arabic: 56...60, english: [55...65])),
            .longOnly(.text("He taught the visitor to say:")),
            .longOnly(.hadith("muslim:975", cite: "Ṣaḥīḥ Muslim 975", arabic: 59...75, english: [20...50])),
            .text("What is forbidden is what the earlier nations did with graves: building over them, plastering them, and turning them into places of worship:"),
            .hadith("muslim:970a", cite: "Ṣaḥīḥ Muslim 970", arabic: 19...34, english: [0...27]),
            .longOnly(.hadith("muslim:532", cite: "Ṣaḥīḥ Muslim 532", arabic: 91...110, english: [65...100])),
            .longOnly(.text("He said this five days before he died, and in his final illness he cursed the Jews and Christians for taking the graves of their prophets as places of worship, warning against what they did (Ṣaḥīḥ al-Bukhārī 435, Ṣaḥīḥ Muslim 531). ʿAlī (may Allah be pleased with him) was sent by the Prophet to leave no raised grave without levelling it (Ṣaḥīḥ Muslim 969). The scholars therefore distinguish three visits: the visit of the Sunnah, to greet the dead and pray for them; the visit of innovation, to pray or recite at the grave seeking its blessing; and the visit of shirk, to call on the dead, seek their help, or vow or sacrifice to them. The first is worship; the last is what took the nations before us out of tawḥīd.")),
            .longOnly(.hadith("bukhari:435", cite: "Ṣaḥīḥ al-Bukhārī 435, Ṣaḥīḥ Muslim 531", arabic: 23...60, english: [0...67])),
            .longOnly(.hadith("muslim:969a", cite: "Ṣaḥīḥ Muslim 969", arabic: 40...62, english: [0...29])),
            .shortOnly(.text("The scholars therefore distinguish three visits: the visit of the Sunnah, to greet the dead and pray for them; the visit of innovation, to pray or recite at the grave seeking its blessing; and the visit of shirk, to call on the dead, seek their help, or vow or sacrifice to them. The first is worship; the last is what took the nations before us out of tawḥīd.")),
            .longOnly(.markdown("**Is the Prophet alive, and can we ask him for our needs?**")),
            .longOnly(.text("The Prophet (peace be upon him) died, as Allah told him he would, and he is alive in his grave the life of the barzakh, which is not the life of this world and whose nature only Allah knows:")),
            .longOnly(.ayah("39:30")),
            .longOnly(.hadith("nasai:1282", cite: "Sunan an-Nasāʾī 1282; graded Ṣaḥīḥ by al-Albānī", arabic: 48...57, english: [6...22])),
            .longOnly(.hadith("abudawud:2041", cite: "Sunan Abī Dāwūd 2041; graded ḥasan by al-Albānī", arabic: 34...47, english: [4...22])),
            .longOnly(.text("So sending salām upon him reaches him. But asking him, at his grave or from afar, for provision, cure, children, or forgiveness is the shirk of duʿāʾ. Even in his lifetime he did not own that:")),
            .longOnly(.ayah("7:188", words: 0...10)),
            .longOnly(.ayah("72:21")),
            .longOnly(.text("The Companions knew him best and loved him most, and when drought came after his death ʿUmar did not go to his grave to ask him for rain; he asked al-ʿAbbās, a living man, to make duʿāʾ (Ṣaḥīḥ al-Bukhārī 1010, quoted in the Key Terms below). Had asking the Prophet after his death been lawful, they would have been the first to do it.")),
            .longOnly(.markdown("**Is it shirk to praise the Prophet?**")),
            .longOnly(.text("Loving the Prophet (peace be upon him) more than oneself, praising him with what Allah praised him, and sending Ṣalawāt upon him are worship of Allah and a sign of faith:")),
            .longOnly(.ayah("33:56")),
            .longOnly(.markdown("What is forbidden is exaggeration (**ghuluww**) that raises him above the station of servant and messenger: attributing to him knowledge of all the unseen, control over creation, or a share in what belongs to Allah. He himself forbade it:")),
            .longOnly(.hadith("bukhari:3445", cite: "Ṣaḥīḥ al-Bukhārī 3445", arabic: 36...49, english: [6...35])),
            .longOnly(.text("True love of him is following him:")),
            .longOnly(.ayah("3:31", words: 0...10)),
            .longOnly(.markdown("**Is swearing by other than Allah shirk?**")),
            .longOnly(.text("Yes, it is minor shirk, because an oath is a form of veneration that belongs to Allah alone. Ibn ʿUmar (may Allah be pleased with him) heard a man say “No, by the Kaʿbah,” and said: Nothing is sworn by other than Allah, for I heard the Messenger of Allah (peace be upon him) say:")),
            .longOnly(.hadith("tirmidhi:1535", cite: "Jāmiʿ at-Tirmidhī 1535; graded Ṣaḥīḥ by al-Albānī", arabic: 41...48, english: [31...42])),
            .longOnly(.hadith("bukhari:6108", cite: "Ṣaḥīḥ al-Bukhārī 6108, Ṣaḥīḥ Muslim 1646", arabic: 32...45, english: [25...49])),
            .longOnly(.text("At-Tirmidhī reported that some of the people of knowledge explained “disbelief or shirk” here as a severe wording rather than apostasy, and the scholars add that it becomes major shirk only when the one swearing venerates what he swears by as Allah is venerated. The remedy is to say lā ilāha illā llāh:")),
            .longOnly(.hadith("bukhari:4860", cite: "Ṣaḥīḥ al-Bukhārī 4860", arabic: 35...46, english: [4...26])),
            .longOnly(.markdown("**Are fortune-tellers, astrology, and magic shirk?**")),
            .longOnly(.markdown("Claiming to know the unseen is a claim to what belongs to Allah alone, and seeking it from a fortune-teller (**kāhin**), an astrologer, or a magician attaches the heart to other than Him. The Prophet (peace be upon him) said:")),
            .longOnly(.hadith("muslim:2230", cite: "Ṣaḥīḥ Muslim 2230", arabic: 36...47, english: [0...20])),
            .longOnly(.hadith("ibnmajah:639", cite: "Sunan Ibn Mājah 639; graded Ṣaḥīḥ by al-Albānī", arabic: 38...55, english: [5...39])),
            .longOnly(.hadith("abudawud:3905", cite: "Sunan Abī Dāwūd 3905; graded ḥasan by al-Albānī", arabic: 40...51, english: [4...29])),
            .longOnly(.text("Magic itself is counted with shirk among the seven destroyers:")),
            .longOnly(.hadith("bukhari:2766", cite: "Ṣaḥīḥ al-Bukhārī 2766", arabic: 35...68, english: [4...93])),
            .longOnly(.text("Even attributing rain to a star is a kind of kufr. After a night of rain at al-Ḥudaybiyah the Prophet (peace be upon him) said that Allah had said:")),
            .longOnly(.hadith("bukhari:846", cite: "Ṣaḥīḥ al-Bukhārī 846, Ṣaḥīḥ Muslim 71", arabic: 70...92, english: [64...109])),
            .longOnly(.text("Studying the positions of the stars for direction, the qiblah, and the seasons is permitted; claiming that they influence events or reveal the future is the astrology that is forbidden.")),
            .markdown("**Is shirk forgiven?**"),
            .text("If a person dies upon major shirk it is not forgiven, as 4:48 quoted above states, and Allah repeats the warning in 4:116."),
            .ayah("4:116", words: 0...12),
            .text("But before death, every sin including shirk is wiped out by repentance and entering Islam. After mentioning those who invoke another deity with Allah, Allah said:"),
            .ayah("25:70"),
            .ayah("39:53"),
            .text("When ʿAmr ibn al-ʿĀṣ (may Allah be pleased with him) came to give his pledge and held back his hand, wanting the condition that he be forgiven, the Prophet (peace be upon him) said:"),
            .hadith("muslim:121", cite: "Ṣaḥīḥ Muslim 121", arabic: 189...208, english: [244...276]),
            .text("So the door is open to whoever repents before death, whatever his shirk was; many of the Companions had worshipped idols before Islam."),
            .longOnly(.markdown("**Will shirk appear in this ummah?**")),
            .longOnly(.text("Yes. It is not enough to say “we are Muslims, so shirk does not concern us.” The Prophet (peace be upon him) foretold it plainly:")),
            .longOnly(.hadith("abudawud:4252", cite: "Sunan Abī Dāwūd 4252; graded Ṣaḥīḥ by al-Albānī", arabic: 141...155, english: [206...229])),
            .longOnly(.hadith("bukhari:7116", cite: "Ṣaḥīḥ al-Bukhārī 7116", arabic: 30...40, english: [4...25])),
            .longOnly(.text("Dhul-Khalaṣah was the idol of Daws in the jāhiliyyah (جَاهِلِيَّة, from ج-ه-ل, ignorance: the age before Islam), and Daws had become Muslim. He also said:")),
            .longOnly(.hadith("muslim:2907a", cite: "Ṣaḥīḥ Muslim 2907", arabic: 44...51, english: [7...27])),
            .longOnly(.hadith("bukhari:3456", cite: "Ṣaḥīḥ al-Bukhārī 3456", arabic: 33...56, english: [4...50])),
            .longOnly(.text("The Jews and Christians fell into shirk through exaggeration about their prophets and righteous men and through their graves (Ṣaḥīḥ Muslim 532, above). That is why the Salaf treated shirk as a live danger to be learned and guarded against, not a closed chapter of history.")),
            .longOnly(.markdown("**Is fearing or hoping in other than Allah shirk?**")),
            .longOnly(.text("Fear and hope are worship of the heart, so each has a lawful and an unlawful form. Natural fear, such as fear of an enemy, a beast, or drowning, is not shirk; Mūsā (peace be upon him) left Egypt in fear (28:21).")),
            .longOnly(.ayah("28:21", words: 0...3)),
            .longOnly(.text("Fear that stops a person from an obligation or leads him into sin is forbidden. But the fear of worship, fearing that the dead, the jinn, or a saint can harm by their own hidden power so that one dares not displease them, is major shirk, and Allah commanded that this fear be for Him alone:")),
            .longOnly(.ayah("3:175")),
            .longOnly(.ayah("5:44", words: 23...26)),
            .longOnly(.ayah("33:39")),
            .longOnly(.text("Hope is the same: hoping in a person for what he can do is natural, and hoping in other than Allah for what only He gives, such as Paradise, forgiveness, or provision from the unseen, is shirk:")),
            .longOnly(.ayah("18:110", words: 11...23)),
            .longOnly(.markdown("**Is a Muslim who falls into shirk out of ignorance excused?**")),
            .longOnly(.text("Two things must be kept apart. The act itself is shirk whoever does it, and it is called shirk, warned against, and refuted. The person who does it is judged a mushrik who has left Islam only after the proof of the revelation has reached him in a way he can understand and he persists. Allah does not punish before sending the message:")),
            .longOnly(.ayah("17:15", words: 15...20)),
            .longOnly(.ayah("9:6", words: 0...9)),
            .longOnly(.text("The āyah goes on: then deliver him to his place of safety, “That is because they are a people who do not know.” Ibn Taymiyyah (may Allah have mercy on him) wrote:")),
            .longOnly(.quote(text: "“I am among the people most forbidding of attributing disbelief, sin, or disobedience to a specific person, unless it is known that the proof of the message has been established against him” (Ibn Taymiyyah, Majmūʿ al-Fatāwā 3/229).", arabic: "أَنَا مِن أَعظَمِ النَّاسِ نَهيًا عَن أَن يُنسَبَ مُعَيَّنٌ إِلَى تَكفِيرٍ وَتَفسِيقٍ وَمَعصِيَةٍ، إِلَّا إِذَا عُلِمَ أَنَّهُ قَد قَامَت عَلَيهِ الحُجَّةُ الرِّسَالِيَّةُ", dimmed: true)),
            .longOnly(.text("The scholars differ over the details: who counts as having received the proof, and whether a Muslim living among the Muslims, with the Quran in his hands, can claim ignorance of the tawḥīd that is its first message. Ibn Bāz (may Allah have mercy on him) held that one who lives among the Muslims, with the Quran and the Sunnah within his reach, is not excused by ignorance in calling on the dead and the like, because he neglected to ask and learn. Ibn al-ʿUthaymīn and al-Albānī (may Allah have mercy on them) gave more weight to the impediments (ignorance, mistake, coercion, misinterpretation) in judging a specific person. All three held that this judgement belongs to the people of knowledge. The duty of the ordinary Muslim is to hate the act, teach the truth gently, and leave the ruling on individuals to those qualified.")),
            .figure("graveVisits"),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("Shirk is the one sin that is not forgiven if a person dies upon it, and it is not only bowing to idols: it is every invocation, sacrifice, vow, and hope directed to other than Allah. Tawḥīd is its cure and the first message of every prophet."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .markdown("**Shirk (شِرك)**: from the root ش-ر-ك, sharīka, “to share, to be a partner.” The one who does it is a **mushrik (مُشرِك)**, and what he sets up beside Allah is a **sharīk (شَرِيك)**, a partner, or a **nidd (نِدّ)**, a rival. Allah forbade it immediately after the first command in the Quran, to worship Him alone (2:21):"),
            .ayah("2:21", words: 0...5),
            .ayah("2:22", words: 17...22),
            .markdown("**Tawḥīd (تَوحِيد)**: the verbal noun of waḥḥada, “to make one, to single out.” It was the message of every messenger before any other matter:"),
            .ayah("21:25"),
            .markdown("**Ilāh (إِلَٰه)**: “the one worshipped,” from aliha, “to turn to in devotion, love, and need.” An ilāh is whatever hearts take as an object of worship, rightly or wrongly. So the testimony **lā ilāha illā llāh** does not mean only “there is no creator but Allah” (the pagans admitted that) but “there is nothing rightly worshipped except Allah”:"),
            .ayah("2:163"),
            .markdown("**ʿIbādah (عِبَادَة)**: worship, from the root ع-ب-د, which carries the meanings of lowliness and submission; an **ʿabd** is a slave. In the religion it is submission to Allah with the utmost love and humility. Ibn Taymiyyah (may Allah have mercy on him) gave the definition the scholars have relied on since:"),
            .quote(text: "“Worship is a comprehensive term for everything Allah loves and is pleased with, of words and deeds, inward and outward” (Ibn Taymiyyah, al-ʿUbūdiyyah, p. 44).", arabic: "العِبَادَةُ هِيَ اسمٌ جَامِعٌ لِكُلِّ مَا يُحِبُّهُ اللَّهُ وَيَرضَاهُ مِنَ الأَقوَالِ وَالأَعمَالِ البَاطِنَةِ وَالظَّاهِرَةِ", dimmed: true),
            .text("So prayer, sacrifice, vows, supplication, fear, hope, reliance, love, and seeking help are all worship, and directing any of them to other than Allah is shirk."),
            .markdown("**Duʿāʾ (دُعَاء)**: “calling”: asking Allah for what one needs, and calling upon Him in praise. It is the heart of worship. An-Nuʿmān ibn Bashīr (may Allah be pleased with him) narrated that the Prophet (peace be upon him) said:"),
            .hadith("abudawud:1479", cite: "Sunan Abī Dāwūd 1479; graded Ṣaḥīḥ by al-Albānī", arabic: 25...33, english: [4...23]),
            .ayah("40:60"),
            .text("Because duʿāʾ is worship, calling upon other than Allah in what only He can do is the clearest form of shirk."),
            .markdown("**Tawassul (تَوَسُّل)**: from wasīlah, “a means of nearness.” Allah commanded it:"),
            .ayah("5:35"),
            .text("The Salaf understood the means to be faith and righteous deeds. The Sunnah shows three permitted kinds. First, by Allah’s names and attributes:"),
            .ayah("7:180", words: 0...9),
            .text("Second, by one’s own righteous deeds, as the three men trapped in the cave did. They said to one another:"),
            .hadith("bukhari:2272", cite: "Ṣaḥīḥ al-Bukhārī 2272", arabic: 52...63, english: [42...72]),
            .text("Third, by the duʿāʾ of a living righteous person. When drought struck, ʿUmar (may Allah be pleased with him) did not go to the Prophet’s grave but asked his uncle al-ʿAbbās to pray:"),
            .hadith("bukhari:1010", cite: "Ṣaḥīḥ al-Bukhārī 1010", arabic: 45...59, english: [23...64]),
            .text("Ibn Taymiyyah set out these kinds in Qāʿidah Jalīlah fī at-Tawassul wa-l-Wasīlah, and al-Albānī in at-Tawassul: Anwāʿuhu wa-Aḥkāmuhu. Tawassul by the person, status, or “right” of someone dead is not found in the practice of the Companions, and calling on the dead themselves is shirk."),
            .markdown("**Istighāthah (إِستِغَاثَة)**: seeking rescue (**ghawth**) from hardship. From Allah it is worship:"),
            .ayah("8:9", words: 0...4),
            .text("Asking a living, present person for help in what he is able to do is ordinary and permitted, as the man of Mūsā’s people called to him for help (Quran 28:15)."),
            .ayah("28:15", words: 17...24),
            .text("But seeking rescue from the dead or the absent, in what only Allah has power over, is major shirk:"),
            .ayah("10:106"),
            .markdown("**Shafāʿah (شَفَاعَة)**: intercession, from shafʿ, “a pair”: joining one’s request to another’s. It belongs to Allah alone, and no one intercedes except by His permission and for whom He is pleased with:"),
            .ayah("39:44"),
            .ayah("2:255", words: 19...25),
            .text("The Prophet (peace be upon him) will intercede on the Day of Resurrection, and the way to his intercession is tawḥīd:"),
            .hadith("bukhari:99", cite: "Ṣaḥīḥ al-Bukhārī 99", arabic: 64...79, english: [51...85]),
            .text("So intercession is asked from Allah (“O Allah, grant me the intercession of Your Prophet”), not from the dead. The pagans of Makkah were condemned precisely for taking their idols as intercessors (Quran 10:18, 39:3)."),
            .ayah("10:18", words: 9...13),
            .markdown("**Tabarruk (تَبَرُّك)**: seeking blessing (**barakah**) from something. The Companions sought blessing from the Prophet’s body and its traces in his lifetime: his hair, his sweat, and the water left from his wuḍūʾ (Ṣaḥīḥ al-Bukhārī 187, Ṣaḥīḥ Muslim 2331):"),
            .hadith("bukhari:171", cite: "Ṣaḥīḥ al-Bukhārī 171", arabic: 21...38, english: [0...18]),
            .hadith("bukhari:187", cite: "Ṣaḥīḥ al-Bukhārī 187", arabic: 22...32, english: [0...40]),
            .hadith("muslim:2331b", cite: "Ṣaḥīḥ Muslim 2331", arabic: 71...114, english: [16...81]),
            .text("This was specific to him (peace be upon him): the Companions did not do it with Abū Bakr, ʿUmar, or any of the best of the ummah after him, as ash-Shāṭibī pointed out in al-Iʿtiṣām. Blessing is also sought from what the texts made blessed, such as the Quran, Zamzam water, and the places and times Allah honoured, in the way the Sunnah shows. Seeking blessing from graves, stones, trees, or the persons of shaykhs has no basis and is the road to shirk."),
            .markdown("**Tamīmah (تَمِيمَة)**: an amulet, from tamma, “to complete,” because the people of jāhiliyyah believed it completed their protection. Hanging it in the belief that it repels harm by itself is major shirk; hanging it as a supposed means is minor shirk. ʿUqbah ibn ʿĀmir (may Allah be pleased with him) narrated that the Prophet (peace be upon him) said:"),
            .quote(text: "“Whoever hangs an amulet has committed shirk” (Musnad Aḥmad 17422; graded Ṣaḥīḥ by al-Albānī, as-Silsilah aṣ-Ṣaḥīḥah 492).", arabic: "مَن تَعَلَّقَ تَمِيمَةً فَقَد أَشرَكَ", dimmed: true),
            .markdown("**Ruqyah (رُقيَة)**: an incantation recited over the sick. It is permitted, and Sunnah, when it is with the Quran, the names of Allah, and the duʿāʾs of the Prophet, and contains no shirk. ʿAwf ibn Mālik (may Allah be pleased with him) said: We used to practise ruqyah in jāhiliyyah, so we asked the Messenger of Allah about it. He said:"),
            .hadith("muslim:2200", cite: "Ṣaḥīḥ Muslim 2200", arabic: 38...48, english: [10...32]),
            .markdown("**Ṭāghūt (طَاغُوت)**: from Ṭaghā, “to exceed the bounds.” Rejecting it is the negation in the shahādah, lā ilāha, and belief in Allah is its affirmation, illā llāh:"),
            .ayah("2:256", words: 9...20),
            .text("Ibn al-Qayyim (may Allah have mercy on him) defined it in Iʿlām al-Muwaqqiʿīn:"),
            .quote(text: "“The Ṭāghūt is everything by which the servant exceeds his limit, whether something worshipped, followed, or obeyed” (Ibn al-Qayyim, Iʿlām al-Muwaqqiʿīn 1/50).", arabic: "الطَّاغُوتُ كُلُّ مَا تَجَاوَزَ بِهِ العَبدُ حَدَّهُ مِن مَعبُودٍ أَو مَتبُوعٍ أَو مُطَاعٍ", dimmed: true),
            .text("He went on to say that the Ṭāghūt of any people is whoever they take their disputes to instead of Allah and His Messenger, worship instead of Allah, follow without insight from Allah, or obey in what they do not know to be obedience to Allah. Muḥammad ibn ʿAbd al-Wahhāb (may Allah have mercy on him) summarised its heads as five at the end of al-Uṣūl ath-Thalāthah: Iblīs; whoever is worshipped and is pleased with it; whoever calls people to worship him; whoever claims any knowledge of the unseen; and whoever judges by other than what Allah revealed."),
            .text("On the last of these the scholars draw a distinction that must be kept. Ibn ʿAbbās (may Allah be pleased with them) explained the disbelief mentioned in 5:44 as “disbelief less than disbelief” (reported by al-Ḥākim in al-Mustadrak 3219): it is major kufr when a person holds his own judgement to be lawful in place of Allah’s or better than it, and a lesser kufr when he judges by desire while acknowledging that Allah’s ruling is the truth. Ibn Bāz and Ibn al-ʿUthaymīn (may Allah have mercy on them) explained it in this way, and the ruling on any particular person belongs to the people of knowledge, not to individuals."),
            .markdown("**Nadhr (نَذر)** is a vow, and **dhabḥ (ذَبح)** is slaughter. Both are worship, so both are for Allah alone:"),
            .hadith("bukhari:6696", cite: "Ṣaḥīḥ al-Bukhārī 6696", arabic: 28...39, english: [4...31]),
            .hadith("muslim:1978b", cite: "Ṣaḥīḥ Muslim 1978", arabic: 48...53, english: [38...46]),
            .text("When a man vowed to slaughter camels at a place called Buwānah, the Prophet (peace be upon him) first asked:"),
            .hadith("abudawud:3313", cite: "Sunan Abī Dāwūd 3313; graded Ṣaḥīḥ by al-Albānī", arabic: 63...115, english: [42...102]),
            .text("Vowing or slaughtering for a saint, a grave, or a jinn is major shirk, even if the name of Allah is pronounced over the animal."),
            .markdown("**Riyāʾ (رِيَاء)**: from ruʾyah, “seeing”: doing an act of worship so that people see it. It is minor shirk that nullifies the deed it enters. In a hadith qudsī Allah says:"),
            .hadith("muslim:2985", cite: "Ṣaḥīḥ Muslim 2985", arabic: 38...51, english: [0...36]),
            .hadith("ibnmajah:4204", cite: "Sunan Ibn Mājah 4204; graded ḥasan by al-Albānī", arabic: 44...74, english: [18...58]),
            .markdown("**Jāhiliyyah (جَاهِلِيَّة)**: “the state of ignorance”: the condition of the Arabs before the Prophet (peace be upon him), and every state that resembles it in creed, judgement, or conduct. The Quran uses the word four times: the thought of jāhiliyyah (3:154), the judgement of jāhiliyyah (5:50), the display of jāhiliyyah (33:33), and the zealotry of jāhiliyyah (48:26):"),
            .ayah("3:154", words: 15...20),
            .ayah("5:50"),
            .ayah("33:33", words: 3...7),
            .ayah("48:26", words: 6...8),
            .markdown("**Wathan (وَثَن)** and **Ṣanam (صَنَم)**: idols. A Ṣanam is an image carved in a form; a wathan is anything set up to be worshipped, whether an image, a stone, or a grave. Ibrāhīm (peace be upon him) feared idolatry for himself and his sons:"),
            .ayah("14:35"),
            .ayah("22:30", words: 17...23),
            .markdown("**Walī (وَلِيّ)**, plural **awliyāʾ (أَولِيَاء)**: from walāʾ, closeness and support. The awliyāʾ of Allah are not a class of miracle-workers; Allah defined them Himself:"),
            .ayah("10:62-63"),
            .hadith("bukhari:6502", cite: "Ṣaḥīḥ al-Bukhārī 6502", arabic: 35...44, english: [4...20]),
            .text("So every pious believer is a walī of Allah, in proportion to his faith and piety, as Ibn Taymiyyah explained in al-Furqān bayna Awliyāʾ ar-Raḥmān wa-Awliyāʾ ash-Shayṭān. Loving them is faith; worshipping them, calling on them, or believing they control the universe is shirk, and they are the first to disown it (Quran 46:6)."),
            .markdown("**Shirk akbar (الشِّرك الأَكبَر)**, major shirk, takes a person out of Islam and is not forgiven if he dies upon it. **Shirk aṣghar (الشِّرك الأَصغَر)**, minor shirk, does not take one out of Islam, yet it is graver than the major sins. **Shirk khafī (الشِّرك الخَفِيّ)**, hidden shirk, is the name the Prophet (peace be upon him) gave to riyāʾ because it creeps into the heart unnoticed. The forms of each are set out below."),
        ]),
    ]
}

struct KufrView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: kufr is disbelief, the rejection or denial of what Allah revealed. Some actions and beliefs take a person out of Islam; knowing them is a protection, and judging a specific person by them is the work of the scholars, not of individuals.")
                    ArticleRootCard("kufr")
                }

                Section(header: ArticleHeader("WHAT IS KUFR?")) {
                    ArticleParagraph(articleMarkdown: "**Kufr (كُفر)** means “to cover”: the farmer who covers the seed is called a **kāfir** in the Arabic language. In the religion it is covering the truth: rejecting, denying, doubting, or turning away from what the Messenger (peace be upon him) brought. Its opposite is **īmān (إِيمَان)**, faith.")

                    ScriptureQuote(quran: "4:136")

                    ScriptureQuote(quran: "3:85")
                }

                Section(header: ArticleHeader("MAJOR AND MINOR KUFR")) {
                    ArticleParagraph(articleMarkdown: "**Major kufr (الكُفر الأَكبَر)** takes a person out of Islam. **Minor kufr (الكُفر الأَصغَر)** is a grave sin the texts called “kufr” without meaning apostasy, such as ingratitude to a husband or fighting a fellow Muslim. Ahl as-Sunnah keep the two apart, unlike the Khawārij, who made every major sin major kufr, and unlike the extreme Murjiʾah, who said no sin harms one who believes.")
                    ArticleTreeCard("Kufr", arabic: "كُفر", branches: [
                        ArticleBranch("Major kufr", arabic: "الكُفر الأَكبَر", "Takes a person **out of Islam**."),
                        ArticleBranch("Minor kufr", arabic: "الكُفر الأَصغَر", "A **grave sin** the texts called “kufr” without meaning apostasy."),
                    ])
                    ArticleTableCard("Sin and kufr: three positions", columns: ["Group", "Its position"], rows: [
                        ["The Khawārij", "Made every major sin major kufr"],
                        ["The extreme Murjiʾah", "Said no sin harms one who believes"],
                        ["Ahl as-Sunnah", "Keep major and minor kufr apart"],
                    ])
                    #if os(iOS)
                    ArticleFigureCard("kufrRuling")
                    #endif
                }

                Section(header: ArticleHeader("WHAT BREAKS ISLAM")) {
                    ArticleParagraph(articleMarkdown: "The scholars gathered from the Quran and Sunnah the **nawāqiḍ al-Islam (نَوَاقِض الإِسلَام)**, the nullifiers of Islam. Among the most important:")

                    ArticleParagraph(articleMarkdown: "**1. Shirk in worship**: calling upon, sacrificing to, or prostrating to other than Allah.")
                    ScriptureQuote(quran: "4:116")

                    ArticleParagraph(articleMarkdown: "**2. Taking intermediaries** between oneself and Allah, calling on them and relying on them, as the pagans did (Quran 39:3, 10:18).")
                    ScriptureQuote(quran: "39:3", words: 4...15)
                    ScriptureQuote(quran: "10:18", words: 0...13)

                    ArticleParagraph(articleMarkdown: "**3. Denying the disbelief of the disbelievers**, or believing that a religion other than Islam is acceptable to Allah (Quran 3:85).")

                    ArticleParagraph(articleMarkdown: "**4. Believing that a guidance other than the Prophet’s is better**, or that the judgement of other than Allah is better than His.")
                    ScriptureQuote(quran: "12:40", words: 15...31)

                    ArticleParagraph(articleMarkdown: "**5. Hating any part of what the Messenger brought**, even while acting on it.")

                    ArticleParagraph(articleMarkdown: "**6. Mocking** any part of the religion, its reward, or its punishment.")
                    ScriptureQuote(quran: "9:65-66", words: 7...18)

                    ArticleParagraph(articleMarkdown: "**7. Magic** (siḥr), practising it or being pleased with it.")

                    ArticleParagraph(articleMarkdown: "**8. Supporting the disbelievers against the Muslims** out of loyalty to their religion.")

                    ArticleParagraph(articleMarkdown: "**9. Believing that anyone may leave the Sharīʿah of Muḥammad** (peace be upon him), as some Ṣūfīs claimed of their “saints.”")

                    ArticleParagraph(articleMarkdown: "**10. Turning away from the religion entirely**, neither learning it nor acting on it.")
                    ArticleChecklist([
                        "**1. Shirk in worship**: calling upon, sacrificing to, or prostrating to other than Allah.",
                        "**2. Taking intermediaries** between oneself and Allah, calling on them and relying on them.",
                        "**3. Denying the disbelief of the disbelievers**, or believing that a religion other than Islam is acceptable to Allah.",
                        "**4. Believing that a guidance other than the Prophet’s is better**, or that the judgement of other than Allah is better than His.",
                        "**5. Hating any part of what the Messenger brought**, even while acting on it.",
                    ], title: "The nullifiers of Islam: 1 to 5", systemImage: "xmark.circle.fill")
                    ArticleChecklist([
                        "**6. Mocking** any part of the religion, its reward, or its punishment.",
                        "**7. Magic** (siḥr), practising it or being pleased with it.",
                        "**8. Supporting the disbelievers against the Muslims** out of loyalty to their religion.",
                        "**9. Believing that anyone may leave the Sharīʿah of Muḥammad** ﷺ.",
                        "**10. Turning away from the religion entirely**, neither learning it nor acting on it.",
                    ], title: "The nullifiers of Islam: 6 to 10", systemImage: "xmark.circle.fill")

                    ArticleParagraph(verbatim: "Beside these stands abandoning the prayer, which the Companions counted as disbelief. The Prophet (peace be upon him) said:")
                    ScriptureQuote(hadith: "muslim:82a", cite: "Ṣaḥīḥ Muslim 82a", arabic: 34...41, english: 21...33)
                    ScriptureQuote(hadith: "tirmidhi:2621", cite: "Jāmiʿ at-Tirmidhī 2621; graded Ṣaḥīḥ by al-Albānī", arabic: 77...85, english: 7...23)

                    ArticleParagraph(verbatim: "ʿAbdullāh ibn Shaqīq, a Successor, said: “The Companions of Muḥammad did not consider the abandonment of any action to be disbelief except the prayer” (Jāmiʿ at-Tirmidhī 2622). The strongest position, that of Imām Aḥmad, is that leaving it entirely is major kufr.")
                    ScriptureQuote(hadith: "tirmidhi:2622", cite: "Jāmiʿ at-Tirmidhī 2622; graded Ṣaḥīḥ by al-Albānī", arabic: 15...30, english: 0...15)
                    #if os(iOS)
                    ArticleFigureCard("prayerKufr")
                    #endif
                }

                Section(header: ArticleHeader("THE RULES OF TAKFĪR")) {
                    ArticleParagraph(articleMarkdown: "Knowing what breaks Islam is one thing; declaring a specific person a disbeliever (**takfīr**, تَكفِير, from ك-ف-ر: to pronounce someone a kāfir) is another. The Salaf were the most careful of people in this. A ruling of kufr applies to a person only when the **conditions** are met and the **impediments** are absent: he must know the ruling, intend the act, and be free of coercion, mistake, or a legitimate misunderstanding.")

                    ScriptureQuote(quran: "16:106")

                    ScriptureQuote(quran: "4:94", words: 9...16)

                    ArticleParagraph(verbatim: "The Prophet (peace be upon him) warned:")
                    ScriptureQuote(hadith: "bukhari:6103", cite: "Ṣaḥīḥ al-Bukhārī 6103, Ṣaḥīḥ Muslim 60a", arabic: 40...49, english: 4...23)

                    ArticleParagraph(verbatim: "So a Muslim who commits a major sin is a sinful believer, not a disbeliever, unless he declares the sin lawful. And judging that a particular person has left Islam belongs to qualified scholars and the Muslim judge, never to individuals or groups on their own. This is the line between Ahl as-Sunnah and the Khawārij.")
                    ArticleChainDiagram([
                        ArticleChainLink("An act that breaks Islam", "Knowing what breaks Islam is one thing; declaring a specific person a disbeliever is another"),
                        ArticleChainLink("The conditions are met", "He knows the ruling and intends the act"),
                        ArticleChainLink("The impediments are absent", "No coercion, mistake, or legitimate misunderstanding"),
                        ArticleChainLink("Qualified scholars and the Muslim judge decide", "Never individuals or groups on their own"),
                    ], caption: "Before a ruling of kufr applies to a specific person")
                    #if os(iOS)
                    ArticleFigureCard("takfirAsk")
                    #endif
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Do we call a specific Muslim a kāfir?**")
                        ArticleParagraph(verbatim: "Not on our own. There is a difference between saying “whoever does such-and-such has disbelieved,” which states a ruling of the Sharīʿah, and saying “this person is a kāfir,” which is a judgement on an individual. The second requires that the conditions be present, knowledge, intent, and free choice, and that the impediments be absent: ignorance, mistake, coercion, and a misinterpretation the person believes to be the truth. That is why Allah excused the one who is forced while his heart is secure in faith (16:106, quoted above), forbade saying “you are not a believer” to one who offers the greeting of peace (4:94, above), and why the Prophet (peace be upon him) warned that the word “kāfir” returns upon the one who says it wrongly (Ṣaḥīḥ al-Bukhārī 6103, above). He also told of a man who doubted Allah’s power over him and was still forgiven:")
                        ScriptureQuote(hadith: "bukhari:3481", cite: "Ṣaḥīḥ al-Bukhārī 3481, Ṣaḥīḥ Muslim 2756", arabic: 32...90, english: 4...115)
                        ArticleParagraph(verbatim: "Ibn Taymiyyah (may Allah have mercy on him) wrote:")
                        ScriptureQuote(text: "“No one has the right to declare any of the Muslims a disbeliever, even if he has erred and been mistaken, until the proof has been established against him and the matter made clear to him” (Ibn Taymiyyah, Majmūʿ al-Fatāwā 12/466).", arabic: "لَيسَ لِأَحَدٍ أَن يُكَفِّرَ أَحَدًا مِنَ المُسلِمِينَ وَإِن أَخطَأَ وَغَلِطَ حَتَّى تُقَامَ عَلَيهِ الحُجَّةُ وَتُبَيَّنَ لَهُ المَحَجَّةُ", dimmed: true)
                        ArticleParagraph(verbatim: "So the ordinary Muslim hates the act of kufr, warns against it, and leaves the ruling on the person to the qualified scholars and the judge, who examine him, establish the proof, and call him to repent. Whoever makes takfīr of Muslims his habit has taken the road of the Khawārij, whatever he calls himself; and whoever goes to the other extreme, treating the nullifiers as though no belief or deed could ever be kufr, has taken the road of the Murjiʾah. The truth is between the two: the nullifiers are real, and the ruling on a named person is not the layman’s to give.")

                        ArticleParagraph(articleMarkdown: "**Is abandoning the prayer kufr?**")
                        ArticleParagraph(verbatim: "The texts quoted above are severe: the Prophet (peace be upon him) placed the abandonment of the prayer between a man and shirk and kufr (Ṣaḥīḥ Muslim 82), called the prayer the covenant whose abandoner has disbelieved (Jāmiʿ at-Tirmidhī 2621), and his Companions saw no deed whose abandonment is disbelief except the prayer, as ʿAbdullāh ibn Shaqīq reported (Jāmiʿ at-Tirmidhī 2622). ʿUmar (may Allah be pleased with him) said as he lay wounded: “There is no share in Islam for one who leaves the prayer” (Muwaṭṭaʾ Mālik 83). On this basis Imām Aḥmad held that whoever abandons the prayer entirely, even while admitting it is obligatory, commits major kufr, and Ibn Bāz and Ibn al-ʿUthaymīn (may Allah have mercy on them) held the same. Abū Ḥanīfah, Mālik, and ash-Shāfiʿī held that he is a grave sinner who has not left Islam unless he denies that it is obligatory, understanding the kufr in these texts as minor kufr, and al-Albānī (may Allah have mercy on him) chose this view. Among their proofs is the hadith of ʿUbādah ibn aṣ-Ṣāmit:")
                        ScriptureQuote(hadith: "abudawud:1420", cite: "Sunan Abī Dāwūd 1420; graded Ṣaḥīḥ by al-Albānī", arabic: 58...96, english: 52...111)
                        ArticleParagraph(verbatim: "Ibn al-Qayyim set out both sides fairly in Kitāb aṣ-Ṣalāh. All agree that whoever denies the obligation of the five prayers is a disbeliever, that abandoning them is among the gravest of all sins, and that the one who leaves them stands in real danger of dying outside Islam; the difference concerns the one who never denies the obligation yet never prays. Whoever fears for his religion does not gamble it on the milder opinion. And even on the stronger view no one applies that ruling to a particular man he knows: that belongs to the scholars and the judge, as above. What is asked of a Muslim whose brother has left the prayer is that he call him back to it, gently and again.")

                        ArticleParagraph(articleMarkdown: "**Is ruling by other than what Allah revealed kufr?**")
                        ArticleParagraph(verbatim: "Allah said of those who do not judge by what He revealed, in three consecutive āyāt:")
                        ScriptureQuote(quran: "5:44", words: 32...40)
                        ScriptureQuote(quran: "5:45", words: 22...30)
                        ScriptureQuote(quran: "5:47", words: 7...15)
                        ArticleParagraph(verbatim: "Ibn ʿAbbās (may Allah be pleased with him), the interpreter of the Quran, said of the first āyah:")
                        ScriptureQuote(text: "“It is a kufr less than kufr” (Ibn ʿAbbās on 5:44, reported by al-Ḥākim in al-Mustadrak 3219, who graded it Ṣaḥīḥ, with adh-Dhahabī agreeing, and al-Albānī).", arabic: "كُفرٌ دُونَ كُفرٍ", dimmed: true)
                        ArticleParagraph(verbatim: "And the Successor ʿAṭāʾ ibn Abī Rabāḥ said: a kufr less than kufr, a wrongdoing less than wrongdoing, and a disobedience less than disobedience (reported by Ibn Jarīr aṭ-Ṭabarī in his Tafsīr 10/355, no. 12047). So the scholars distinguish. Whoever rules by other than what Allah revealed believing that it is permissible, or that another law is equal or superior to the law of Allah, or rejecting Allah’s ruling, commits major kufr, for legislation belongs to Allah alone (12:40, quoted above). Whoever rules by other than it in some matter out of desire, bribery, fear, or favouritism, while believing that Allah’s law is the truth and that he is sinning, commits minor kufr and a grave sin. This is the detail given by Ibn Bāz, al-Albānī, and Ibn al-ʿUthaymīn (may Allah have mercy on them), following Ibn ʿAbbās, and it keeps the balance between the Khawārij, who make every sin major kufr, and the Murjiʾah, who empty the texts of their weight. Which of the two a particular case falls under is not settled from a page: it needs knowledge of the ruling given, of the man who gave it, and of what he believed when he gave it, and it belongs to the scholars. What is asked of the ordinary Muslim here is that he hold Allah’s law to be the truth and judge his own dealings by it.")

                        ArticleParagraph(articleMarkdown: "**Does ignorance excuse?**")
                        ArticleParagraph(verbatim: "Allah does not punish anyone before the message reaches him (17:15), and He sent the messengers so that no one would have an argument against Him:")
                        ScriptureQuote(quran: "17:15", words: 15...20)
                        ScriptureQuote(quran: "4:165", words: 0...10)
                        ArticleParagraph(verbatim: "The man who ordered his body burned (Ṣaḥīḥ al-Bukhārī 3481, quoted above) is the clearest example. Ibn Taymiyyah wrote of him:")
                        ScriptureQuote(text: "“This man doubted the power of Allah and His restoring him once he had been scattered; indeed he believed he would not be restored. That is kufr by the agreement of the Muslims, but he was ignorant and did not know it, and he was a believer who feared that Allah would punish him, so he was forgiven for that” (Ibn Taymiyyah, Majmūʿ al-Fatāwā 3/231).", arabic: "فَهَذَا رَجُلٌ شَكَّ فِي قُدرَةِ اللَّهِ وَفِي إِعَادَتِهِ إِذَا ذُرِّيَ، بَلِ اعتَقَدَ أَنَّهُ لَا يُعَادُ، وَهَذَا كُفرٌ بِاتِّفَاقِ المُسلِمِينَ، لَكِن كَانَ جَاهِلًا لَا يَعلَمُ ذَلِكَ، وَكَانَ مُؤمِنًا يَخَافُ اللَّهَ أَن يُعَاقِبَهُ فَغُفِرَ لَهُ بِذَلِكَ", dimmed: true)
                        ArticleParagraph(verbatim: "So ignorance is an impediment to takfīr of a specific person. But it has limits: the one who is able to learn and turns away is not excused, for turning away is itself a kind of kufr; and what is excused in a new Muslim or one raised far from knowledge is not the same in one who grew up among the Muslims with the Quran in his hands. Weighing where a particular person stands is the work of the scholars, who look at what reached him and how.")

                        ArticleParagraph(articleMarkdown: "**Are the Jews and Christians disbelievers?**")
                        ArticleParagraph(verbatim: "Yes, in the ruling of Allah, because they did not believe in the Messenger He sent to all mankind, and because of what they said about Him:")
                        ScriptureQuote(quran: "5:73", words: 0...13)
                        ScriptureQuote(quran: "98:6", words: 0...11)
                        ScriptureQuote(hadith: "muslim:153", cite: "Ṣaḥīḥ Muslim 153", arabic: 29...54, english: 0...52)
                        ArticleParagraph(verbatim: "The scholars count denying the disbelief of those who rejected the Messenger among the nullifiers of Islam, the third listed above, because it is a denial of the message itself. That is a ruling on the belief; as always, whether a particular person falls under it is weighed by the scholars, after the matter has been made clear to him. As for 2:62, Ibn Kathīr explains that it concerns those of each community who followed the messenger of their own time before the next was sent; after Muḥammad (peace be upon him) no religion is accepted but his (3:85, above).")
                        ScriptureQuote(quran: "2:62")
                        ArticleParagraph(verbatim: "Their disbelief does not make them all alike in conduct, for the Quran says they are not all the same (3:113) and praises those among them who believed (3:199); nor does it cancel their rights:")
                        ScriptureQuote(quran: "3:113", words: 1...14)
                        ScriptureQuote(quran: "3:199", words: 0...14)
                        ScriptureQuote(quran: "3:75", words: 1...17)
                        ScriptureQuote(quran: "60:8")
                        ScriptureQuote(quran: "5:5", words: 4...22)
                        ArticleParagraph(verbatim: "So a Muslim judges their religion by the Quran while treating their persons with justice and kindness, keeps his word to them, may eat their slaughtered meat and marry their chaste women, and hopes for their guidance, as scholars among them found it, such as ʿAbdullāh ibn Salām (may Allah be pleased with him).")

                        ArticleParagraph(articleMarkdown: "**Is one who mocks the religion a kāfir?**")
                        ArticleParagraph(verbatim: "Mocking Allah, His verses, or His Messenger is major kufr even when it is said in jest, because it is the opposite of the veneration that faith requires. The āyah quoted above (9:65-66) came down, as Ibn Kathīr records in his Tafsīr, about a man on the expedition of Tabūk who mocked the reciters among the Companions; when he protested that he was only joking, Allah answered that they had disbelieved after their belief. Allah also forbade sitting with those who ridicule His verses:")
                        ScriptureQuote(quran: "4:140", words: 6...24)
                        ArticleParagraph(verbatim: "The scholars distinguish mocking the religion itself from mocking a religious person in some worldly matter, such as his manner or clothing, which is a sin of the tongue but not kufr. And as with every nullifier, applying the ruling to a specific person is left to those qualified to establish the proof.")

                        ArticleParagraph(articleMarkdown: "**Is a Muslim who commits kufr under compulsion a kāfir?**")
                        ArticleParagraph(verbatim: "No, if his heart is at rest with faith, as the āyah quoted above says (16:106). The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "ibnmajah:2045", cite: "Sunan Ibn Mājah 2045; graded Ṣaḥīḥ by al-Albānī", arabic: 27...36, english: 0...15)
                        ArticleParagraph(verbatim: "The mufassirūn report that the āyah came down concerning ʿAmmār ibn Yāsir (may Allah be pleased with him), whom the pagans of Makkah tortured until he said what they wanted of him. He came to the Prophet (peace be upon him) and told him; the Prophet asked him how he found his heart, he answered that it was at rest with faith, and he was told that if they returned to it he could do the same (Ibn Kathīr, Tafsīr, at Quran 16:106).")
                        ArticleParagraph(articleMarkdown: "Compulsion (**ikrāh**) is real when a person is threatened with death or grievous harm by someone able to carry it out and he has no way out. Ibn Kathīr notes that the scholars agreed that the one so compelled may utter the word of kufr to save his life while his heart holds to faith, and that refusing and bearing the harm, as Bilāl (may Allah be pleased with him) bore it, is higher. Mere fear for wealth, position, or reputation is not the compulsion the āyah means, and no compulsion ever makes it permissible to kill an innocent person.")

                        ArticleParagraph(articleMarkdown: "**Does a major sin make a Muslim a kāfir?**")
                        ArticleParagraph(verbatim: "No. A Muslim who commits a major sin without deeming it lawful is a sinner with deficient faith, not a disbeliever. Allah forgives everything less than shirk for whom He wills (4:48), He called two parties who fight one another believers, and in the law of retaliation He called the killer the brother of the one who may pardon him:")
                        ScriptureQuote(quran: "4:48", words: 0...12)
                        ScriptureQuote(quran: "49:9", words: 0...6)
                        ScriptureQuote(quran: "2:178", words: 14...24)
                        ArticleParagraph(verbatim: "Abū Dharr (may Allah be pleased with him) narrated that the Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:5827", cite: "Ṣaḥīḥ al-Bukhārī 5827", arabic: 50...76, english: 31...93)
                        ArticleParagraph(verbatim: "Abū Jaʿfar aṭ-Ṭaḥāwī (may Allah have mercy on him) recorded this as the creed of Ahl as-Sunnah:")
                        ScriptureQuote(text: "“We do not declare anyone of the people of the qiblah a disbeliever because of a sin, as long as he does not deem it lawful” (aṭ-Ṭaḥāwī, al-ʿAqīdah aṭ-Ṭaḥāwiyyah 57).", arabic: "وَلَا نُكَفِّرُ أَحَدًا مِن أَهلِ القِبلَةِ بِذَنبٍ مَا لَم يَستَحِلَّهُ", dimmed: true)
                        ArticleParagraph(verbatim: "This was the error of the Khawārij, who made the sinner a disbeliever, and of the Muʿtazilah, who placed him between the two stations in this world and in the Fire forever in the next. Ahl as-Sunnah say: he is under the will of Allah, forgiven if He wills, punished if He wills, and if he enters the Fire he does not remain in it forever, for the intercession and the mercy of Allah bring out whoever had faith in his heart.")

                        ArticleParagraph(articleMarkdown: "**Can a kāfir become Muslim by the shahādah?**")
                        ArticleParagraph(verbatim: "Yes. Whoever testifies that none has the right to be worshipped but Allah and that Muhammad is the Messenger of Allah, understanding it and meaning it, has entered Islam, and everything before it is wiped away:")
                        ScriptureQuote(quran: "8:38", words: 0...9)
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) said that whoever testifies to it, establishes the prayer, and gives zakāh has made his life and property inviolable except by a right that Islam itself establishes, and his reckoning is with Allah (Ṣaḥīḥ al-Bukhārī 25, Ṣaḥīḥ Muslim 22).")
                        ScriptureQuote(hadith: "bukhari:25", cite: "Ṣaḥīḥ al-Bukhārī 25, Ṣaḥīḥ Muslim 22", arabic: 37...68, english: 4...72)
                        ArticleParagraph(verbatim: "And he rebuked Usāmah ibn Zayd (may Allah be pleased with him) for killing a man in battle who said it at the last moment:")
                        ScriptureQuote(hadith: "bukhari:4269", cite: "Ṣaḥīḥ al-Bukhārī 4269", arabic: 65...90, english: 70...112)
                        ArticleParagraph(verbatim: "No ceremony or official is needed for Islam to be valid, though declaring it among Muslims is good; then the new Muslim learns the prayer and takes on the religion step by step. ʿAmr ibn al-ʿĀṣ (may Allah be pleased with him) was told that Islam wipes out what came before it (Ṣaḥīḥ Muslim 121), so no past sin, however great, bars the door.")
                        ScriptureQuote(hadith: "muslim:121", cite: "Ṣaḥīḥ Muslim 121", arabic: 176...208, english: 223...276)

                        ArticleParagraph(articleMarkdown: "**Can a Muslim be a kāfir while praying?**")
                        ArticleParagraph(verbatim: "Prayer is the greatest outward mark of Islam, but it is not a guarantee against the nullifiers. The hypocrites of Madinah prayed behind the Prophet (peace be upon him) while Allah counted them among the disbelievers:")
                        ScriptureQuote(quran: "4:142")
                        ArticleParagraph(verbatim: "And another wording of the hadith of the three signs of hypocrisy, quoted in the Key Terms below, adds:")
                        ScriptureQuote(hadith: "muslim:59c", cite: "Ṣaḥīḥ Muslim 59c", arabic: 25...33, english: 0...20)
                        ArticleParagraph(verbatim: "Likewise, one who prays but calls upon the dead for what only Allah gives, or practises magic, or mocks the religion, has fallen into what breaks Islam, as the list above shows; shirk voids the deeds it enters (39:65).")
                        ScriptureQuote(quran: "39:65", words: 7...13)
                        ArticleParagraph(verbatim: "That is the ruling on the deed itself, and whether a particular person who does it has left Islam still turns on the conditions and impediments already explained, which only the people of knowledge weigh for a given man. In dealing with people the matter is reversed: whoever prays and shows Islam is treated as a Muslim with a Muslim’s full rights, and no one may search his heart:")
                        ScriptureQuote(hadith: "bukhari:391", cite: "Ṣaḥīḥ al-Bukhārī 391", arabic: 31...50, english: 4...40)
                        ArticleParagraph(verbatim: "So the believer worries about his own heart before the hearts of those praying beside him: he guards his prayer from riyāʾ, his creed from shirk, and thinks well of his brothers.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Is abandoning the prayer kufr?**")
                        ArticleParagraph(verbatim: "The texts quoted above are severe: the Prophet (peace be upon him) placed the abandonment of the prayer between a man and shirk and kufr (Ṣaḥīḥ Muslim 82), called the prayer the covenant whose abandoner has disbelieved (Jāmiʿ at-Tirmidhī 2621), and his Companions saw no deed whose abandonment is disbelief except the prayer, as ʿAbdullāh ibn Shaqīq reported (Jāmiʿ at-Tirmidhī 2622). ʿUmar (may Allah be pleased with him) said as he lay wounded: “There is no share in Islam for one who leaves the prayer” (Muwaṭṭaʾ Mālik 83). On this basis Imām Aḥmad held that whoever abandons the prayer entirely, even while admitting it is obligatory, commits major kufr, and Ibn Bāz and Ibn al-ʿUthaymīn (may Allah have mercy on them) held the same. Abū Ḥanīfah, Mālik, and ash-Shāfiʿī held that he is a grave sinner who has not left Islam unless he denies that it is obligatory, understanding the kufr in these texts as minor kufr, and al-Albānī (may Allah have mercy on him) chose this view. Among their proofs is the hadith of ʿUbādah ibn aṣ-Ṣāmit:")
                        ScriptureQuote(hadith: "abudawud:1420", cite: "Sunan Abī Dāwūd 1420; graded Ṣaḥīḥ by al-Albānī", arabic: 58...96, english: 52...111)
                        ArticleParagraph(verbatim: "Ibn al-Qayyim set out both sides fairly in Kitāb aṣ-Ṣalāh. All agree that whoever denies the obligation of the five prayers is a disbeliever, that abandoning them is among the gravest of all sins, and that the one who leaves them stands in real danger of dying outside Islam; the difference concerns the one who never denies the obligation yet never prays. Whoever fears for his religion does not gamble it on the milder opinion. And even on the stronger view no one applies that ruling to a particular man he knows: that belongs to the scholars and the judge, as above. What is asked of a Muslim whose brother has left the prayer is that he call him back to it, gently and again.")

                        ArticleParagraph(articleMarkdown: "**Does a major sin make a Muslim a kāfir?**")
                        ArticleParagraph(verbatim: "No. A Muslim who commits a major sin without deeming it lawful is a sinner with deficient faith, not a disbeliever. Allah forgives everything less than shirk for whom He wills (4:48), He called two parties who fight one another believers, and in the law of retaliation He called the killer the brother of the one who may pardon him:")
                        ScriptureQuote(quran: "4:48", words: 0...12)
                        ScriptureQuote(quran: "49:9", words: 0...6)
                        ScriptureQuote(quran: "2:178", words: 14...24)
                        ArticleParagraph(verbatim: "Abū Dharr (may Allah be pleased with him) narrated that the Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:5827", cite: "Ṣaḥīḥ al-Bukhārī 5827", arabic: 50...76, english: 31...93)
                        ArticleParagraph(verbatim: "Abū Jaʿfar aṭ-Ṭaḥāwī (may Allah have mercy on him) recorded this as the creed of Ahl as-Sunnah:")
                        ScriptureQuote(text: "“We do not declare anyone of the people of the qiblah a disbeliever because of a sin, as long as he does not deem it lawful” (aṭ-Ṭaḥāwī, al-ʿAqīdah aṭ-Ṭaḥāwiyyah 57).", arabic: "وَلَا نُكَفِّرُ أَحَدًا مِن أَهلِ القِبلَةِ بِذَنبٍ مَا لَم يَستَحِلَّهُ", dimmed: true)
                        ArticleParagraph(verbatim: "This was the error of the Khawārij, who made the sinner a disbeliever, and of the Muʿtazilah, who placed him between the two stations in this world and in the Fire forever in the next. Ahl as-Sunnah say: he is under the will of Allah, forgiven if He wills, punished if He wills, and if he enters the Fire he does not remain in it forever, for the intercession and the mercy of Allah bring out whoever had faith in his heart.")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Kufr is covering the truth after it has come. Its nullifiers are known so that they are avoided, not so that Muslims label one another; the door of takfīr is guarded by knowledge, conditions, and the scholars.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Kufr (كُفر)**: from the root ك-ف-ر, kafara, “to cover, to conceal.” The Arabs called the night kāfir because it covers everything, and the farmer kāfir because he covers the seed with soil; the Quran uses the word in that sense when it likens this world to rain whose growth pleases the **kuffār**, the tillers:")
                        ScriptureQuote(quran: "57:20", words: 13...24)
                        ArticleParagraph(verbatim: "In the religion, kufr is covering the truth that the Messenger (peace be upon him) brought after it has reached one: by denying it, doubting it, refusing it out of pride, turning away from it, or hiding disbelief behind a show of faith. It is the opposite of īmān. Its second meaning, ingratitude, is the opposite of shukr, for the ungrateful person covers the favour he has received.")

                        ArticleParagraph(articleMarkdown: "**Kāfir (كَافِر)**, plural **kuffār (كُفَّار)** and **kāfirūn (كَافِرُون)**: one who covers the truth. In the Sharīʿah it is whoever is not a Muslim: the one to whom the message came and who rejected it, the one born outside Islam who never entered it (**kāfir aṣlī**), and the one who left it (**murtadd**). The word describes a person’s religious state; it is not an insult, and Allah commanded fairness and kindness toward disbelievers who do not fight the Muslims (Quran 60:8, quoted above).")

                        ArticleParagraph(articleMarkdown: "**Kufr akbar (الكُفر الأَكبَر)** and **kufr aṣghar (الكُفر الأَصغَر)**: major kufr, which removes a person from Islam, and minor kufr, which the texts call kufr because it resembles it, without removing one from the religion. Ahl as-Sunnah say that just as there are two shirks, two kinds of nifāq, and two kinds of Ẓulm, so there are two kinds of kufr; the next section explains them.")

                        ArticleParagraph(verbatim: "Ibn al-Qayyim (may Allah have mercy on him) divided major kufr into five kinds in Madārij as-Sālikīn:")
                        ScriptureQuote(text: "“Major kufr is of five kinds: the kufr of denial, the kufr of arrogance and refusal despite acknowledgement, the kufr of turning away, the kufr of doubt, and the kufr of hypocrisy” (Ibn al-Qayyim, Madārij as-Sālikīn 1/346).", arabic: "الكُفرُ الأَكبَرُ خَمسَةُ أَنوَاعٍ: كُفرُ تَكذِيبٍ، وَكُفرُ استِكبَارٍ وَإِبَاءٍ مَعَ التَّصدِيقِ، وَكُفرُ إِعرَاضٍ، وَكُفرُ شَكٍّ، وَكُفرُ نِفَاقٍ", dimmed: true)
                        ArticleParagraph(articleMarkdown: "**Takdhīb (تَكذِيب)** is calling the truth a lie (Quran 29:68).")
                        ScriptureQuote(quran: "29:68", words: 0...11)
                        ArticleParagraph(articleMarkdown: "**Istikbār (إِستِكبَار)** is refusing to submit out of pride while knowing the truth, the kufr of Iblīs, who did not deny that Allah had commanded him:")
                        ScriptureQuote(quran: "2:34", words: 5...12)
                        ArticleParagraph(articleMarkdown: "**Shakk (شَكّ)** is doubt about the truth of the message (Quran 14:9).")
                        ScriptureQuote(quran: "14:9", words: 24...36)
                        ArticleParagraph(articleMarkdown: "**Iʿrāḍ (إِعرَاض)** is turning away from it altogether, neither believing nor denying, neither learning nor acting:")
                        ScriptureQuote(quran: "32:22", words: 0...8)
                        ArticleParagraph(articleMarkdown: "**Nifāq (نِفَاق)** is hiding disbelief while displaying Islam (Quran 63:1-3).")
                        ScriptureQuote(quran: "63:1-3")

                        ArticleParagraph(articleMarkdown: "**Riddah (رِدَّة)** and **murtadd (مُرتَدّ)**: from radda, “to turn back.” Apostasy is leaving Islam after having entered it, by a belief, a statement, or an action that nullifies it, and the apostate is the murtadd. Allah warned:")
                        ScriptureQuote(quran: "2:217", words: 37...50)
                        ArticleParagraph(verbatim: "Even after apostasy the door of repentance stays open until death:")
                        ScriptureQuote(quran: "3:89")

                        ArticleParagraph(articleMarkdown: "**Nifāq akbar (النِّفَاق الأَكبَر)** and **nifāq aṣghar (النِّفَاق الأَصغَر)**: hypocrisy. The scholars of language derive it from the nāfiqāʾ, the hidden second exit of the jerboa’s burrow, because the hypocrite enters the religion by one door and leaves by another. Major hypocrisy, in belief, is concealing kufr behind a show of Islam, and it is worse than open disbelief:")
                        ScriptureQuote(quran: "4:145")
                        ArticleParagraph(verbatim: "Minor hypocrisy, in action, is having the traits of the hypocrites while believing; it does not remove one from Islam but is a grave sin and a road to the greater:")
                        ScriptureQuote(hadith: "bukhari:33", cite: "Ṣaḥīḥ al-Bukhārī 33, Ṣaḥīḥ Muslim 59a", arabic: 33...44, text: "“The signs of a hypocrite are three: Whenever he speaks, he tells a lie. Whenever he promises, he always breaks it (his promise ). If you trust him, he proves to be dishonest”")

                        ArticleParagraph(articleMarkdown: "**Takfīr (تَكفِير)**: declaring someone a kāfir. It is a ruling of the Sharīʿah, not a matter of opinion or anger: only Allah and His Messenger decide what is kufr and who is a kāfir, and applying that to a specific person has conditions and impediments that the section on the rules of takfīr sets out. It is the scholars and the Muslim judge who apply it to a named person, after examining him and establishing the proof; it is never the work of an individual acting on his own.")

                        ArticleParagraph(articleMarkdown: "**Istiḥlāl (إِستِحلَال)**: from Ḥalāl: treating as lawful what Allah made unlawful, or as unlawful what He made lawful, as a matter of belief. The sinner who knows he is sinning has not left Islam; the one who says that what Allah forbade is permitted has rejected Allah’s ruling. This is how the Salaf explained the Christians’ taking their monks as lords (Quran 9:31): they did not pray to them, but they made lawful what the monks made lawful and unlawful what they made unlawful (Ibn Kathīr, Tafsīr, at Quran 9:31, citing the hadith of ʿAdī ibn Ḥātim, Jāmiʿ at-Tirmidhī 3095; graded Ḥasan by al-Albānī).")
                        ScriptureQuote(quran: "9:31", words: 0...6)

                        ArticleParagraph(articleMarkdown: "**Juḥūd (جُحُود)**: denial of what one knows in his heart to be true. Allah said of Pharaoh’s people:")
                        ScriptureQuote(quran: "27:14", words: 0...5)
                        ArticleParagraph(verbatim: "And of the Quraysh, that they did not really think the Prophet a liar; it was the verses of Allah that the wrongdoers rejected (Quran 6:33).")
                        ScriptureQuote(quran: "6:33", words: 6...13)

                        ArticleParagraph(articleMarkdown: "**Kufr an-niʿmah (كُفر النِّعمَة)**: ingratitude for a favour, the kufr that is the opposite of shukr. It is not disbelief unless it is joined to denial of the Giver, but the Quran warns against it and the Prophet (peace be upon him) called it kufr:")
                        ScriptureQuote(quran: "14:7", words: 3...10)
                        ScriptureQuote(hadith: "bukhari:29", cite: "Ṣaḥīḥ al-Bukhārī 29", arabic: 26...42, english: 4...56)

                        ArticleParagraph(articleMarkdown: "**Zandaqah (زَندَقَة)** and **zindīq (زِندِيق)**: a word of Persian origin which many of the jurists use for the one who conceals disbelief while displaying Islam. Ibn Taymiyyah wrote in aṣ-Ṣārim al-Maslūl that the zindīq in the usage of many of the fuqahāʾ is the munāfiq of the Quran: two words for one reality.")

                        ArticleParagraph(articleMarkdown: "**Ahl al-Kitāb (أَهل الكِتَاب)**: the People of the Scripture, the Jews and the Christians, to whom the Torah and the Injīl were given. The Quran calls them by this name, invites them to the common word of tawḥīd (Quran 3:64), permits their food and marriage to their chaste women (Quran 5:5), and commands the finest manner in argument with them:")
                        ScriptureQuote(quran: "3:64", words: 0...16)
                        ScriptureQuote(quran: "29:46", words: 1...12)

                        ArticleParagraph(articleMarkdown: "**Millah (مِلَّة)**: the religion and way a people follow. The millah of Ibrāhīm is the tawḥīd Allah commanded the Prophet (peace be upon him) to follow:")
                        ScriptureQuote(quran: "16:123")
                        ArticleParagraph(verbatim: "When the scholars say that a kufr “removes one from the millah” they mean it takes him out of Islam, and “a kufr that does not remove one from the millah” is minor kufr.")

                        ArticleParagraph(articleMarkdown: "**Islam (إِسلَام)** and **īmān (إِيمَان)**: submission and faith. When the two are mentioned together, Islam is the outward deeds of the limbs and īmān the inward belief of the heart, as in the hadith of Jibrīl (Ṣaḥīḥ al-Bukhārī 50, Ṣaḥīḥ Muslim 8).")
                        ScriptureQuote(hadith: "bukhari:50", cite: "Ṣaḥīḥ al-Bukhārī 50, Ṣaḥīḥ Muslim 8a", arabic: 18...62, english: 0...82)
                        ArticleParagraph(verbatim: "When either is mentioned alone it includes the other. So every believer is a Muslim, but not every Muslim has reached faith:")
                        ScriptureQuote(quran: "49:14", words: 1...14)
                        ArticleParagraph(verbatim: "Ibn Taymiyyah explains this in Kitāb al-Īmān: the faith that the texts praise is belief, statement, and action, and it increases with obedience and decreases with sin.")

                        ArticleParagraph(articleMarkdown: "**The Khawārij (الخَوَارِج)** and **the Murjiʾah (المُرجِئَة)**: the two extremes between which Ahl as-Sunnah stand. The Khawārij, “those who went out,” rebelled against ʿAlī (may Allah be pleased with him) and held that a Muslim who commits a major sin becomes a kāfir who will abide in the Fire forever; the Prophet (peace be upon him) foretold them and described them as passing out of the religion as an arrow passes through its prey (Ṣaḥīḥ al-Bukhārī 6930). The Murjiʾah, from irjāʾ, “to defer,” put action outside faith; the extreme among them said that no sin harms one who believes, while the Murjiʾat al-fuqahāʾ of Kūfah still held the sinner to account. Ahl as-Sunnah hold that faith is belief, statement, and action, and that a major sin diminishes it without ending it (al-Ashʿarī, Maqālāt al-Islāmiyyīn p. 293; Ibn Taymiyyah, Kitāb al-Īmān, in Majmūʿ al-Fatāwā 7/241 and 7/308).")
                        ScriptureQuote(hadith: "bukhari:6930", cite: "Ṣaḥīḥ al-Bukhārī 6930, Ṣaḥīḥ Muslim 1066", arabic: 63...88, english: 63...110)
                    }
                }

                ArticleSourcesSection(article: "KufrView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Kufr")
        .englishArticle().selectableArticleList(article: "KufrView")
    }
}

struct BidahView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: bidʿah is a newly invented matter in the religion, in belief or in worship, that the Prophet and his Companions were not upon. Every bidʿah is misguidance, however good it looks, because the religion was completed.")
                    ArticleRootCard("bidah")
                    #if os(iOS)
                    ArticleFigureCard("bidahLine").articleCardRow()
                    #endif
                }

                Section(header: ArticleHeader("WHAT IS BIDʿAH?")) {
                    ArticleParagraph(articleMarkdown: "**Bidʿah (بِدعَة)** comes from **badaʿa**, to originate something without precedent; Allah is **al-Badīʿ**, the Originator of the heavens and the earth. In the religion, a bidʿah is a newly invented way in belief or in worship, intended to draw near to Allah, that has no basis in the Quran, the Sunnah, or the practice of the Companions. Imām ash-Shāṭibī defined it as “an invented way in the religion, resembling the Sharīʿah, by which drawing near to Allah is intended” (al-Iʿtiṣām 1/37).")

                    ArticleParagraph(articleMarkdown: "It is not about cars, phones, or medicine; those are worldly matters, and the default in worldly things is permission. Bidʿah is about **worship**, where the default is prohibition until the text permits. Worship is what Allah legislated, not what people find beautiful:")
                    ScriptureQuote(quran: "5:3", words: 39...49)
                    ArticleVersus(ArticleVersus.Side("Worldly matters", caption: "Cars, phones, medicine. The default is **permission**."),
                                  ArticleVersus.Side("Worship", caption: "What bidʿah is about. The default is **prohibition** until the text permits."), quranic: false)
                }

                Section(header: ArticleHeader("EVERY BIDʿAH IS MISGUIDANCE")) {
                    ArticleParagraph(verbatim: "The Prophet (peace be upon him) used to say in his sermons:")
                    ScriptureQuote(hadith: "muslim:867a", cite: "Ṣaḥīḥ Muslim 867", arabic: 64...78, english: 78...114)

                    ScriptureQuote(hadith: "bukhari:2697", cite: "Ṣaḥīḥ al-Bukhārī 2697, Ṣaḥīḥ Muslim 1718", arabic: 29...38, english: 4...22)

                    ScriptureQuote(hadith: "abudawud:4607", cite: "Sunan Abī Dāwūd 4607; graded Ṣaḥīḥ by al-Albānī", arabic: 112...132, english: 160...193)

                    ArticleParagraph(articleMarkdown: "Note the word **every**. The Prophet (peace be upon him) did not divide innovations in worship into good and bad; he said every one is misguidance. The Companions understood him that way. Ibn ʿUmar (may Allah be pleased with them both) said:")
                    ScriptureQuote(text: "“Every innovation is misguidance, even if the people see it as good” (al-Lālakāʾī, Sharḥ Uṣūl Iʿtiqād Ahl as-Sunnah 126; Ibn Baṭṭah, al-Ibānah 205).", arabic: "كُلُّ بِدعَةٍ ضَلَالَةٌ وَإِن رَآهَا النَّاسُ حَسَنَةً", dimmed: true)

                    ArticleParagraph(verbatim: "Ibn Masʿūd (may Allah be pleased with him) said:")
                    ScriptureQuote(hadith: "darimi:207", cite: "Sunan ad-Dārimī 207; al-Haythamī: its narrators are those of the Ṣaḥīḥ, Majmaʿ az-Zawāʾid 1/181", arabic: 23...27, text: "“Follow, and do not innovate, for you have been sufficed”")

                    ArticleParagraph(verbatim: "The Prophet (peace be upon him) said, in the wording of Ṣaḥīḥ Muslim:")
                    ScriptureQuote(hadith: "muslim:1718b", cite: "Ṣaḥīḥ Muslim 1718", arabic: 64...71, english: 51...69)
                }

                Section(header: ArticleHeader("THE COMPANIONS IN ACTION")) {
                    ArticleParagraph(verbatim: "Abū Mūsā al-Ashʿarī (may Allah be pleased with him) came to Ibn Masʿūd and told him he had seen, in the mosque of Kūfah, circles of people sitting with pebbles in their hands while a man said, “Say Allāhu akbar a hundred times,” “Say lā ilāha illā llāh a hundred times,” “Say subḥāna llāh a hundred times.” Ibn Masʿūd went to them and said:")
                    ScriptureQuote(hadith: "darimi:206", cite: "Sunan ad-Dārimī 206; graded Ṣaḥīḥ by al-Albānī, as-Silsilah aṣ-Ṣaḥīḥah 2005", arabic: 196...266, text: "“Count your sins, and I guarantee that nothing of your good deeds will be lost. Woe to you, O nation of Muḥammad, how quickly is your destruction! These are the Companions of your Prophet, plentiful; these are his garments not yet worn out and his vessels not yet broken. By the One in whose hand is my soul, either you are upon a religion more guided than the religion of Muḥammad, or you are opening a door of misguidance.” They said: By Allah, O Abū ʿAbd ar-Raḥmān, we intended nothing but good. He said: “How many intend good and never reach it”")

                    ArticleParagraph(articleMarkdown: "They were saying words of remembrance, in a mosque, intending good, and a Companion called it a door of misguidance, because the **manner** was invented. This is the measure: sincerity is not enough; the act must also be according to the Sunnah.")

                    // Abu, 2026-12-07: quotes from Abu's screenshots "wherever they match". Al-Albani's
                    // lesson from this very story, under the hadith that carries it (checked against
                    // the Sahihah text as Islamweb fatwa 132779 quotes it).
                    ArticleParagraph(verbatim: "Shaykh al-Albānī (may Allah have mercy on him), who graded this story authentic, drew the lesson from it:")
                    ScriptureQuote(text: "“Among the benefits taken from the hadith and the story: what counts is not how much worship is done, but that it is upon the Sunnah, far from innovation. Ibn Masʿūd (may Allah be pleased with him) pointed to this too, in his saying: ‘Moderation in the Sunnah is better than striving hard in an innovation’” (al-Albānī, as-Silsilah aṣ-Ṣaḥīḥah 2005; Ibn Masʿūd’s saying: al-Ḥākim, al-Mustadrak 357, with an authentic chain).", arabic: "وَمِنَ الفَوَائِدِ الَّتِي تُؤخَذُ مِنَ الحَدِيثِ وَالقِصَّةِ: أَنَّ العِبرَةَ لَيسَت بِكَثرَةِ العِبَادَةِ، وَإِنَّمَا بِكَونِهَا عَلَى السُّنَّةِ، بَعِيدَةً عَنِ البِدعَةِ، وَقَد أَشَارَ إِلَى هَذَا ابنُ مَسعُودٍ رَضِيَ اللَّهُ عَنهُ بِقَولِهِ أَيضًا: اقتِصَادٌ فِي سُنَّةٍ خَيرٌ مِنِ اجتِهَادٍ فِي بِدعَةٍ", dimmed: true)
                    #if os(iOS)
                    ArticleFigureCard("kufahCircle")
                    #endif
                }

                Section(header: ArticleHeader("“BUT ʿUMAR CALLED TARĀWĪḤ A GOOD BIDʿAH”")) {
                    ArticleParagraph(verbatim: "When ʿUmar (may Allah be pleased with him) gathered the people behind one reciter in Ramaḍān, he said, “What an excellent bidʿah this is” (Ṣaḥīḥ al-Bukhārī 2010).")
                    ScriptureQuote(hadith: "bukhari:2010", cite: "Ṣaḥīḥ al-Bukhārī 2010", arabic: 15...81, english: 6...135)
                    ArticleParagraph(verbatim: "This is the usual argument for “good innovation,” and it fails, because the Prophet (peace be upon him) had himself led the people in Tarāwīḥ for three nights and then stopped only for fear it would be made obligatory:")
                    ScriptureQuote(hadith: "bukhari:1129", cite: "Ṣaḥīḥ al-Bukhārī 1129, Ṣaḥīḥ Muslim 761", arabic: 65...79, english: 54...80)

                    ArticleParagraph(articleMarkdown: "Once revelation ended, that fear was gone, so ʿUmar revived a Sunnah the Prophet (peace be upon him) had established. He called it a bidʿah in the **linguistic** sense, something not seen for a while, not in the religious sense. The Prophet’s words “every innovation is misguidance” are not contradicted by a Companion reviving the Prophet’s own practice.")
                    ArticleChainDiagram([
                        ArticleChainLink("The Prophet ﷺ led Tarāwīḥ", "He led the people in it for three nights"),
                        ArticleChainLink("He stopped", "only for fear it would be made obligatory"),
                        ArticleChainLink("Revelation ended", "and that fear was gone"),
                        ArticleChainLink("ʿUmar gathered the people", "behind one reciter in Ramaḍān"),
                        ArticleChainLink("A Sunnah revived", "A bidʿah in the linguistic sense, not in the religious sense"),
                    ], caption: "Why ʿUmar’s “excellent bidʿah” is no proof for “good innovation”")
                }

                ArticleOnly(.long) {
                    // Ash-Shafi'i's two statements and what the four imams said (Abu, 2026-11-24: "Mention imam
                    // Shafii quote about Bid'ah and explain what that means and explain what the other 3 imams
                    // said", with bidah.com's series on it). Every quote checked against its printed source on
                    // Shamela; the weak attributions (Abu Hanifah's "hold to the athar" through Nuh al-Jami',
                    // "whoever approves has legislated") are left out or named as such.
                    Section(header: ArticleHeader("ASH-SHĀFIʿĪ AND THE “TWO KINDS” OF BIDʿAH")) {
                        ArticleParagraph(verbatim: "The other saying quoted for “good innovation” is Imām ash-Shāfiʿī’s (may Allah have mercy on him). It comes from two of his students. Ḥarmalah ibn Yaḥyā heard him say:")
                        ScriptureQuote(text: "“Innovation is of two kinds: praiseworthy innovation and blameworthy innovation. What agrees with the Sunnah is praiseworthy, and what opposes the Sunnah is blameworthy.” And he cited as his proof the words of ʿUmar ibn al-Khaṭṭāb about the night prayer of Ramaḍān: “What an excellent innovation it is” (Abū Nuʿaym, Ḥilyat al-Awliyāʾ 9/113).", arabic: "البِدعَةُ بِدعَتَانِ: بِدعَةٌ مَحمُودَةٌ، وَبِدعَةٌ مَذمُومَةٌ، فَمَا وَافَقَ السُّنَّةَ فَهُوَ مَحمُودٌ، وَمَا خَالَفَ السُّنَّةَ فَهُوَ مَذمُومٌ. وَاحتَجَّ بِقَولِ عُمَرَ بنِ الخَطَّابِ فِي قِيَامِ رَمَضَانَ: نِعمَتِ البِدعَةُ هِيَ", dimmed: true)

                        ArticleParagraph(verbatim: "And ar-Rabīʿ ibn Sulaymān, the student who transmitted his books, reported the fuller wording, which explains the first:")
                        ScriptureQuote(text: "“Newly invented matters are of two kinds. The first is what is invented that opposes a Book, a Sunnah, a report of the Companions, or a consensus: this is the innovation of misguidance. The second is what is invented of good that opposes none of these: this is a new thing that is not blameworthy. ʿUmar said of the night prayer of Ramaḍān, ‘What an excellent innovation this is,’ meaning that it was new and had not been done before, and even so, there is nothing in it that rejects what came before” (al-Bayhaqī, Manāqib ash-Shāfiʿī 1/468-469 and al-Madkhal 253, from ar-Rabīʿ; Ibn Taymiyyah called its chain Ṣaḥīḥ, Majmūʿ al-Fatāwā 20/163).", arabic: "المُحدَثَاتُ مِنَ الأُمُورِ ضَربَانِ: أَحَدُهُمَا مَا أُحدِثَ يُخَالِفُ كِتَابًا أَو سُنَّةً أَو أَثَرًا أَو إِجمَاعًا، فَهَذِهِ البِدعَةُ الضَّلَالَةُ. وَالثَّانِيَةُ مَا أُحدِثَ مِنَ الخَيرِ لَا خِلَافَ فِيهِ لِوَاحِدٍ مِن هَذَا، وَهَذِهِ مُحدَثَةٌ غَيرُ مَذمُومَةٍ، وَقَد قَالَ عُمَرُ رَضِيَ اللَّهُ عَنهُ فِي قِيَامِ شَهرِ رَمَضَانَ: نِعمَتِ البِدعَةُ هَذِهِ، يَعنِي أَنَّهَا مُحدَثَةٌ لَم تَكُن، وَإِذَا كَانَت فَلَيسَ فِيهَا رَدٌّ لِمَا مَضَى", dimmed: true)

                        ArticleParagraph(articleMarkdown: "**What he meant.** Read the two together and his meaning is plain. His “praiseworthy” kind is defined by agreement with the Book, the Sunnah, the Companions, and consensus, and the one example he gives for it is ʿUmar’s word about Tarāwīḥ, a prayer the Prophet (peace be upon him) had himself led in congregation, as the section above shows. So what he calls a praiseworthy innovation is something with a basis in the Sharīʿah that is new only in the language, which the scholars call **bidʿah lughawiyyah**. Anything invented in the religion against those sources he calls, in his own words, “the innovation of misguidance.” Nothing in either statement permits adding to worship what the Prophet did not legislate.")
                        ArticleTreeCard("Ash-Shāfiʿī’s two kinds", note: "Nothing in either statement permits adding to worship what the Prophet ﷺ did not legislate", branches: [
                            ArticleBranch("Praiseworthy", arabic: "بِدعَةٌ مَحمُودَةٌ", "What agrees with the Sunnah: new **only in the language**."),
                            ArticleBranch("Blameworthy", arabic: "بِدعَةٌ مَذمُومَةٌ", "What opposes the Sunnah: “the innovation of misguidance.”"),
                        ])

                        ArticleParagraph(verbatim: "That is how the scholars of the Sunnah after him read him. Ibn Hājar (may Allah have mercy on him), himself a Shāfiʿī, defined the term in his commentary on al-Bukhārī:")
                        ScriptureQuote(text: "“What is meant is what was invented and has no basis in the Sharīʿah, and in the usage of the Sharīʿah it is called bidʿah. Whatever has a basis in the Sharīʿah that points to it is not bidʿah. So bidʿah in the usage of the Sharīʿah is blameworthy, unlike its use in the language” (Ibn Ḥajar, Fatḥ al-Bārī 13/253).", arabic: "وَالمُرَادُ بِهَا مَا أُحدِثَ وَلَيسَ لَهُ أَصلٌ فِي الشَّرعِ، وَيُسَمَّى فِي عُرفِ الشَّرعِ بِدعَةً، وَمَا كَانَ لَهُ أَصلٌ يَدُلُّ عَلَيهِ الشَّرعُ فَلَيسَ بِبِدعَةٍ، فَالبِدعَةُ فِي عُرفِ الشَّرعِ مَذمُومَةٌ، بِخِلَافِ اللُّغَةِ", dimmed: true)

                        ArticleParagraph(verbatim: "And Ibn Rajab al-Ḥanbalī (may Allah have mercy on him), explaining the hadith “every innovation is misguidance” in Jāmiʿ al-ʿUlūm wa-l-Ḥikam, said of it and of ash-Shāfiʿī’s kind of statement:")
                        ScriptureQuote(text: "“His saying ‘every innovation is misguidance’ is among his comprehensive words; nothing is excluded from it, and it is a great foundation among the foundations of the religion” (Ibn Rajab, Jāmiʿ al-ʿUlūm wa-l-Ḥikam 2/128, hadith 28).", arabic: "فَقَولُهُ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ: كُلُّ بِدعَةٍ ضَلَالَةٌ، مِن جَوَامِعِ الكَلِمِ لَا يَخرُجُ عَنهُ شَيءٌ، وَهُوَ أَصلٌ عَظِيمٌ مِن أُصُولِ الدِّينِ", dimmed: true)
                        ScriptureQuote(text: "“As for what occurs in the words of the Salaf of approving some innovations, that is only in the linguistic sense of innovation, not the religious sense” (Ibn Rajab, Jāmiʿ al-ʿUlūm wa-l-Ḥikam 2/128, hadith 28).", arabic: "وَأَمَّا مَا وَقَعَ فِي كَلَامِ السَّلَفِ مِنِ استِحسَانِ بَعضِ البِدَعِ، فَإِنَّمَا ذَلِكَ فِي البِدَعِ اللُّغَوِيَّةِ لَا الشَّرعِيَّةِ", dimmed: true)

                        ArticleParagraph(articleMarkdown: "**What he did.** Ash-Shāfiʿī’s own practice shows the same. Muʿāwiyah used to touch all four corners of the Kaʿbah, and Ibn ʿAbbās objected that only two are touched:")
                        ScriptureQuote(hadith: "bukhari:1608", cite: "Ṣaḥīḥ al-Bukhārī 1608", arabic: 21...44, english: 12...47)
                        ArticleParagraph(verbatim: "Ash-Shāfiʿī took Ibn ʿAbbās’s side and answered Muʿāwiyah’s argument in his book al-Umm:")
                        ScriptureQuote(text: "“No one has left touching a corner out of abandoning the House of Allah the Exalted; rather, he touched what the Messenger of Allah (peace be upon him) touched, and held back from what the Messenger of Allah (peace be upon him) held back from touching” (ash-Shāfiʿī, al-Umm 2/188, Book of Ḥajj).", arabic: "وَلَكِن لَم يَدَع أَحَدٌ استِلَامَ الرُّكنِ هِجرَةً لِبَيتِ اللَّهِ تَعَالَى، وَلَكِنَّهُ استَلَمَ مَا استَلَمَ رَسُولُ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ، وَأَمسَكَ عَمَّا أَمسَكَ رَسُولُ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ عَنِ استِلَامِهِ", dimmed: true)
                        ArticleParagraph(verbatim: "Ibn Ḥajar summed up his answer in Fatḥ al-Bārī (3/474): we follow the Sunnah in what it did and in what it left. A scholar who would not touch two corners of the Kaʿbah, the most honoured building on earth, because the Prophet did not touch them, is the last person to approve of acts of worship the Prophet never did.")

                        ArticleParagraph(verbatim: "He also wrote a whole treatise, Ibṭāl al-Istiḥsān, “Refuting Istiḥsān,” against declaring things right in the religion by one’s own sense of what is good, and said in ar-Risālah:")
                        ScriptureQuote(text: "“Istiḥsān is only self-indulgence” (ash-Shāfiʿī, ar-Risālah, paragraph 1464).", arabic: "وَإِنَّمَا الِاستِحسَانُ تَلَذُّذٌ", dimmed: true)
                        ArticleParagraph(verbatim: "The famous line “whoever approves has legislated” is reported in his name by al-Ghazālī without a chain, as a summary of this position; his own words are the ones above.")

                        ArticleParagraph(articleMarkdown: "**The later division into five.** Some later scholars, among them al-ʿIzz ibn ʿAbd as-Salām and an-Nawawī, divided innovations into five rulings, from obligatory to forbidden, and Ibn Ḥajar mentions their division. Their examples of “obligatory” and “recommended” innovations are things like writing books of grammar to understand the Quran, building schools, and compiling the hadith: means that serve what the Sharīʿah commands, which the scholars of the Sunnah call **maṣlaḥah mursalah** (explained in the key terms below), not acts of worship. Ash-Shāṭibī answered in al-Iʿtiṣām that the division itself has no proof from the Sharīʿah, because if a proof of the Sharīʿah points to a thing being obligatory or recommended, it is not an innovation at all, and if none does, it cannot be called good. So the dispute is largely over the word; on the substance, adding new acts of worship, the four imāms and their schools are one.")
                    }

                    Section(header: ArticleHeader("WHAT THE FOUR IMĀMS SAID")) {
                        ArticleParagraph(articleMarkdown: "**Abū Ḥanīfah (d. 150 AH).** He named his sources and the limit he would not pass:")
                        ScriptureQuote(text: "“I take the Book of Allah; what I do not find there, I take from the Sunnah of the Messenger of Allah (peace be upon him); and what I find in neither the Book of Allah nor the Sunnah of the Messenger of Allah, I take the sayings of his Companions: I take the saying of whichever of them I choose and leave whichever I choose, but I do not leave their sayings for the saying of anyone else” (Ibn ʿAbd al-Barr, al-Intiqāʾ p. 142, and al-Khaṭīb, Tārīkh Baghdād 13/365, through Yaḥyā ibn aḍ-Ḍurays).", arabic: "آخُذُ بِكِتَابِ اللَّهِ، فَمَا لَم أَجِد فَبِسُنَّةِ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ، فَمَا لَم أَجِد فِي كِتَابِ اللَّهِ وَلَا فِي سُنَّةِ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ أَخَذتُ بِقَولِ أَصحَابِهِ، آخُذُ بِقَولِ مَن شِئتُ مِنهُم وَأَدَعُ مَن شِئتُ مِنهُم، وَلَا أَخرُجُ مِن قَولِهِم إِلَى قَولِ غَيرِهِم", dimmed: true)
                        ArticleParagraph(verbatim: "Nothing in religion, for him, comes from outside the Book, the Sunnah, and the Companions. A saying often quoted from him, “hold to the athar and the way of the Salaf, and beware of every newly invented matter, for it is an innovation,” is reported through Nūḥ ibn Abī Maryam (al-Harawī, Dhamm al-Kalām wa-Ahlih 1006), whom the critics of hadith accused of lying (Ibn Ḥajar, Taqrīb at-Tahdhīb 7210), so it is not relied on here; the statement above carries the same meaning on a sounder chain.")

                        ArticleParagraph(articleMarkdown: "**Mālik (d. 179 AH).** He made the completion of the religion the measure of every addition to it:")
                        ScriptureQuote(text: "“Whoever innovates in Islam an innovation that he sees as good has claimed that Muḥammad betrayed the message, for Allah says, ‘This day I have perfected for you your religion.’ So whatever was not religion that day is not religion today” (ash-Shāṭibī, al-Iʿtiṣām 1/64, reporting Ibn al-Mājishūn from Mālik; the scholars cite it without a graded chain).", arabic: "مَنِ ابتَدَعَ فِي الإِسلَامِ بِدعَةً يَرَاهَا حَسَنَةً فَقَد زَعَمَ أَنَّ مُحَمَّدًا صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ خَانَ الرِّسَالَةَ، لِأَنَّ اللَّهَ يَقُولُ: ﴿ٱلۡيَوۡمَ أَكۡمَلۡتُ لَكُمۡ دِينَكُمۡ﴾ فَمَا لَم يَكُن يَومَئِذٍ دِينًا فَلَا يَكُونُ اليَومَ دِينًا", dimmed: true)
                        ArticleParagraph(verbatim: "And in his al-Mabsūṭ, as Qāḍī ʿIyāḍ records:")
                        ScriptureQuote(text: "“Nothing will set right the last of this ummah except what set right its first” (Mālik, in al-Mabsūṭ, quoted by Qāḍī ʿIyāḍ, ash-Shifāʾ 2/88).", arabic: "وَلَا يُصلِحُ آخِرَ هَذِهِ الأُمَّةِ إِلَّا مَا أَصلَحَ أَوَّلَهَا", dimmed: true)
                        ArticleParagraph(verbatim: "His best-known ruling on bidʿah is about belief: his answer to the man who asked how Allah rose over the Throne. It has its own section, next.")

                        ArticleParagraph(articleMarkdown: "**Ash-Shāfiʿī (d. 204 AH).** His two statements on bidʿah, his treatise against istiḥsān, and his following of the Sunnah in what it left are set out in the section above. He also said, as quoted in the questions below, “If the hadith is authentic, then it is my madhhab” (an-Nawawī, al-Majmūʿ 1/63).")

                        ArticleParagraph(articleMarkdown: "**Aḥmad ibn Ḥanbal (d. 241 AH).** He opened his creed, Uṣūl as-Sunnah, with these words:")
                        ScriptureQuote(text: "“The foundations of the Sunnah with us are: holding fast to what the Companions of the Messenger of Allah were upon, taking them as an example, abandoning innovations; and every innovation is misguidance” (Aḥmad ibn Ḥanbal, Uṣūl as-Sunnah; al-Lālakāʾī 317).", arabic: "أُصُولُ السُّنَّةِ عِندَنَا: التَّمَسُّكُ بِمَا كَانَ عَلَيهِ أَصحَابُ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ، وَالِاقتِدَاءُ بِهِم، وَتَركُ البِدَعِ، وَكُلُّ بِدعَةٍ فَهِيَ ضَلَالَةٌ", dimmed: true)
                        ArticleParagraph(verbatim: "He said “every innovation,” as the Prophet did, and he held to it under the whip in the trial over the createdness of the Quran, refusing to say a word about Allah that the Companions had not said.")

                        ArticleParagraph(articleMarkdown: "**One position.** Four imāms in four cities, and the same answer: the measure is the Book, the Sunnah, and what the Companions were upon, and what is added to the religion beyond it is rejected. Their schools differ in hundreds of rulings of fiqh, but none of them made room for inventing worship.")
                        ArticleTableCard("The four imāms on bidʿah", columns: ["Imām", "Died", "What he said"], rows: [
                            ["Abū Ḥanīfah", "150 AH", "The Book, then the Sunnah, then the sayings of the Companions"],
                            ["Mālik", "179 AH", "“Whatever was not religion that day is not religion today”"],
                            ["Ash-Shāfiʿī", "204 AH", "What opposes the Sunnah is blameworthy"],
                            ["Aḥmad", "241 AH", "“Every innovation is misguidance”"],
                        ], note: "One position: the measure is the Book, the Sunnah, and what the Companions were upon.")
                    }

                    // Bid'ah in belief, with Imam Malik's rule on the rising at its centre (Abu, 2026-11-24:
                    // "mention imam malik quote in bidah too"). His answer moved here from the four imams so it
                    // has a heading of its own.
                    Section(header: ArticleHeader("BIDʿAH IN BELIEF: IMĀM MĀLIK AND THE RISING")) {
                        ArticleParagraph(verbatim: "Bidʿah is not only in worship. The first innovations in Islam were in belief, and the Salaf counted them the most dangerous of all. Ibn Taymiyyah (may Allah have mercy on him) named both kinds in his definition:")
                        ScriptureQuote(text: "“Bidʿah is whatever opposes the Book and the Sunnah, or the consensus of the Salaf of this Ummah, in beliefs and in acts of worship: like the sayings of the Khawārij, the Rāfiḍah, the Qadariyyah and the Jahmiyyah, and like those who worship by dancing and singing in the mosques” (Ibn Taymiyyah, Majmūʿ al-Fatāwā 18/346).", arabic: "وَالبِدعَةُ: مَا خَالَفَتِ الكِتَابَ وَالسُّنَّةَ أَو إِجمَاعَ سَلَفِ الأُمَّةِ مِنَ الِاعتِقَادَاتِ وَالعِبَادَاتِ، كَأَقوَالِ الخَوَارِجِ، وَالرَّوَافِضِ، وَالقَدَرِيَّةِ، وَالجَهمِيَّةِ، وَكَالَّذِينَ يَتَعَبَّدُونَ بِالرَّقصِ وَالغِنَاءِ فِي المَسَاجِدِ", dimmed: true)

                        ArticleParagraph(verbatim: "The first of them appeared while Companions were still alive. When the Qadariyyah began denying the decree in Baṣrah, two men went to ʿAbdullāh ibn ʿUmar (may Allah be pleased with them both) and told him. He answered:")
                        ScriptureQuote(hadith: "muslim:8a", cite: "Ṣaḥīḥ Muslim 8a", arabic: 132...162, english: 132...223)

                        ArticleParagraph(verbatim: "Imām Mālik (may Allah have mercy on him) gave the rule for the attributes of Allah in one sentence, and its last clause is about bidʿah. A man came into his circle and asked him how Allah rose over the Throne. He answered:")
                        ScriptureQuote(text: "“The rising is not unknown, the ‘how’ is not comprehensible, believing in it is obligatory, and asking about it is an innovation” (al-Bayhaqī, al-Asmāʾ wa-ṣ-Ṣifāt 867; al-Lālakāʾī 664).", arabic: "الِاستِوَاءُ غَيرُ مَجهُولٍ، وَالكَيفُ غَيرُ مَعقُولٍ، وَالإِيمَانُ بِهِ وَاجِبٌ، وَالسُّؤَالُ عَنهُ بِدعَةٌ", dimmed: true)
                        ArticleParagraph(verbatim: "He called a question an innovation because the Companions, who knew Allah and His Book best, never asked how Allah rises over His Throne; so the one who asks it has gone where they did not go. In the narration of Ibn Wahb, whose chain Ibn Ḥajar graded good (Fatḥ al-Bārī 13/406-407), Mālik said that the how “is lifted away from Him,” called the questioner a man of innovation, and had him sent out. The same rule that governs worship governs belief: what the Companions did not do, we do not do.")
                        ArticleParagraph(verbatim: "Each clause closes a door that a sect walked through. “The rising is not unknown” closes it on those who emptied the word of meaning or changed it to “conquered.” “The ‘how’ is not comprehensible” closes it on those who pictured it. “Believing in it is obligatory” closes it on those who denied it. And “asking about it is an innovation” closes the door of kalām, arguing about Allah by philosophy, which the Companions never opened.")
                        ArticleTreeCard("Mālik’s answer on the rising", note: "Each clause closes a door that a sect walked through", branches: [
                            ArticleBranch("“The rising is not unknown”", "Closes it on those who emptied the word of meaning or changed it to “conquered.”"),
                            ArticleBranch("“The ‘how’ is not comprehensible”", "Closes it on those who pictured it."),
                            ArticleBranch("“Believing in it is obligatory”", "Closes it on those who denied it."),
                            ArticleBranch("“Asking about it is an innovation”", "Closes the door of kalām, arguing about Allah by philosophy."),
                        ])

                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) himself warned against those who chase such questions. He recited the āyah on the clear and the unclear verses of the Quran (Quran 3:7), and said:")
                        ScriptureQuote(quran: "3:7", words: 13...25)
                        ScriptureQuote(hadith: "bukhari:4547", cite: "Ṣaḥīḥ al-Bukhārī 4547, Ṣaḥīḥ Muslim 2665", arabic: 74...85, text: "“When you see those who follow what is unclear in it, they are the ones Allah named, so beware of them.”")

                        ArticleParagraph(verbatim: "And he foretold that his nation would split over its beliefs as the nations before it had split, and named the one group that would be saved:")
                        ScriptureQuote(hadith: "abudawud:4597", cite: "Sunan Abī Dāwūd 4597; graded ḥasan by al-Albānī", arabic: 56...83, text: "“Those before you of the People of the Book split into seventy-two sects, and this nation will split into seventy-three: seventy-two in the Fire and one in Paradise, and it is the Jamāʿah.”")

                        ArticleParagraph(verbatim: "The Jamāʿah is those upon what the Prophet and his Companions were upon. The Khawārij, the Qadariyyah, the Jahmiyyah, the Muʿtazilah and those after them split off over belief before anything else, and every one of them began with a question the Companions had not asked. The schools of belief, and the Salaf’s answer to each, are on their own page:")
                        ArticleDoorRow(door: .article("AqeedahMadhabView"))
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("ASH-SHĀFIʿĪ AND THE “TWO KINDS” OF BIDʿAH")) {
                        ArticleParagraph(verbatim: "The other saying quoted for “good innovation” is Imām ash-Shāfiʿī’s (may Allah have mercy on him). His student Ḥarmalah ibn Yaḥyā heard him say:")
                        ScriptureQuote(text: "“Innovation is of two kinds: praiseworthy innovation and blameworthy innovation. What agrees with the Sunnah is praiseworthy, and what opposes the Sunnah is blameworthy.” And he cited as his proof the words of ʿUmar ibn al-Khaṭṭāb about the night prayer of Ramaḍān: “What an excellent innovation it is” (Abū Nuʿaym, Ḥilyat al-Awliyāʾ 9/113).", arabic: "البِدعَةُ بِدعَتَانِ: بِدعَةٌ مَحمُودَةٌ، وَبِدعَةٌ مَذمُومَةٌ، فَمَا وَافَقَ السُّنَّةَ فَهُوَ مَحمُودٌ، وَمَا خَالَفَ السُّنَّةَ فَهُوَ مَذمُومٌ. وَاحتَجَّ بِقَولِ عُمَرَ بنِ الخَطَّابِ فِي قِيَامِ رَمَضَانَ: نِعمَتِ البِدعَةُ هِيَ", dimmed: true)

                        ArticleParagraph(articleMarkdown: "**What he meant.** His “praiseworthy” kind is defined by agreement with the Sunnah, and the one example he gives for it is ʿUmar’s word about Tarāwīḥ, a prayer the Prophet (peace be upon him) had himself led in congregation, as the section above shows. So what he calls a praiseworthy innovation is something with a basis in the Sharīʿah that is new only in the language, which the scholars call **bidʿah lughawiyyah**. In the fuller wording reported by his student ar-Rabīʿ ibn Sulaymān, anything invented against a Book, a Sunnah, a report of the Companions, or a consensus he calls “the innovation of misguidance.” Nothing in either statement permits adding to worship what the Prophet did not legislate.")
                        ArticleTreeCard("Ash-Shāfiʿī’s two kinds", note: "Nothing in either statement permits adding to worship what the Prophet ﷺ did not legislate", branches: [
                            ArticleBranch("Praiseworthy", arabic: "بِدعَةٌ مَحمُودَةٌ", "What agrees with the Sunnah: new **only in the language**."),
                            ArticleBranch("Blameworthy", arabic: "بِدعَةٌ مَذمُومَةٌ", "What opposes the Sunnah: “the innovation of misguidance.”"),
                        ])

                        ArticleParagraph(verbatim: "That is how the scholars of the Sunnah after him read him. Ibn Hājar (may Allah have mercy on him), himself a Shāfiʿī, defined the term in his commentary on al-Bukhārī:")
                        ScriptureQuote(text: "“What is meant is what was invented and has no basis in the Sharīʿah, and in the usage of the Sharīʿah it is called bidʿah. Whatever has a basis in the Sharīʿah that points to it is not bidʿah. So bidʿah in the usage of the Sharīʿah is blameworthy, unlike its use in the language” (Ibn Ḥajar, Fatḥ al-Bārī 13/253).", arabic: "وَالمُرَادُ بِهَا مَا أُحدِثَ وَلَيسَ لَهُ أَصلٌ فِي الشَّرعِ، وَيُسَمَّى فِي عُرفِ الشَّرعِ بِدعَةً، وَمَا كَانَ لَهُ أَصلٌ يَدُلُّ عَلَيهِ الشَّرعُ فَلَيسَ بِبِدعَةٍ، فَالبِدعَةُ فِي عُرفِ الشَّرعِ مَذمُومَةٌ، بِخِلَافِ اللُّغَةِ", dimmed: true)

                        ArticleParagraph(articleMarkdown: "**The later division into five.** Some later scholars, among them al-ʿIzz ibn ʿAbd as-Salām and an-Nawawī, divided innovations into five rulings, from obligatory to forbidden. Their examples of “obligatory” and “recommended” innovations, such as writing books of grammar to understand the Quran and compiling the hadith, are means that serve what the Sharīʿah commands, not acts of worship. So the dispute is largely over the word; on the substance, adding new acts of worship, the four imāms and their schools are one.")
                    }

                    Section(header: ArticleHeader("WHAT THE FOUR IMĀMS SAID")) {
                        ArticleParagraph(articleMarkdown: "**Abū Ḥanīfah (d. 150 AH)** took his religion from the Book of Allah, then the Sunnah, then the sayings of the Companions, and would not leave their sayings for the saying of anyone else (Ibn ʿAbd al-Barr, al-Intiqāʾ p. 142).")

                        ArticleParagraph(articleMarkdown: "**Mālik (d. 179 AH).** He made the completion of the religion the measure of every addition to it:")
                        ScriptureQuote(text: "“Whoever innovates in Islam an innovation that he sees as good has claimed that Muḥammad betrayed the message, for Allah says, ‘This day I have perfected for you your religion.’ So whatever was not religion that day is not religion today” (ash-Shāṭibī, al-Iʿtiṣām 1/64, reporting Ibn al-Mājishūn from Mālik; the scholars cite it without a graded chain).", arabic: "مَنِ ابتَدَعَ فِي الإِسلَامِ بِدعَةً يَرَاهَا حَسَنَةً فَقَد زَعَمَ أَنَّ مُحَمَّدًا صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ خَانَ الرِّسَالَةَ، لِأَنَّ اللَّهَ يَقُولُ: ﴿ٱلۡيَوۡمَ أَكۡمَلۡتُ لَكُمۡ دِينَكُمۡ﴾ فَمَا لَم يَكُن يَومَئِذٍ دِينًا فَلَا يَكُونُ اليَومَ دِينًا", dimmed: true)

                        ArticleParagraph(articleMarkdown: "**Ash-Shāfiʿī (d. 204 AH).** His two statements on bidʿah are set out in the section above.")

                        ArticleParagraph(articleMarkdown: "**Aḥmad ibn Ḥanbal (d. 241 AH).** He opened his creed, Uṣūl as-Sunnah, with these words:")
                        ScriptureQuote(text: "“The foundations of the Sunnah with us are: holding fast to what the Companions of the Messenger of Allah were upon, taking them as an example, abandoning innovations; and every innovation is misguidance” (Aḥmad ibn Ḥanbal, Uṣūl as-Sunnah; al-Lālakāʾī 317).", arabic: "أُصُولُ السُّنَّةِ عِندَنَا: التَّمَسُّكُ بِمَا كَانَ عَلَيهِ أَصحَابُ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ، وَالِاقتِدَاءُ بِهِم، وَتَركُ البِدَعِ، وَكُلُّ بِدعَةٍ فَهِيَ ضَلَالَةٌ", dimmed: true)

                        ArticleParagraph(articleMarkdown: "**One position.** Four imāms in four cities, and the same answer: the measure is the Book, the Sunnah, and what the Companions were upon, and what is added to the religion beyond it is rejected. Their schools differ in hundreds of rulings of fiqh, but none of them made room for inventing worship.")
                        ArticleTableCard("The four imāms on bidʿah", columns: ["Imām", "Died", "What he said"], rows: [
                            ["Abū Ḥanīfah", "150 AH", "The Book, then the Sunnah, then the sayings of the Companions"],
                            ["Mālik", "179 AH", "“Whatever was not religion that day is not religion today”"],
                            ["Ash-Shāfiʿī", "204 AH", "What opposes the Sunnah is blameworthy"],
                            ["Aḥmad", "241 AH", "“Every innovation is misguidance”"],
                        ], note: "One position: the measure is the Book, the Sunnah, and what the Companions were upon.")
                    }

                    Section(header: ArticleHeader("BIDʿAH IN BELIEF: IMĀM MĀLIK AND THE RISING")) {
                        ArticleParagraph(verbatim: "Bidʿah is not only in worship. The first innovations in Islam were in belief, and the Salaf counted them the most dangerous of all. Ibn Taymiyyah (may Allah have mercy on him) named both kinds in his definition:")
                        ScriptureQuote(text: "“Bidʿah is whatever opposes the Book and the Sunnah, or the consensus of the Salaf of this Ummah, in beliefs and in acts of worship: like the sayings of the Khawārij, the Rāfiḍah, the Qadariyyah and the Jahmiyyah, and like those who worship by dancing and singing in the mosques” (Ibn Taymiyyah, Majmūʿ al-Fatāwā 18/346).", arabic: "وَالبِدعَةُ: مَا خَالَفَتِ الكِتَابَ وَالسُّنَّةَ أَو إِجمَاعَ سَلَفِ الأُمَّةِ مِنَ الِاعتِقَادَاتِ وَالعِبَادَاتِ، كَأَقوَالِ الخَوَارِجِ، وَالرَّوَافِضِ، وَالقَدَرِيَّةِ، وَالجَهمِيَّةِ، وَكَالَّذِينَ يَتَعَبَّدُونَ بِالرَّقصِ وَالغِنَاءِ فِي المَسَاجِدِ", dimmed: true)

                        ArticleParagraph(verbatim: "Imām Mālik (may Allah have mercy on him) gave the rule for the attributes of Allah in one sentence, and its last clause is about bidʿah. A man came into his circle and asked him how Allah rose over the Throne. He answered:")
                        ScriptureQuote(text: "“The rising is not unknown, the ‘how’ is not comprehensible, believing in it is obligatory, and asking about it is an innovation” (al-Bayhaqī, al-Asmāʾ wa-ṣ-Ṣifāt 867; al-Lālakāʾī 664).", arabic: "الِاستِوَاءُ غَيرُ مَجهُولٍ، وَالكَيفُ غَيرُ مَعقُولٍ، وَالإِيمَانُ بِهِ وَاجِبٌ، وَالسُّؤَالُ عَنهُ بِدعَةٌ", dimmed: true)
                        ArticleParagraph(verbatim: "He called a question an innovation because the Companions, who knew Allah and His Book best, never asked how Allah rises over His Throne; so the one who asks it has gone where they did not go. In the narration of Ibn Wahb, whose chain Ibn Ḥajar graded good (Fatḥ al-Bārī 13/406-407), Mālik said that the how “is lifted away from Him,” called the questioner a man of innovation, and had him sent out. The same rule that governs worship governs belief: what the Companions did not do, we do not do.")

                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) foretold that his nation would split over its beliefs as the nations before it had split, and named the one group that would be saved:")
                        ScriptureQuote(hadith: "abudawud:4597", cite: "Sunan Abī Dāwūd 4597; graded ḥasan by al-Albānī", arabic: 56...83, text: "“Those before you of the People of the Book split into seventy-two sects, and this nation will split into seventy-three: seventy-two in the Fire and one in Paradise, and it is the Jamāʿah.”")

                        ArticleParagraph(verbatim: "The Jamāʿah is those upon what the Prophet and his Companions were upon. The Khawārij, the Qadariyyah, the Jahmiyyah, the Muʿtazilah and those after them split off over belief before anything else, and every one of them began with a question the Companions had not asked. The schools of belief, and the Salaf’s answer to each, are on their own page:")
                        ArticleDoorRow(door: .article("AqeedahMadhabView"))
                    }
                }

                Section(header: ArticleHeader("WHY IT IS SO SERIOUS")) {
                    ArticleParagraph(verbatim: "Imām Mālik’s words on this, that whoever sees an innovation as good has accused the Prophet of betraying the message, are quoted under the four imāms above.")

                    ArticleParagraph(verbatim: "Sufyān ath-Thawrī (may Allah have mercy on him) said:")
                    ScriptureQuote(text: "“Innovation is more beloved to Iblīs than sin, for sin is repented from, and innovation is not repented from” (Abū Nuʿaym, Ḥilyat al-Awliyāʾ 7/26; al-Lālakāʾī 238).", arabic: "البِدعَةُ أَحَبُّ إِلَى إِبلِيسَ مِنَ المَعصِيَةِ، المَعصِيَةُ يُتَابُ مِنهَا، وَالبِدعَةُ لَا يُتَابُ مِنهَا", dimmed: true)

                    ArticleParagraph(verbatim: "The sinner knows he is sinning and may repent; the innovator thinks he is worshipping, so he never repents. And an innovation always crowds out a Sunnah: the effort and love that should have gone to what the Prophet (peace be upon him) taught go to what he never taught.")
                    ArticleVersus(ArticleVersus.Side("The sinner", caption: "Knows he is sinning and **may repent**."),
                                  ArticleVersus.Side("The innovator", caption: "Thinks he is worshipping, so he **never repents**."), quranic: false)

                    // Abu, 2026-12-07 (a quote from Abu's screenshots). Ibn WaDDaaH 4: "Asad, from a man, from
                    // Ibn al-Mubaarak and Yusuf ibn Asbaat, who said: Abdullah ibn Mas'ud said". One link is
                    // unnamed and neither of the two met Ibn Mas'ud, so it is given as reported, chain stated.
                    ArticleParagraph(verbatim: "And no innovation is left without an answer. Ibn Masʿūd (may Allah be pleased with him) is reported to have said:")
                    ScriptureQuote(text: "“At every innovation by which Islam is plotted against, Allah has a friend from among His friends who defends the religion against it and makes its signs known. So make the most of being present at those places, and put your trust in Allah” (Ibn Waḍḍāḥ, al-Bidaʿ wa-n-Nahy ʿanhā 4, through Ibn al-Mubārak, without a connected chain to Ibn Masʿūd).", arabic: "إِنَّ لِلَّهِ عِندَ كُلِّ بِدعَةٍ كِيدَ بِهَا الإِسلَامُ وَلِيًّا مِن أَولِيَائِهِ يَذُبُّ عَنهَا وَيَنطِقُ بِعَلَامَتِهَا، فَاغتَنِمُوا حُضُورَ تِلكَ المَوَاطِنِ، وَتَوَكَّلُوا عَلَى اللَّهِ", dimmed: true)
                }

                Section(header: ArticleHeader("EXAMPLES")) {
                    ArticleParagraph(verbatim: "Celebrating the Prophet’s birthday (see “The Mawlid”); set congregational dhikr chanted in unison or with movements; fixing acts of worship to times and numbers the Sunnah did not fix, such as special prayers for the night of the fifteenth of Shaʿbān; building over graves and travelling to them for blessing; reciting the intention aloud before prayer; and adding words to the adhān. Each was measured by the Salaf against the same question: did the Prophet and his Companions do it, when they could have?")
                    ArticleChecklist([
                        "Celebrating the Prophet’s birthday",
                        "Set congregational dhikr chanted in unison or with movements",
                        "Fixing acts of worship to times and numbers the Sunnah did not fix",
                        "Building over graves and travelling to them for blessing",
                        "Reciting the intention aloud before prayer",
                        "Adding words to the adhān",
                    ], title: "Examples of bidʿah", systemImage: "xmark.circle.fill")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Are cars, phones, microphones, and printed Muṣḥafs bidʿah?**")
                        ArticleParagraph(verbatim: "No. Bidʿah is in the religion, in what is done to draw near to Allah. Worldly means are judged by a different rule. When the Prophet (peace be upon him) gave the people of Madinah an opinion about pollinating their date palms and the crop failed, he said:")
                        ScriptureQuote(hadith: "muslim:2363", cite: "Ṣaḥīḥ Muslim 2363", arabic: 72...75, english: 54...67)
                        ArticleParagraph(articleMarkdown: "Ibn Taymiyyah (may Allah have mercy on him) set out the rule in Majmūʿ al-Fatāwā: in acts of worship the default is restriction, so nothing is legislated except what Allah legislated, while in customs and worldly dealings the default is permission, so nothing is forbidden except what Allah forbade. A microphone carries the adhān; it does not add to it. A printed Muṣḥaf carries the Quran; it does not add to it. The test of bidʿah is whether the **act of worship** itself has been changed, not whether the tools around it are new.")

                        ArticleParagraph(articleMarkdown: "**Was compiling the Quran into one book a bidʿah?**")
                        ArticleParagraph(verbatim: "No, and the objection was raised by the Companions themselves, twice, and answered twice. After many reciters were killed at al-Yamāmah, ʿUmar urged Abū Bakr to gather the Quran. Abū Bakr later told Zayd ibn Thābit (may Allah be pleased with them all) what had passed between them:")
                        ScriptureQuote(hadith: "bukhari:4986", cite: "Ṣaḥīḥ al-Bukhārī 4986", arabic: 74...106, english: 114...167)
                        ArticleParagraph(verbatim: "Then Abū Bakr charged Zayd, who had been one of the Prophet’s scribes of revelation, with the task, and Zayd raised the same objection:")
                        ScriptureQuote(hadith: "bukhari:4986", cite: "Ṣaḥīḥ al-Bukhārī 4986", arabic: 147...191, english: 248...331)
                        ArticleParagraph(verbatim: "Three things make this a preservation and not an invention. First, the Prophet (peace be upon him) had the Quran written down in his own lifetime by his scribes, of whom Zayd was one, as the same hadith says (“you used to write the revelation for the Messenger of Allah”), and he forbade writing anything else so that the Quran would stand alone:")
                        ScriptureQuote(hadith: "muslim:3004", cite: "Ṣaḥīḥ Muslim 3004", arabic: 29...37, english: 0...21)
                        ArticleParagraph(articleMarkdown: "Second, what Abū Bakr did was gather those already written pieces into one place, checked against the memories of the Companions, so that an obligation, guarding the Quran, would be fulfilled. Third, the Muṣḥaf is not itself an act of worship: no one prays to it, reads it on an appointed night, or believes the codex brings reward. It is a means, and a means takes the ruling of its aim. This is exactly the **maṣlaḥah mursalah (مَصلَحَة مُرسَلَة)**, the unrestricted benefit described in the key terms, and ash-Shāṭibī uses it as the example that shows the difference between a means and a bidʿah.")

                        ArticleParagraph(articleMarkdown: "**What about ʿUmar and Tarāwīḥ?**")
                        ArticleParagraph(verbatim: "ʿUmar (may Allah be pleased with him) gathered the people behind one reciter for a prayer the Prophet (peace be upon him) had himself led in congregation and left only for fear of its being made obligatory, so he called it a bidʿah in the linguistic sense, as the section above explains.")

                        ArticleParagraph(articleMarkdown: "**What about “whoever starts a good sunnah”?**")
                        ArticleParagraph(verbatim: "The full hadith, with its context, is the answer. Some poor Bedouins came to the Prophet (peace be upon him); he urged the people to give charity and they were slow, until a man of the Anṣār brought a purse of silver, then another, then the rest followed and his face lit up. Then he said:")
                        ScriptureQuote(hadith: "muslim:1017e", cite: "Ṣaḥīḥ Muslim 1017", arabic: 93...134, english: 0...73)
                        ArticleParagraph(articleMarkdown: "The “good practice” was charity, which Allah had already legislated; the man was the first to act, and the others followed. So **sanna** here means to be the first to do, or to revive, a legislated deed. Three points confirm it. The hadith says “in Islam,” and an innovation is not from Islam. The same hadith speaks of an “evil practice,” so the Prophet (peace be upon him) is not authorising whatever people call good; the Sharīʿah is what decides which is which. And the same Prophet said “every innovation is misguidance” in the same religion; his words do not contradict each other, so the one is understood in the light of the other. Ibn al-ʿUthaymīn (may Allah have mercy on him) explains the hadith this way in al-Ibdāʿ fī Kamāl ash-Sharʿ.")

                        ArticleParagraph(articleMarkdown: "**Is celebrating the Prophet’s birthday, the night of Isrāʾ and Miʿrāj, or the middle of Shaʿbān a bidʿah?**")
                        ArticleParagraph(verbatim: "Yes, as festivals and as gatherings of appointed worship, because no act of worship was legislated for those nights. The Mawlid has its own page. For the night of the Isrāʾ, Ibn al-Qayyim writes in Zād al-Maʿād that no established report fixes its month, its ten-day period, or its night, and the Companions, who knew the event best, singled out no night for it with any worship. For the middle of Shaʿbān, Ibn Rajab records in Laṭāʾif al-Maʿārif that some of the Tābiʿūn of Syria revered the night with their own worship, while most of the scholars of the Ḥijāz, among them ʿAṭāʾ and Ibn Abī Mulaykah, and the jurists of Madinah and the companions of Mālik, rejected gathering in the mosques for it and called all of that an innovation; and no particular prayer or gathering for it is established from the Prophet (peace be upon him) or his Companions. Whatever is said about the reports of Allah’s forgiveness on that night, none of them contains a command to gather, to pray a particular prayer, or to fast that day in particular. Fasting in Shaʿbān generally, and praying at night generally, are Sunnah on every night of the year.")

                        ArticleParagraph(articleMarkdown: "**Is group dhikr in unison, or dhikr with beads, bidʿah?**")
                        ArticleParagraph(verbatim: "Dhikr chanted together at a set count is the very thing Ibn Masʿūd condemned in the Kūfah mosque, as related above, and he did not accept “we intended nothing but good” as an answer. What the Prophet (peace be upon him) taught was counting on the fingers:")
                        ScriptureQuote(hadith: "abudawud:1501", cite: "Sunan Abī Dāwūd 1501; graded ḥasan by al-Albānī", arabic: 18...35, english: 0...51)
                        ArticleParagraph(verbatim: "The report praising the rosary is not authentic; al-Albānī judged it fabricated (as-Silsilah aḍ-Ḍaʿīfah 83). On counting with beads itself the scholars differed: al-Albānī counted it an innovation, while Ibn Bāz and Ibn al-ʿUthaymīn held it permissible and counting on the fingers better, and all agree the fingers are the Sunnah. The gatherings of remembrance that the Prophet (peace be upon him) praised are real, but they are gatherings of the Quran, of knowledge, and of each person remembering Allah as he taught, not invented chants:")
                        ScriptureQuote(hadith: "muslim:2700a", cite: "Ṣaḥīḥ Muslim 2700", arabic: 42...60, english: 25...62)
                        ArticleParagraph(verbatim: "The Companions sat in such gatherings, and none of them swayed, chanted a fixed number in one voice, or appointed a leader to call out the count. Remember Allah as much as you can, in your own voice, and you have the whole of that reward.")

                        ArticleParagraph(articleMarkdown: "**Is the one who innovates a disbeliever?**")
                        ArticleParagraph(verbatim: "No, unless the innovation is itself disbelief and the conditions of takfīr are met in his case. Ahl as-Sunnah are the most careful of people about this, because the Prophet (peace be upon him) warned:")
                        ScriptureQuote(hadith: "bukhari:6103", cite: "Ṣaḥīḥ al-Bukhārī 6103", arabic: 40...49, english: 4...23)
                        ArticleParagraph(verbatim: "Imām Aḥmad, who was imprisoned and beaten by rulers calling to the innovation that the Quran is created, prayed for them, sought forgiveness for them, and did not declare them disbelievers as individuals, as Ibn Taymiyyah records in Majmūʿ al-Fatāwā. But not being a disbeliever is not the same as being safe. The Prophet (peace be upon him) described people driven away from his Pool on the Day of Judgement:")
                        ScriptureQuote(hadith: "bukhari:6584", cite: "Ṣaḥīḥ al-Bukhārī 6584, Ṣaḥīḥ Muslim 2290", arabic: 27...42, english: 38...82)
                        ArticleParagraph(verbatim: "So the innovator is a Muslim who has been warned, and we hope for his repentance and pray for him; we do not take his innovation, and we do not make him a disbeliever.")

                        ArticleParagraph(articleMarkdown: "**Is every voluntary act of worship the Prophet did not do a bidʿah?**")
                        ArticleParagraph(verbatim: "No. The Sharīʿah contains general commands: pray extra, fast extra, give charity, recite the Quran, remember Allah, and it left the amount open. The Prophet (peace be upon him) said to Rabīʿah ibn Kaʿb, who asked to be his companion in Paradise:")
                        ScriptureQuote(hadith: "muslim:489", cite: "Ṣaḥīḥ Muslim 489", arabic: 64...68, english: 53...66)
                        ArticleParagraph(verbatim: "And when he heard Bilāl’s footsteps in Paradise and asked him about his most hopeful deed, Bilāl said:")
                        ScriptureQuote(hadith: "bukhari:1149", cite: "Ṣaḥīḥ al-Bukhārī 1149", arabic: 52...74, english: 36...65)
                        ArticleParagraph(articleMarkdown: "Bilāl chose to pray after every wuḍūʾ, and the Prophet (peace be upon him) approved it, because voluntary prayer after wuḍūʾ is legislated in general and Bilāl added no new form, number, or claim to it. Bidʿah begins when a person **specifies** what the Sharīʿah left open, or opens what the Sharīʿah restricted: a prayer on a fixed night with a fixed number of rakʿahs and a fixed recitation, a dhikr with a fixed count in a fixed gathering, a fast tied to a date the Sunnah never tied it to. Ibn al-ʿUthaymīn (may Allah have mercy on him) summarised the conditions of following in al-Ibdāʿ fī Kamāl ash-Sharʿ: the act must agree with the Sharīʿah in its cause, kind, amount, manner, time, and place. Where all six are as the Sunnah left them, the act is Sunnah; where one is invented, the act is bidʿah even if its origin is legislated.")

                        ArticleParagraph(articleMarkdown: "**Why is bidʿah worse than an ordinary sin?**")
                        ArticleParagraph(verbatim: "Sufyān ath-Thawrī’s words above give the reason: the sinner knows he is disobeying and may repent, while the innovator thinks he is obeying and therefore never turns back. Allah described such people:")
                        ScriptureQuote(quran: "18:103-104")
                        ArticleParagraph(verbatim: "A bidʿah also does what a sin does not: it changes the religion itself for those who come after.")

                        ArticleParagraph(articleMarkdown: "**Is following a madhhab or a scholar a bidʿah?**")
                        ArticleParagraph(verbatim: "No. Learning the religion from those who know it is commanded:")
                        ScriptureQuote(quran: "16:43", words: 8...14)
                        ArticleParagraph(verbatim: "The Companions themselves followed the verdicts of the scholars among them, and the four imāms are trusted inheritors of the Sunnah whose schools preserved the fiqh of the Salaf. What the imāms forbade was clinging to a man’s opinion after the Prophet’s word is known to oppose it. Ash-Shāfiʿī (may Allah have mercy on him) said:")
                        ScriptureQuote(text: "“If the hadith is authentic, then it is my madhhab” (ash-Shāfiʿī, related by an-Nawawī in al-Majmūʿ 1/63, introduction).", arabic: "إِذَا صَحَّ الحَدِيثُ فَهُوَ مَذهَبِي", dimmed: true)
                        ArticleParagraph(verbatim: "Similar statements from Abū Ḥanīfah, Mālik, and Aḥmad are gathered by al-Albānī in the introduction to Ṣifat Ṣalāt an-Nabī. So follow a madhhab or a scholar as a way of reaching the Sunnah, and let the Sunnah, not the man, be the final word.")

                        ArticleParagraph(articleMarkdown: "**How do I avoid bidʿah?**")
                        ArticleParagraph(verbatim: "Learn the Sunnah, for a person avoids what he can recognise. Take the Quran and the authentic hadith as the reference in every dispute:")
                        ScriptureQuote(quran: "4:59", words: 10...23)
                        ArticleParagraph(verbatim: "Ask of every act of worship one question: did the Prophet (peace be upon him) and his Companions do it, when they could have? If they did not, leave it. Remember that the religion was completed in the Prophet’s lifetime, as the verse quoted at the top of this page says, so nothing that came later can be part of it. Hold to the counsel of Sunan Abī Dāwūd 4607 quoted above, to beware of newly invented matters, and keep to one path:")
                        ScriptureQuote(quran: "6:153", words: 0...11)
                        ArticleParagraph(verbatim: "Keep the company of people of the Sunnah, take knowledge from scholars known for it, and ask Allah every day in al-Fātiḥah for the straight path of those He favoured, not the path of those who went astray.")

                        ArticleParagraph(articleMarkdown: "**Is Ṣalāh in a new mosque, or using a printed calendar for prayer times, bidʿah?**")
                        ArticleParagraph(verbatim: "No. Both are means, and a means takes the ruling of what it serves, as Ibn al-Qayyim explains in Iʿlām al-Muwaqqiʿīn. ʿUmar and ʿUthmān extended and rebuilt the Prophet’s own mosque, changing its pillars and roof (Ṣaḥīḥ al-Bukhārī 446), and no Companion called that a bidʿah, because the prayer inside it was unchanged. A calendar calculates the times that the Sharīʿah fixed by the sun; the Companions measured them by shadows, and calculation is a more precise tool for the same legislated times. Bidʿah would be to move the prayer to a time or a form the Sharīʿah did not set, not to use a better way of knowing the time it did set.")
                        ScriptureQuote(hadith: "bukhari:446", cite: "Ṣaḥīḥ al-Bukhārī 446", arabic: 26...87, english: 0...95)

                        ArticleParagraph(articleMarkdown: "**How should I speak to someone who does a bidʿah?**")
                        ArticleParagraph(verbatim: "With knowledge, gentleness, and proof, remembering that most people do it out of love for Allah and His Messenger and simply have not been taught. Allah commanded:")
                        ScriptureQuote(quran: "16:125", words: 0...10)
                        ArticleParagraph(verbatim: "Ibn Masʿūd rebuked the people of the circles firmly, but he first heard them out, and they were Muslims who intended good. Firmness against the innovation and kindness toward the person go together; harshness that drives a person away from the Sunnah defeats its own purpose.")
                        #if os(iOS)
                        ArticleFigureCard("bidahSix")
                        #endif
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Are cars, phones, microphones, and printed Muṣḥafs bidʿah?**")
                        ArticleParagraph(verbatim: "No. Bidʿah is in the religion, in what is done to draw near to Allah. Worldly means are judged by a different rule. When the Prophet (peace be upon him) gave the people of Madinah an opinion about pollinating their date palms and the crop failed, he said:")
                        ScriptureQuote(hadith: "muslim:2363", cite: "Ṣaḥīḥ Muslim 2363", arabic: 72...75, english: 54...67)
                        ArticleParagraph(articleMarkdown: "Ibn Taymiyyah (may Allah have mercy on him) set out the rule in Majmūʿ al-Fatāwā: in acts of worship the default is restriction, so nothing is legislated except what Allah legislated, while in customs and worldly dealings the default is permission, so nothing is forbidden except what Allah forbade. A microphone carries the adhān; it does not add to it. A printed Muṣḥaf carries the Quran; it does not add to it. The test of bidʿah is whether the **act of worship** itself has been changed, not whether the tools around it are new.")

                        ArticleParagraph(articleMarkdown: "**What about “whoever starts a good sunnah”?**")
                        ArticleParagraph(verbatim: "The full hadith, with its context, is the answer. Some poor Bedouins came to the Prophet (peace be upon him); he urged the people to give charity and they were slow, until a man of the Anṣār brought a purse of silver, then another, then the rest followed and his face lit up. Then he said:")
                        ScriptureQuote(hadith: "muslim:1017e", cite: "Ṣaḥīḥ Muslim 1017", arabic: 93...134, english: 0...73)
                        ArticleParagraph(articleMarkdown: "The “good practice” was charity, which Allah had already legislated; the man was the first to act, and the others followed. So **sanna** here means to be the first to do, or to revive, a legislated deed. Three points confirm it. The hadith says “in Islam,” and an innovation is not from Islam. The same hadith speaks of an “evil practice,” so the Prophet (peace be upon him) is not authorising whatever people call good; the Sharīʿah is what decides which is which. And the same Prophet said “every innovation is misguidance” in the same religion; his words do not contradict each other, so the one is understood in the light of the other. Ibn al-ʿUthaymīn (may Allah have mercy on him) explains the hadith this way in al-Ibdāʿ fī Kamāl ash-Sharʿ.")
                        #if os(iOS)
                        ArticleFigureCard("bidahSix")
                        #endif
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Worship is what Allah legislated. Anything added to it, however sincere, is a claim that the religion was incomplete, and the Prophet said every such addition is misguidance. The safe road is the one he and his Companions walked.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Bidʿah (بِدعَة)**: from the root ب-د-ع, **badaʿa**, to originate a thing with no prior example. From the same root Allah is named **al-Badīʿ (البَدِيع)**, who brought the heavens and the earth into being with no model before Him:")
                        ScriptureQuote(quran: "2:117", words: 0...2)

                        ArticleParagraph(verbatim: "The Quran uses the same root for the Prophet (peace be upon him) only to deny it of him: he was not a novelty among the messengers, and he followed revelation alone:")
                        ScriptureQuote(quran: "46:9", words: 0...18)

                        ArticleParagraph(verbatim: "So the very word carries the idea: originating in the religion belongs to Allah, and the Messenger himself only followed. The religious definition of bidʿah is the one given in the section above.")

                        ArticleParagraph(articleMarkdown: "**Sunnah (سُنَّة)**: from **sanna**, to lay down a way, and the **sunnah** of a people is their trodden path. In the Sharīʿah it is the way of the Prophet (peace be upon him): his sayings, actions, and approvals. It is revelation, not opinion:")
                        ScriptureQuote(quran: "53:3-4")

                        ArticleParagraph(articleMarkdown: "When the Salaf said “Sunnah” as the opposite of “bidʿah,” they meant the whole way of the Prophet and his Companions in belief and worship, which is why the people of that way are called **Ahl as-Sunnah**.")

                        ArticleParagraph(articleMarkdown: "**Muḥdath (مُحدَث)** and **aḥdatha (أَحدَثَ)**: from **Ḥadatha**, to come into being anew. A **muḥdath** is a newly brought thing, and **aḥdatha** is to introduce it. This is the very verb of the hadith quoted above, “whoever introduces (aḥdatha) into this matter of ours what is not from it, it is rejected” (Ṣaḥīḥ al-Bukhārī 2697, Ṣaḥīḥ Muslim 1718), and the Prophet (peace be upon him) called the worst of matters their **muḥdathāt**, their newly invented things.")

                        ArticleParagraph(articleMarkdown: "**Bidʿah lughawiyyah (بِدعَة لُغَوِيَّة)** and **bidʿah sharʿiyyah (بِدعَة شَرعِيَّة)**: the linguistic and the religious senses of the word. Linguistically, anything not seen before is a bidʿah, even a revived Sunnah; religiously, only what has no basis in the Sharīʿah is a bidʿah. This distinction is the key to two famous statements. The first is ʿUmar’s “what an excellent bidʿah this is” about Tarāwīḥ (Ṣaḥīḥ al-Bukhārī 2010), explained in its own section above. The second is the saying of Imām ash-Shāfiʿī (may Allah have mercy on him) that innovation is of two kinds, praiseworthy and blameworthy, set out with its explanation in the section “Ash-Shāfiʿī and the Two Kinds of Bidʿah” above: every religious bidʿah is misguidance, and what agrees with the Sunnah is not a religious bidʿah at all.")

                        ArticleParagraph(articleMarkdown: "**Bidʿah mukaffirah (بِدعَة مُكَفِّرَة)** and **bidʿah mufassiqah (بِدعَة مُفَسِّقَة)**: an innovation whose content is itself disbelief, such as denying that Allah knew and decreed all things before they happen, and an innovation that is a sin short of disbelief, such as an invented form of dhikr. When the first deniers of the Decree appeared, Ibn ʿUmar (may Allah be pleased with them both) said:")
                        ScriptureQuote(hadith: "muslim:8a", cite: "Ṣaḥīḥ Muslim 8a", arabic: 132...162, english: 132...223)

                        ArticleParagraph(verbatim: "Judging an innovation to be kufr is one thing; judging a particular person to have left Islam is another, and the second requires that the proof reach him and that no excuse of ignorance, misinterpretation, or compulsion stand in the way. Ahl as-Sunnah are careful here, as the questions above explain.")

                        ArticleParagraph(articleMarkdown: "**Bidʿah Ḥaqīqiyyah (بِدعَة حَقِيقِيَّة)** and **bidʿah iḍāfiyyah (بِدعَة إِضَافِيَّة)**: ash-Shāṭibī’s division in al-Iʿtiṣām. The **real** innovation has no basis in the Sharīʿah at all, like the monasticism of the Christians:")
                        ScriptureQuote(quran: "57:27", words: 18...30)

                        ArticleParagraph(articleMarkdown: "The **relative** innovation is legislated in its origin but invented in its manner, time, number, or place: dhikr is legislated, but dhikr chanted in unison at a fixed count on a fixed night is not. Most innovations in the Muslim world are of this second kind, and ash-Shāṭibī explains that they are still innovations, because the added specification is itself a claim about the religion that the Lawgiver never made.")

                        ArticleParagraph(articleMarkdown: "**Maṣlaḥah mursalah (مَصلَحَة مُرسَلَة)**: an unrestricted benefit, a means that the texts neither commanded nor forbade in particular, adopted to protect what the Sharīʿah does demand. Ash-Shāṭibī separates it from bidʿah in al-Iʿtiṣām: it belongs to means, not to worship, and it serves an established objective. The clearest example is the gathering of the written Quran into one Muṣḥaf under Abū Bakr and ʿUthmān, explained in the questions above. Another is that when the people became many, ʿUthmān (may Allah be pleased with him) added a call before the Friday prayer:")
                        ScriptureQuote(hadith: "bukhari:912", cite: "Ṣaḥīḥ al-Bukhārī 912", arabic: 14...53, english: 0...45)

                        ArticleParagraph(verbatim: "That was the act of a rightly guided caliph whose Sunnah we were commanded to hold to, done as a means of gathering people for a legislated prayer. It is not a licence to invent worship.")

                        ArticleParagraph(articleMarkdown: "**Sunnah Ḥasanah (سُنَّة حَسَنَة)**: a good practice, from the hadith “whoever starts in Islam a good practice” (Ṣaḥīḥ Muslim 1017). Its context settles its meaning: a Companion of the Anṣār was the first to bring a purse of silver in charity after the Prophet (peace be upon him) had urged the people, and the rest followed him. So the good practice was the reviving of a legislated act, charity, not the invention of a new one. The hadith is quoted and explained in the questions above.")

                        ArticleParagraph(articleMarkdown: "**Ahl al-Bidʿah (أَهل البِدعَة)**: the people of innovation, those whose way in belief or worship departs from the way of the Prophet and his Companions, in contrast to Ahl as-Sunnah wa-l-Jamāʿah. The Salaf used the term for groups like the Khawārij, the Qadariyyah, and the Murjiʾah, while still distinguishing between a caller to innovation and an ordinary Muslim who fell into something without knowing.")

                        ArticleParagraph(articleMarkdown: "**The three praised generations (القُرُون المُفَضَّلَة)**: the Companions, the Tābiʿūn, and those who followed them. The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:2652", cite: "Ṣaḥīḥ al-Bukhārī 2652", arabic: 29...37, english: 4...23)
                        ScriptureQuote(quran: "9:100", words: 0...12)

                        ArticleParagraph(verbatim: "Their practice is the measure of the Sunnah, and their leaving of a thing, when they could have done it, is itself a proof that leaving it is the Sunnah. This is the principle Ibn Taymiyyah built on in Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm.")

                        ArticleParagraph(articleMarkdown: "**Ittibāʿ (اتِّبَاع)**: following, from **tabiʿa**, to walk behind. It is the opposite of **ibtidāʾ**, innovating. Allah commanded:")
                        ScriptureQuote(quran: "7:3", words: 0...10)

                        ArticleParagraph(articleMarkdown: "**Istiḥsān (استِحسَان)**: deeming a thing good. Among the jurists it is a technical term for preferring one ruling over an apparent analogy because of a stronger proof, and its scope is disputed. In the mouth of the innovator it means “I see this as good,” the very word Imām Mālik answered in the section “Why it is so serious” above. Ash-Shāfiʿī (may Allah have mercy on him) said, as al-Ghazālī reports in al-Mustaṣfā:")
                        ScriptureQuote(text: "“Whoever deems a thing good has legislated” (al-Ghazālī, al-Mustaṣfā, p. 171, quoting ash-Shāfiʿī; in his own ar-Risālah, para. 1464, ash-Shāfiʿī says “istiḥsān is nothing but following one's liking”).", arabic: "مَنِ استَحسَنَ فَقَد شَرَّعَ", dimmed: true)
                        ArticleParagraph(verbatim: "In worship, what is good is what Allah and His Messenger called good, and nothing else.")
                    }
                }

                ArticleSourcesSection(article: "BidahView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Bid‘ah")
        .englishArticle().selectableArticleList(article: "BidahView")
    }
}

struct MawlidView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: the Prophet, his Companions, the Successors, and the four imāms never celebrated his birthday. The mawlid appeared centuries later, so it is an innovation, and love for the Prophet is shown by following him.")
                }

                Section(header: ArticleHeader("WHAT IS THE MAWLID?")) {
                    ArticleParagraph(articleMarkdown: "The **Mawlid (المَولِد)** is the celebration of the Prophet’s birthday (peace be upon him), usually on the twelfth of Rabīʿ al-Awwal (رَبِيع الأَوَّل, the third month of the Hijrī year), with gatherings, poems in his praise, food, and sometimes standing when his birth is mentioned.")

                    ArticleParagraph(verbatim: "Loving him is an obligation and a condition of faith:")
                    ScriptureQuote(hadith: "bukhari:15", cite: "Ṣaḥīḥ al-Bukhārī 15, Ṣaḥīḥ Muslim 44a", arabic: 40...51, english: 4...22)

                    ArticleParagraph(verbatim: "The question is not whether to love him, but whether this celebration is part of the religion he brought.")
                }

                Section(header: ArticleHeader("THE HISTORY")) {
                    ArticleParagraph(articleMarkdown: "For more than three hundred years after the Prophet’s passing, no Muslim celebrated his birthday: not the Companions who loved him most, not the Tābiʿūn, not Abū Ḥanīfah, Mālik, ash-Shāfiʿī, or Aḥmad. The first to hold it were the **Fatimids (the ʿUbaydī Ismāʿīlī Shīʿah)** who ruled Egypt in the fourth century AH; the historian al-Maqrīzī lists the mawlid of the Prophet among the festivals they instituted alongside mawlids for ʿAlī, Fāṭimah, and their own ruler (al-Khiṭaṭ 1/490). It reached the Sunnī world when the ruler of Irbil, al-Muẓaffar (d. 630 AH), began holding lavish yearly public celebrations early in the seventh century AH, which Ibn Kathīr describes in al-Bidāyah wa-n-Nihāyah (13/137).")
                    ArticleTimelineCard([
                        ArticleMoment("After his passing", "No Muslim celebrated his birthday", "For more than three hundred years: not the Companions, not the Tābiʿūn, not Abū Ḥanīfah, Mālik, ash-Shāfiʿī, or Aḥmad."),
                        ArticleMoment("Fourth century AH", "The Fatimids were the first to hold it", "The ʿUbaydī Ismāʿīlī Shīʿah who ruled Egypt. Al-Maqrīzī lists it among the festivals they instituted."),
                        ArticleMoment("Early seventh century AH", "It reached the Sunnī world", "Al-Muẓaffar, the ruler of Irbil (d. 630 AH), began holding lavish yearly public celebrations."),
                    ], title: "How the Mawlid began")

                    ArticleParagraph(verbatim: "The Mālikī jurist Tāj ad-Dīn al-Fākihānī (d. 734 AH) wrote a treatise on it and said:")
                    ScriptureQuote(text: "“I know of no basis for this mawlid in the Book or the Sunnah, and its practice is not reported from any of the scholars of the nation who are the examples in the religion” (al-Fākihānī, al-Mawrid fī ʿAmal al-Mawlid, pp. 8–9).", arabic: "لَا أَعلَمُ لِهَذَا المَولِدِ أَصلًا فِي كِتَابٍ وَلَا سُنَّةٍ، وَلَا يُنقَلُ عَمَلُهُ عَن أَحَدٍ مِن عُلَمَاءِ الأُمَّةِ الَّذِينَ هُمُ القُدوَةُ فِي الدِّينِ", dimmed: true)

                    ArticleParagraph(verbatim: "Shaykh al-Islam Ibn Taymiyyah made the decisive point: the Salaf had every reason and every ability to celebrate it, and did not, so leaving it must be the Sunnah (Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm 2/123).")
                    ArticleChainDiagram([
                        ArticleChainLink("The Salaf had every reason and every ability", "to celebrate his birthday"),
                        ArticleChainLink("They did not", "For more than three hundred years no Muslim did"),
                        ArticleChainLink("So leaving it is the Sunnah", "Ibn Taymiyyah, Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm 2/123"),
                    ], caption: "Ibn Taymiyyah’s decisive point")
                    #if os(iOS)
                    ArticleFigureCard("mawlidYears")
                    #endif
                }

                Section(header: ArticleHeader("THE EVIDENCE")) {
                    ArticleParagraph(verbatim: "An act of worship needs a proof; the mawlid has none. And the Prophet (peace be upon him) closed the door to it in advance:")
                    ScriptureQuote(hadith: "bukhari:2697", cite: "Ṣaḥīḥ al-Bukhārī 2697, Ṣaḥīḥ Muslim 1718", arabic: 29...38, english: 4...22)

                    ScriptureQuote(hadith: "muslim:867a", cite: "Ṣaḥīḥ Muslim 867", arabic: 73...78, english: 102...114)

                    ArticleParagraph(verbatim: "The date itself is not even certain. What is established is the day of the week: Monday. And the Prophet (peace be upon him) told us what to do about it, and it was not a festival:")
                    ScriptureQuote(hadith: "muslim:1162e", cite: "Ṣaḥīḥ Muslim 1162", arabic: 41...45, english: 0...14)

                    ArticleParagraph(verbatim: "So the Sunnah of honouring his birth is to fast on Mondays, every week of the year. Whoever wants to mark his birth has been shown how.")
                    ArticleVersus(ArticleVersus.Side("The Mawlid", caption: "A celebration on a date that is **not even certain**."),
                                  ArticleVersus.Side("The Sunnah", caption: "**Fasting on Mondays**, every week of the year. Monday is the day that is established."), quranic: false, correct: .right)

                    ArticleParagraph(verbatim: "The Muslims have two festivals only. When the Prophet (peace be upon him) came to Madinah and found the people celebrating two days from before Islam, he said:")
                    ScriptureQuote(hadith: "abudawud:1134", cite: "Sunan Abī Dāwūd 1134; graded Ṣaḥīḥ by al-Albānī", arabic: 45...55, english: 50...71)
                    #if os(iOS)
                    ArticleFigureCard("mawlidMonday")
                    #endif
                }

                Section(header: ArticleHeader("HOW TO LOVE HIM")) {
                    ArticleParagraph(verbatim: "Allah told the one who claims to love Him how that love is proven, and the same measure applies to loving His Messenger:")
                    ScriptureQuote(quran: "3:31", words: 0...10)

                    ArticleParagraph(verbatim: "The Companions loved him more than anyone ever will, and they showed it by following him, learning his Sunnah, spreading his religion, and sending blessings upon him. Whoever does that every day has honoured his birth more than any gathering could. And the Prophet (peace be upon him) warned against the very exaggeration in praising him that the mawlid poems tend toward:")
                    ScriptureQuote(hadith: "bukhari:3445", cite: "Ṣaḥīḥ al-Bukhārī 3445", arabic: 36...49, english: 6...35)
                    ArticleChecklist([
                        "**Following** him",
                        "**Learning** his Sunnah",
                        "**Spreading** his religion",
                        "**Sending blessings** upon him",
                    ], title: "How the Companions showed their love")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Is the Mawlid not simply love of the Prophet?**")
                        ArticleParagraph(verbatim: "Love of him is obligatory, and the measure of love is following, as the verse quoted above says: if you love Allah, follow the Messenger. The Prophet (peace be upon him) made his love the first of the three things that give faith its sweetness:")
                        ScriptureQuote(hadith: "bukhari:16", cite: "Ṣaḥīḥ al-Bukhārī 16", arabic: 26...59, text: "“Whoever possesses the following three qualities will have the sweetness (delight) of faith: The one to whom Allah and His Apostle becomes dearer than anything else. Who loves a person and he loves him only for Allah's sake. Who hates to revert to Atheism (disbelief) as he hates to be thrown into the fire”")
                        ArticleParagraph(verbatim: "Nobody loved him more than the Companions, who gave their wealth and blood for him and wept at his mention, and not one of them held a birthday for him in the decades they lived after his death. Their love went into obedience, learning, and spreading his religion. Ibn Taymiyyah was fair here: he wrote in Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm that some who hold the Mawlid may be rewarded for their good intention and their veneration of the Messenger, but not for the innovation itself, and that the Salaf, who loved him more, did not do it though they could have. So the question is not whether you love him, but whether you love him in the way he asked to be loved.")

                        ArticleParagraph(articleMarkdown: "**Did the Prophet not mark his birthday by fasting on Monday?**")
                        ArticleParagraph(verbatim: "Yes, and that is the whole point: he marked it weekly, by fasting, as quoted above (Ṣaḥīḥ Muslim 1162). That is the Sunnah for the day of his birth, and it is available every week. The Mawlid replaces it with a yearly festival on which no fast is prescribed; it takes the day he honoured with worship and honours it with a feast he never held.")

                        ArticleParagraph(articleMarkdown: "**Did some scholars, like as-Suyūṭī and Ibn Ḥajar, not permit it?**")
                        ArticleParagraph(verbatim: "Yes, and honesty requires saying so. As-Suyūṭī wrote a treatise, Ḥusn al-Maqṣid fī ʿAmal al-Mawlid, in which he counted it a good innovation if it is free of evils, and he quoted a verdict of Ibn Ḥajar to the same effect, reasoned from the Prophet’s fasting of ʿĀshūrāʾ in gratitude for the saving of Mūsā. Ahl as-Sunnah answer with respect for both men and with the proofs. There is no good innovation in worship, by the Prophet’s own words and by Ibn ʿUmar’s. The three best generations, who had every reason to do it, did not. Imām Mālik’s words quoted on the Bidʿah page apply exactly: what was not religion on the day the religion was completed is not religion today. The analogy with ʿĀshūrāʾ fails, because the ʿĀshūrāʾ fast is itself an act the Prophet legislated, while gratitude for his birth was expressed by him in the Monday fast, and we cannot legislate a second expression he did not. And this is not a new position: it is the verdict of al-Fākihānī quoted above, of Ibn al-Ḥajj in al-Madkhal, of ash-Shāṭibī, and of Ibn Taymiyyah, and in our era of Ibn Bāz, al-Albānī, and Ibn al-ʿUthaymīn (may Allah have mercy on them all).")

                        ArticleParagraph(articleMarkdown: "**Is the date of his birth even known?**")
                        ArticleParagraph(verbatim: "It is not. Ibn Kathīr gathers the reports in al-Bidāyah wa-n-Nihāyah: the second of Rabīʿ al-Awwal, the eighth, the tenth, the twelfth, and other dates were all said, while the year of the Elephant is the established view. What the most widespread report does place on the twelfth of Rabīʿ al-Awwal is his death, in the eleventh year after the Hijrah. So the Mawlid gathers people in celebration on a date that is uncertain for his birth and widely reported for his passing.")

                        ArticleParagraph(articleMarkdown: "**Is attending a Mawlid Ḥarām, and is it shirk?**")
                        ArticleParagraph(verbatim: "Attending it as a religious celebration is taking part in an innovation, and that is forbidden, though it is not shirk in itself. It becomes shirk in what is often said and sung there: when the Prophet (peace be upon him) is called upon, asked for refuge, help, or forgiveness, as in the line of the Burdah (البُردَة, the Mantle Ode of al-Būṣīrī, d. around 695 AH) quoted in the key terms. Allah forbade invoking anyone alongside Him in the verse quoted there, and He said:")
                        ScriptureQuote(quran: "10:106")
                        ArticleParagraph(verbatim: "So there are degrees: a sīrah (سِيرَة, from س-ي-ر, to travel a road: the account of the Prophet’s life) lesson held on that day with no rites is a lesser matter than a gathering built around the date, and both are far from the poems that call upon him. The Muslim avoids all of it and keeps the Prophet’s honour where he placed it.")

                        ArticleParagraph(articleMarkdown: "**Is it a bidʿah to study the sīrah, or to recite poetry praising him?**")
                        ArticleParagraph(verbatim: "No. Both are good at any time of the year, and both were done in his presence. Ḥassān ibn Thābit recited poetry in the Prophet’s mosque, and when ʿUmar looked at him with disapproval, Ḥassān said:")
                        ScriptureQuote(hadith: "bukhari:3212", cite: "Ṣaḥīḥ al-Bukhārī 3212, Ṣaḥīḥ Muslim 2485", arabic: 21...55, english: 19...83)
                        ArticleParagraph(verbatim: "The bidʿah is not the sīrah and not the poetry; it is the yearly festival, its fixed date, and its rites, and the exaggeration in the poems that turns praise into invocation.")

                        ArticleParagraph(articleMarkdown: "**Do we have festivals?**")
                        ArticleParagraph(verbatim: "Two, given by Allah in place of the festivals of the days of ignorance, as the hadith of Sunan Abī Dāwūd 1134 above says. When Abū Bakr objected to two girls singing in the Prophet’s house on the day of ʿĪd, the Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:952", cite: "Ṣaḥīḥ al-Bukhārī 952", arabic: 65...73, english: 56...70)
                        ArticleParagraph(verbatim: "A festival is a mark of a people’s religion, and ours were fixed by revelation. Adding a third, whatever it is named after, is adding to the religion.")

                        ArticleParagraph(articleMarkdown: "**What about the dream of Abū Lahab being relieved for freeing Thuwaybah?**")
                        ArticleParagraph(verbatim: "Some cite a report in Ṣaḥīḥ al-Bukhārī: ʿUrwah said that Thuwaybah was a slave of Abū Lahab whom he freed, and she suckled the Prophet (peace be upon him); after Abū Lahab died, one of his family saw him in a dream in a wretched state, and he said:")
                        ScriptureQuote(hadith: "bukhari:5101", cite: "Ṣaḥīḥ al-Bukhārī 5101", arabic: 143...152, english: 182...218)
                        ArticleParagraph(verbatim: "Ibn Ḥajar notes in Fatḥ al-Bārī that this is a mursal report from ʿUrwah, and in any case it is a dream about a disbeliever, and a dream is not a proof of legislation. Allah says of the deeds of those who died in disbelief:")
                        ScriptureQuote(quran: "25:23")
                        ArticleParagraph(verbatim: "And even taken at face value, the report says nothing about a birthday or a yearly festival; Ibn Saʿd records that Abū Lahab freed Thuwaybah long after, following the Hijrah (aṭ-Ṭabaqāt 1/108, noted by Ibn Ḥajar in Fatḥ al-Bārī 9/145), and the first generations never drew that from it.")

                        ArticleParagraph(articleMarkdown: "**Is it not just a gathering with food and the sīrah, not worship?**")
                        ArticleParagraph(verbatim: "If it were purely a custom, no one would tie it to that date, count it a religious occasion, hope for reward in it, or call the one who leaves it deficient in love. Those are the marks of worship, and worship needs a proof. Ibn Taymiyyah notes in Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm that taking the Prophet’s birthday as a festival also resembles the Christians in what they made of the birth of ʿĪsā (peace be upon him), and he explains there that a recurring gathering fixed to a date is an ʿīd (عِيد, from ع-و-د, to return, because it comes back every year) in the Sharīʿah whatever it is called. Food and sīrah are good on any day; it is the appointment that makes the innovation.")

                        ArticleParagraph(articleMarkdown: "**What if my family or community holds it?**")
                        ArticleParagraph(verbatim: "Keep your ties and your kindness, and keep away from the rites. Allah commanded the child of parents who even call to shirk:")
                        ScriptureQuote(quran: "31:15", words: 13...16)
                        ArticleParagraph(verbatim: "Do not attend the gathering as a religious celebration and do not join its chants or its standing; but visit, help, and explain gently when the door opens. Show them the Sunnah in your own practice: fast on Mondays, send blessings upon him often, and study his life with them at other times, so that they see that leaving the Mawlid is not leaving his love.")

                        ArticleParagraph(articleMarkdown: "**How do we honour him correctly?**")
                        ArticleParagraph(verbatim: "By the four things Allah and His Messenger prescribed. Loving him above all people, as in the hadith quoted at the top of this page (Ṣaḥīḥ al-Bukhārī 15). Following him, as the verse quoted above commands (Quran 3:31). Sending blessings upon him, as Allah commanded in the verse quoted in the key terms (Quran 33:56), which carries a reward he described himself:")
                        ScriptureQuote(hadith: "muslim:384", cite: "Ṣaḥīḥ Muslim 384", arabic: 54...62, english: 16...28)
                        ArticleParagraph(verbatim: "And defending and spreading his Sunnah, so that people worship Allah as he taught. Whoever keeps these four has given him his right in the way he himself prescribed, and has stayed on the road his Companions walked.")
                        #if os(iOS)
                        ArticleFigureCard("newWorshipAsk")
                        #endif
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Is the Mawlid not simply love of the Prophet?**")
                        ArticleParagraph(verbatim: "Love of him is obligatory, and the measure of love is following, as the verse quoted above says: if you love Allah, follow the Messenger. The Prophet (peace be upon him) made his love the first of the three things that give faith its sweetness:")
                        ScriptureQuote(hadith: "bukhari:16", cite: "Ṣaḥīḥ al-Bukhārī 16", arabic: 26...59, text: "“Whoever possesses the following three qualities will have the sweetness (delight) of faith: The one to whom Allah and His Apostle becomes dearer than anything else. Who loves a person and he loves him only for Allah's sake. Who hates to revert to Atheism (disbelief) as he hates to be thrown into the fire”")
                        ArticleParagraph(verbatim: "Nobody loved him more than the Companions, who gave their wealth and blood for him and wept at his mention, and not one of them held a birthday for him in the decades they lived after his death. Their love went into obedience, learning, and spreading his religion. Ibn Taymiyyah was fair here: he wrote in Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm that some who hold the Mawlid may be rewarded for their good intention and their veneration of the Messenger, but not for the innovation itself, and that the Salaf, who loved him more, did not do it though they could have. So the question is not whether you love him, but whether you love him in the way he asked to be loved.")

                        ArticleParagraph(articleMarkdown: "**Did some scholars, like as-Suyūṭī and Ibn Ḥajar, not permit it?**")
                        ArticleParagraph(verbatim: "Yes, and honesty requires saying so. As-Suyūṭī wrote a treatise, Ḥusn al-Maqṣid fī ʿAmal al-Mawlid, in which he counted it a good innovation if it is free of evils, and he quoted a verdict of Ibn Ḥajar to the same effect, reasoned from the Prophet’s fasting of ʿĀshūrāʾ in gratitude for the saving of Mūsā. Ahl as-Sunnah answer with respect for both men and with the proofs. There is no good innovation in worship, by the Prophet’s own words and by Ibn ʿUmar’s. The three best generations, who had every reason to do it, did not. Imām Mālik’s words quoted on the Bidʿah page apply exactly: what was not religion on the day the religion was completed is not religion today. The analogy with ʿĀshūrāʾ fails, because the ʿĀshūrāʾ fast is itself an act the Prophet legislated, while gratitude for his birth was expressed by him in the Monday fast, and we cannot legislate a second expression he did not. And this is not a new position: it is the verdict of al-Fākihānī quoted above, of Ibn al-Ḥajj in al-Madkhal, of ash-Shāṭibī, and of Ibn Taymiyyah, and in our era of Ibn Bāz, al-Albānī, and Ibn al-ʿUthaymīn (may Allah have mercy on them all).")
                        #if os(iOS)
                        ArticleFigureCard("newWorshipAsk")
                        #endif
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Not one of the first three generations celebrated the mawlid; it came from the Fatimids centuries later. Love of the Prophet is proven by following him, and he himself showed how to mark the day of his birth: by fasting on Mondays.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Mawlid (مَولِد)**: from **walada**, to give birth. The **mawlid** is the time or place of a birth, so the Prophet’s mawlid is simply his birth-day; the plural is **mawālid (مَوَالِد)**. The word later came to mean the celebration held for it, and the poems and gatherings of that celebration.")

                        ArticleParagraph(articleMarkdown: "**Rabīʿ al-Awwal (رَبِيع الأَوَّل)**: the third month of the Hijrī year, named in the old Arabian calendar for the first spring. The Prophet (peace be upon him) was born in it, arrived at Madinah in it after the Hijrah, and died in it in the eleventh year after the Hijrah.")

                        ArticleParagraph(articleMarkdown: "**Sīrah (سِيرَة)**: from **sāra**, to travel, so a person’s sīrah is the course of his life. The Prophet’s sīrah is his biography, preserved by Ibn Isḥāq (d. 150 AH) as edited by Ibn Hishām, and studied by later imāms such as Ibn Kathīr in al-Bidāyah wa-n-Nihāyah and Ibn al-Qayyim in Zād al-Maʿād. Studying it is worship at any time of the year, because Allah made him the pattern to follow:")
                        ScriptureQuote(quran: "33:21")

                        ArticleParagraph(articleMarkdown: "**The Fatimids (الفَاطِمِيُّون)**, called by the scholars **the ʿUbaydiyyūn (العُبَيدِيُّون)** after their founder ʿUbaydullāh: Ismāʿīlī Shīʿah rulers of Egypt from 358 to 567 AH, and the first to institute the Mawlid, as The History below sets out from al-Maqrīzī. They claimed descent from Fāṭimah (may Allah be pleased with her), but the scholars of lineage denied it; in 402 AH the leading scholars and genealogists in Baghdād, including the ʿAlawī sharīfs ar-Raḍi and al-Murtaḍā, signed a written declaration that the claim was false, as Ibn Kathīr records in al-Bidāyah wa-n-Nihāyah under the events of that year. So the yearly birthday celebration began neither among the Companions nor among the imāms, but in a state whose rulers made festivals of their own, the caliph’s own birthday among them.")

                        ArticleParagraph(articleMarkdown: "**Irbil and al-Muẓaffar (إِربِل)**: Irbil is a town in the north of Iraq. Its ruler, al-Malik al-Muẓaffar Kokburi ibn Zayn ad-Dīn ʿAlī (d. 630 AH), brother-in-law of Ṣalāh ad-Dīn, was the first Sunnī ruler known to hold a public Mawlid, with lavish feasts and gifts, as The History below records from Ibn Kathīr and as Ibn Khallikān, who was born in Irbil, describes at length in Wafayāt al-Aʿyān. The scholar Ibn Diḥyah composed a book for him on the Prophet’s birth, at-Tanwīr fī Mawlid as-Sirāj al-Munīr, and was rewarded with a thousand dinars, as Ibn Khallikān records. So the celebration entered the Sunnī world in the seventh century, by the choice of a king, six hundred years after the Prophet (peace be upon him).")

                        ArticleParagraph(articleMarkdown: "**Madīḥ (مَدِيح)** and **qaṣīdah (قَصِيدَة)**: praise, and the ode in which it is sung. Praising the Prophet (peace be upon him) truthfully is permissible and was done in his presence by Ḥassān ibn Thābit (may Allah be pleased with him). The bound is the hadith quoted above forbidding the exaggeration the Christians fell into with the son of Maryam, and the Mawlid odes very often cross it.")

                        ArticleParagraph(articleMarkdown: "**The Burdah (البُردَة)**: the most famous Mawlid ode, by al-Būṣīrī (d. around 695 AH). It contains beautiful lines and it contains this: “O noblest of creation, I have none to seek refuge with but you at the coming of the all-encompassing calamity.” To seek refuge in a created being from the calamities of the Day of Judgement is a request that belongs to Allah alone, and the Quran forbids it in the plainest words:")
                        ScriptureQuote(quran: "72:18")

                        ArticleParagraph(articleMarkdown: "**Qiyām (قِيَام)**: standing up when the moment of his birth is mentioned in the recitation of the Mawlid, often with a chant of greeting, as if he were entering the room. There is no basis for it in the Sunnah or in the practice of the Companions. Ibn al-Ḥajj (d. 737 AH), who wrote at length against the Mawlid in al-Madkhal, criticised the singing, the instruments, and the mixing of men and women in the gatherings of his time as evils added to the innovation.")

                        ArticleParagraph(articleMarkdown: "**Ṣalawāt (صَلَوَات)**: sending blessings upon him, the honouring that Allah Himself legislated, for all times and places:")
                        ScriptureQuote(quran: "33:56")

                        ArticleParagraph(articleMarkdown: "**“Bidʿah Ḥasanah” (بِدعَة حَسَنَة)**: a “good innovation,” the justification usually given for the Mawlid: that it is new, but good. Ahl as-Sunnah answer that there is no good innovation in worship, because the Prophet (peace be upon him) said every innovation is misguidance, and Ibn ʿUmar said the same even if the people see it as good (al-Lālakāʾī 126, quoted on the Bidʿah page). The full discussion is on that page.")

                        ArticleParagraph(articleMarkdown: "**ʿĪd (عِيد)**: a festival, from **ʿāda**, to return, because it returns every year. Ibn Taymiyyah explains in Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm that an ʿīd in the Sharīʿah is any recurring gathering fixed to a time, and that festivals are part of the religion, so no one may add one. That is why a yearly celebration tied to the twelfth of Rabīʿ al-Awwal is a religious matter even when it is called a custom.")

                        ArticleParagraph(articleMarkdown: "**Monday fasting (صَوم الاثنَين)**: the one act the Prophet (peace be upon him) connected to his birth, weekly and by fasting, in the hadith quoted above (Ṣaḥīḥ Muslim 1162). It is the Sunnah of honouring his birth, and it is what the Companions did.")
                    }
                }

                ArticleSourcesSection(article: "MawlidView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("The Mawlid")
        .englishArticle().selectableArticleList(article: "MawlidView")
    }
}

// MARK: - The Evil Eye

/// The evil eye as Ahl as-Sunnah hold it (Abu, 2026-11-14: "Add evil eye pillars Salafi Sunni what it is
/// what it isn't"): real by the Quran and the Sunnah, a cause that harms only by Allah's decree, and
/// neither a superstition nor something a bead, a hand, or a thread turns away. The practical side
/// (what to say, the daily refuges, the washing) is the How-to guide `EvilEyeGuideView`, which this
/// page opens instead of repeating.
struct EvilEyeView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "EvilEyeView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("The Evil Eye")
        .englishArticle().selectableArticleList(article: "EvilEyeView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: the evil eye is real. The Prophet (peace be upon him) said so in those words, and Ahl as-Sunnah have always affirmed it. It is harm that reaches a person, by Allah’s permission and decree, from a look of envy, or of admiration in which Allah is not remembered. It is not a power of its own, not a reason to fear people or hide every blessing, and not something a bead, a hand, a thread, or smoke can turn away. What protects from it and cures it is what the Prophet taught: asking Allah to bless what you admire, the words of refuge, ruqyah, the washing of the one who gave it, and trust in Allah."),
            .root("ayn"),
        ]),
        ArticleSection("WHAT IS THE EVIL EYE?", [
            .markdown("**Al-ʿayn (العَين)** is the Arabic word for the eye, and the name the Prophet (peace be upon him) gave to the harm that comes through it. The one it comes from is the **ʿāʾin (عَائِن)**; the one it strikes is the **maʿīn (مَعِين)**, also called the **maʿyūn (مَعيُون)**."),
            .text("Ibn Hājar (may Allah have mercy on him) defined it in Fatḥ al-Bārī:"),
            .quote(text: "“The eye is a look of admiration mixed with envy, from one of foul nature, by which harm comes to the one looked at” (Ibn Ḥajar, Fatḥ al-Bārī 10/200).", arabic: "وَالعَينُ نَظَرٌ بِاستِحسَانٍ مَشُوبٌ بِحَسَدٍ مِن خَبِيثِ الطَّبعِ يَحصُلُ لِلمَنظُورِ مِنهُ ضَرَرٌ", dimmed: true),
            .text("That is its usual form. As the sections below show, it can also come from plain admiration with no envy in it, from a person who loves the one he looks at, and from a person upon himself. And it harms only when Allah permits it to."),
        ]),
        ArticleSection("IT IS REAL: THE QURAN", [
            .text("Allah said of the disbelievers of Quraysh and His Prophet (peace be upon him):"),
            .ayah("68:51", words: 0...5),
            .longOnly(.text("Ibn Kathīr (may Allah have mercy on him) reports from Ibn ʿAbbās, Mujāhid, and others that it means they would pierce him with their looks, that is, strike him with the eye, envying him out of their hatred, were it not for Allah’s protection of him. He then said:")),
            .longOnly(.quote(text: "“In this āyah is evidence that the eye strikes and that its effect is real, by the command of Allah, as the hadiths narrated through many routes have stated” (Ibn Kathīr, Tafsīr al-Qurʾān al-ʿAẓīm 8/201, on 68:51).", arabic: "وَفِي هَذِهِ الآيَةِ دَلِيلٌ عَلَى أَنَّ العَينَ إِصَابَتُهَا وَتَأثِيرُهَا حَقٌّ، بِأَمرِ اللَّهِ عَزَّ وَجَلَّ، كَمَا وَرَدَت بِذَلِكَ الأَحَادِيثُ المَروِيَّةُ مِن طُرُقٍ مُتَعَدِّدَةٍ كَثِيرَةٍ", dimmed: true)),
            .shortOnly(.text("Ibn Kathīr (may Allah have mercy on him) reports from Ibn ʿAbbās, Mujāhid, and others that it means they would pierce him with their looks, that is, strike him with the eye, envying him out of their hatred, were it not for Allah’s protection of him.")),
            .longOnly(.text("Yaʿqūb (peace be upon him) sent his sons back to Egypt with this instruction:")),
            .longOnly(.ayah("12:67", words: 1...10)),
            .longOnly(.text("Ibn ʿAbbās, Muḥammad ibn Kaʿb, Mujāhid, aḍ-Ḍaḥḥāk, Qatādah, and as-Suddī said that he feared the eye for them, because they were handsome and of fine appearance (Ibn Kathīr, Tafsīr al-Qurʾān al-ʿAẓīm 4/400). Notice what he said in the same breath: that he could not avail them against Allah at all, and that the decision is only for Allah. Ibn Kathīr explained: this precaution does not turn back the decree of Allah. Yaʿqūb took the means and placed his trust in Allah, and Allah praised him for it. The precaution changed nothing of what He had decreed; it answered a need in Yaʿqūb’s soul, which the scholars of tafsīr said was to ward the eye off his sons; and he was a man of knowledge because of what Allah had taught him:")),
            .longOnly(.ayah("12:68", words: 6...24)),
            .text("And Allah commanded His Prophet, and every believer after him, to seek refuge in Him from the envier:"),
            .ayah("113:1-5", words: 18...22),
        ]),
        ArticleSection("IT IS REAL: THE SUNNAH", [
            .markdown("The Prophet (peace be upon him) stated it in two words, **al-ʿaynu Ḥaqq**:"),
            .hadith("bukhari:5740", cite: "Ṣaḥīḥ al-Bukhārī 5740, Ṣaḥīḥ Muslim 2187", arabic: 28...29, english: [4...12]),
            .hadith("muslim:2188", cite: "Ṣaḥīḥ Muslim 2188", arabic: 43...54, english: [0...45]),
            .longOnly(.text("He saw its mark on the face of a girl in the house of Umm Salamah (may Allah be pleased with her) and said:")),
            .longOnly(.hadith("bukhari:5739", cite: "Ṣaḥīḥ al-Bukhārī 5739, Ṣaḥīḥ Muslim 2197", arabic: 55...59, english: [18...32])),
            .longOnly(.text("When he himself fell ill, Jibrīl (peace be upon him) recited over him and named the eye of the envier:")),
            .longOnly(.hadith("muslim:2186", cite: "Ṣaḥīḥ Muslim 2186", arabic: 38...56, english: [12...52])),
            .text("And it happened in front of the Companions. Sahl ibn Ḥunayf (may Allah be pleased with him) was bathing when ʿĀmir ibn Rabīʿah, a Companion who had fought at Badr, saw him and said that he had never seen skin like it. Sahl fell to the ground on the spot. The Prophet (peace be upon him) was told, asked whom they suspected, and when ʿĀmir was named, said:"),
            .hadith("ibnmajah:3509", cite: "Sunan Ibn Mājah 3509; graded Ṣaḥīḥ by al-Albānī", arabic: 67...80, english: [63...85]),
            .text("Then he had ʿĀmir wash, the water was poured over Sahl, and Sahl went on his way with nothing wrong with him, as Mālik narrates in al-Muwaṭṭaʾ."),
            .chain([
                ArticleChainLink("ʿĀmir ibn Rabīʿah saw Sahl ibn Ḥunayf bathing", "and said that he had never seen skin like it"),
                ArticleChainLink("Sahl fell to the ground", "on the spot"),
                ArticleChainLink("The Prophet ﷺ was told", "He asked whom they suspected, and ʿĀmir was named"),
                ArticleChainLink("He had ʿĀmir wash", "and the water was poured over Sahl"),
                ArticleChainLink("Sahl went on his way", "with nothing wrong with him"),
            ], caption: "It happened in front of the Companions"),
            .longOnly(.text("An-Nawawī opens his commentary on these hadiths with the words of al-Māzirī:")),
            .longOnly(.quote(text: "“The great body of the scholars took this hadith at its apparent meaning and said: the eye is real. Groups of the innovators denied it” (al-Māzirī, in an-Nawawī’s Sharḥ Ṣaḥīḥ Muslim 14/171).", arabic: "أَخَذَ جَمَاهِيرُ العُلَمَاءِ بِظَاهِرِ هَذَا الحَدِيثِ وَقَالُوا: العَينُ حَقٌّ، وَأَنكَرَهُ طَوَائِفُ مِنَ المُبتَدِعَةِ", dimmed: true)),
            .longOnly(.callout("Ibn al-Qayyim said of those who dismiss the eye as imagination that they have little share of revelation or of reason, and that the thinking people of every nation, whatever their religion, do not deny it, though they differ over how it works (Zād al-Maʿād 4/152). What the Prophet (peace be upon him) reported is believed, whether or not the mind can trace its workings.", title: "The Creed of Ahl as-Sunnah", icon: "checkmark.seal.fill")),
        ]),
        ArticleSection("WHAT IT IS", [
            .checklist([
                "**Real.** Affirmed by the Quran, by the Prophet’s own words, and by Ahl as-Sunnah in every generation.",
                "**A cause, not a creator.** Allah made it a cause of harm, as He made fire a cause of burning, and it does nothing except by His permission.",
                "**Born of envy or of admiration.** A look, or a word of praise, with no remembrance of Allah behind it.",
                "**Possible from anyone.** An enemy or someone who loves you, a stranger or a relative, a righteous person, even you yourself.",
                "**Preventable and curable.** By the means the Prophet (peace be upon him) taught, not by charms or rituals.",
            ], title: "What the Evil Eye Is", icon: "checkmark.circle.fill"),
            .markdown("**It comes with admiration, even without envy.** ʿĀmir ibn Rabīʿah did not hate Sahl or wish him harm. He admired what he saw and did not ask Allah to bless it. Ibn Ḥajar drew the rule from that story:"),
            .quote(text: "“The eye can come with admiration even without envy, even from a man who loves, and from a righteous man; and whoever is pleased by a thing should hasten to pray for blessing for what pleased him, and that is a ruqyah from him” (Ibn Ḥajar, Fatḥ al-Bārī 10/205).", arabic: "وَأَنَّ العَينَ تَكُونُ مَعَ الإِعجَابِ وَلَو بِغَيرِ حَسَدٍ، وَلَو مِنَ الرَّجُلِ المُحِبِّ، وَمِنَ الرَّجُلِ الصَّالِحِ، وَأَنَّ الَّذِي يُعجِبُهُ الشَّيءُ يَنبَغِي أَن يُبَادِرَ إِلَى الدُّعَاءِ لِلَّذِي يُعجِبُهُ بِالبَرَكَةِ، وَيَكُونُ ذَلِكَ رُقيَةً مِنهُ", dimmed: true),
            .longOnly(.markdown("**A person can strike himself, and what is his own.** Ibn al-Qayyim said that a man may give the eye to himself (Zād al-Maʿād 4/154). One narration of the story of Sahl ends with the Prophet (peace be upon him) saying that when one of you sees in his brother, in himself, or in his wealth something that pleases him, he should ask blessing for it, for the eye is real (Musnad Aḥmad 15700; graded Ṣaḥīḥ by al-Albānī, as-Silsilah aṣ-Ṣaḥīḥah 2572).")),
            .longOnly(.markdown("**It does not need a glance, or an intention.** Ibn al-Qayyim wrote:")),
            .longOnly(.quote(text: "“The effect of the soul of the one who gives the eye does not depend on seeing. He may be blind, and a thing is described to him, and his soul affects it though he has not seen it” (Ibn al-Qayyim, Zād al-Maʿād 4/153).", arabic: "وَنَفسُ العَائِنِ لَا يَتَوَقَّفُ تَأثِيرُهَا عَلَى الرُّؤيَةِ، بَل قَد يَكُونُ أَعمَى، فَيُوصَفُ لَهُ الشَّيءُ فَتُؤَثِّرُ نَفسُهُ فِيهِ وَإِن لَم يَرَهُ", dimmed: true)),
            .longOnly(.text("He went on to say that a man may give it without meaning to, by his nature (Zād al-Maʿād 4/154).")),
            .longOnly(.markdown("**It comes from the jinn as well as from people.** Ibn al-Qayyim said the eye is of two kinds, a human eye and a jinn eye, and he cited al-Baghawī’s explanation that “the look” on the girl in Umm Salamah’s house was a look from the jinn (Zād al-Maʿād 4/151). Ibn Ḥajar set that view beside the view that it was from people, and held that the wording takes in both (Fatḥ al-Bārī 10/202). Abū Saʿīd al-Khudrī (may Allah be pleased with him) said that the Prophet (peace be upon him) used to seek refuge from the jinn and from the eye of man, until the two sūrahs of refuge came down and he held to them (Jāmiʿ at-Tirmidhī 2058; graded ḥasan by at-Tirmidhī and Ṣaḥīḥ by al-Albānī, while others weakened its chain). An-Nasāʾī’s wording, by the same chain, is “from the eye of the jinn and the eye of mankind” (Sunan an-Nasāʾī 5494; graded Ṣaḥīḥ by al-Albānī, and weakened by others).")),
            .longOnly(.markdown("**How it travels is unseen.** The texts tell us that it happens and what to do about it. They do not describe the mechanism, the believer does not need it, and no one may speak about it without knowledge.")),
        ]),
        ArticleSection("WHAT IT IS NOT", [
            .checklist([
                "**Not a power beside Allah.** It cannot outrun, change, or add to what He has decreed.",
                "**Not a superstition.** It rests on revelation, not folklore, and it is not denied because the mind cannot trace it.",
                "**Not the same as envy.** Envy is a disease of the heart. The eye is a harm that may follow it, or come without it.",
                "**Not turned away by charms.** No bead, glass eye, hand, thread, horseshoe, or smoke protects from it.",
                "**Not an omen.** Reading bad luck into a day, a number, a bird, or a chance sight has no place in Islam.",
                "**Not the cause of every hardship.** Illness, loss, and failure have ordinary causes, and all of them are tests from Allah.",
                "**Not a licence to accuse.** Baseless suspicion is a sin of its own.",
                "**Not a reason to live in fear.** The believer takes the Prophet’s means and trusts Allah.",
            ], title: "What the Evil Eye Is Not", icon: "xmark.circle.fill"),
            .text("The four sections that follow take these up with their proofs."),
            .figure("eyeMiddle"),
        ]),
        ArticleSection("NOT A POWER BESIDE ALLAH’S DECREE", [
            .markdown("The strongest thing the Prophet (peace be upon him) said about the eye is itself a statement about **al-qadar (القَدَر)**, the decree: “if anything would precede the destiny it would be the influence of an evil eye” (Ṣaḥīḥ Muslim 2188, above). If anything would: so nothing does. Asmāʾ bint ʿUmays (may Allah be pleased with her) asked him whether she should seek ruqyah for the sons of Jaʿfar, whom the eye struck quickly, and he answered in the same words:"),
            .hadith("ibnmajah:3510", cite: "Sunan Ibn Mājah 3510; graded Ṣaḥīḥ by al-Albānī", arabic: 39...46, english: [25...40]),
            .longOnly(.text("An-Nawawī said of these words:")),
            .longOnly(.quote(text: "“It affirms the decree … Its meaning is that all things are by the decree of Allah, and occur only as Allah decreed them and as His knowledge of them preceded. So the harm of the eye does not occur, nor anything else of good or evil, except by the decree of Allah” (an-Nawawī, Sharḥ Ṣaḥīḥ Muslim 14/174).", arabic: "فِيهِ إِثبَاتُ القَدَرِ … وَمَعنَاهُ أَنَّ الأَشيَاءَ كُلَّهَا بِقَدَرِ اللَّهِ تَعَالَى، وَلَا تَقَعُ إِلَّا عَلَى حَسَبِ مَا قَدَّرَهَا اللَّهُ تَعَالَى وَسَبَقَ بِهَا عِلمُهُ، فَلَا يَقَعُ ضَرَرُ العَينِ وَلَا غَيرُهُ مِنَ الخَيرِ وَالشَّرِّ إِلَّا بِقَدَرِ اللَّهِ تَعَالَى", dimmed: true)),
            .longOnly(.text("Ibn Ḥajar, following al-Qurṭubī, put it more sharply: the wording stresses how real the eye is, not that anything could turn back the decree; had anything the strength to outrun it, it would be the eye, and the eye does not, so how could anything else? (Fatḥ al-Bārī 10/203-204). Allah said:")),
            .shortOnly(.text("Allah said:")),
            .ayah("9:51"),
            .longOnly(.ayah("64:11", words: 0...6)),
            .longOnly(.text("He said the same of magic, the other unseen harm people fear:")),
            .longOnly(.ayah("2:102", words: 42...50)),
            .longOnly(.text("And the Prophet (peace be upon him) taught the young Ibn ʿAbbās (may Allah be pleased with them both):")),
            .longOnly(.hadith("tirmidhi:2516", cite: "Jāmiʿ at-Tirmidhī 2516; graded Ṣaḥīḥ by al-Albānī", arabic: 80...110, english: [52...104])),
            .text("So the eye is guarded against as fire and illness are guarded against: as a cause that Allah may allow to take effect, and from which He alone protects. To believe that it acts by itself, apart from His will, is to give creation what belongs only to the Creator."),
        ]),
        ArticleSection("NOT THE SAME AS ENVY", [
            .markdown("**Ḥasad (حَسَد)**, from ح-س-د, is envy: resenting a blessing Allah gave to another and wishing it gone. Ibn Taymiyyah defined it:"),
            .quote(text: "“Envy is hatred and dislike of what one sees of the good state of the one envied” (Ibn Taymiyyah, Majmūʿ al-Fatāwā 10/111).", arabic: "الحَسَدُ هُوَ البُغضُ وَالكَرَاهَةُ لِمَا يَرَاهُ مِن حُسنِ حَالِ المَحسُودِ", dimmed: true),
            .text("It is a disease of the heart, and wishing a blessing gone from its owner is forbidden by consensus, whether or not any harm follows from it (an-Nawawī, Sharḥ Ṣaḥīḥ Muslim 6/97):"),
            .ayah("4:54", words: 0...8),
            .longOnly(.hadith("bukhari:6065", cite: "Ṣaḥīḥ al-Bukhārī 6065", arabic: 27...36, english: [4...28])),
            .longOnly(.markdown("The eye is the harm itself. In his commentary on Sūrah al-Falaq in Badāʾiʿ al-Fawāʾid, Ibn al-Qayyim wrote that the one who gives the eye and the envier share one thing and differ in another. They share that each one’s soul turns toward the one it would harm. They differ in that the eye can strike what its owner does not envy at all, a thing, an animal, a crop, or wealth, though it is seldom free of envy toward the owner; and it can strike its own owner. He counted the one who gives the eye a particular kind of envier, and the more harmful kind, which is why the sūrah names the envier, the wider of the two: seeking refuge from envy takes in the eye. Jibrīl’s ruqyah names both. Ibn Ḥajar, quoted above, worded it differently: the eye can come with admiration and no envy at all. The remedy is the same either way.")),
            .shortOnly(.markdown("The eye is the harm itself. Ibn al-Qayyim wrote in Badāʾiʿ al-Fawāʾid that the eye can strike what its owner does not envy at all, and can strike its own owner, and that seeking refuge from envy, as Sūrah al-Falaq teaches, takes in the eye. The remedy is the same either way.")),
            .longOnly(.markdown("**Ghibṭah (غِبطَة)** is neither. An-Nawawī relayed from the scholars that it is wishing for the like of a blessing another has, without its leaving its owner: permitted in worldly matters and recommended in acts of obedience, and it is what “no envy except in two” means (Sharḥ Ṣaḥīḥ Muslim 6/97; Ṣaḥīḥ al-Bukhārī 73). Ibn Taymiyyah was more guarded. Where it carries a dislike of being surpassed, he held it forbidden except in what brings a person nearer to Allah, and he said that the heart which does not look at what others have at all is better (Majmūʿ al-Fatāwā 10/113, 10/120-121).")),
            .longOnly(.hadith("bukhari:73", cite: "Ṣaḥīḥ al-Bukhārī 73, Ṣaḥīḥ Muslim 816", arabic: 37...58, english: [4...53])),
            .longOnly(.text("Ibn Taymiyyah called envy a disease of the soul from which only a few people are free, and relayed the saying that no body is empty of envy, but the base man shows it and the noble man hides it. Whoever finds it in himself, he said, must meet it with taqwā and patience and hate it in himself, and must still give the one he envies his due; whoever acts on it, by word or deed, is a wrongdoer who deserves punishment unless he repents (Majmūʿ al-Fatāwā 10/121, 10/124-125). So he treats it by asking Allah for His bounty rather than resenting it in another, by praying for the one he envies, and by loving for him what he loves for himself:")),
            .longOnly(.ayah("4:32", words: 17...20)),
            .longOnly(.hadith("bukhari:13", cite: "Ṣaḥīḥ al-Bukhārī 13", arabic: 39...47, english: [4...21])),
            .figure("eyeAndEnvy"),
        ]),
        ArticleSection("NOT TURNED AWAY BY CHARMS", [
            .text("People in every age have hung things to keep the eye away. The Arabs before Islam hung bowstrings and beads on their camels, their children, and themselves. The Prophet (peace be upon him) sent a man through the camp with this order:"),
            .hadith("bukhari:3005", cite: "Ṣaḥīḥ al-Bukhārī 3005, Ṣaḥīḥ Muslim 2115", arabic: 59...71, english: [40...63]),
            .longOnly(.hadith("muslim:2115", cite: "Ṣaḥīḥ Muslim 2115", arabic: 76...81, english: [32...67])),
            .longOnly(.text("He said to Ruwayfiʿ ibn Thābit (may Allah be pleased with him):")),
            .longOnly(.hadith("abudawud:36", cite: "Sunan Abī Dāwūd 36; graded Ṣaḥīḥ by al-Albānī", arabic: 109...138, english: [109...157])),
            .longOnly(.text("The Arabic says “wears a bowstring”. The translator’s “to ward off the evil eye” is the scholars’ explanation of it: al-Khaṭṭābī said they tied their charms and amulets with such strings, believing that they kept harm away, and the Prophet (peace be upon him) abolished it (Maʿālim as-Sunan 1/26-27).")),
            .markdown("An amulet is a **tamīmah (تَمِيمَة)**, which Ibn al-ʿUthaymīn defined as something hung on children, of beads or anything else, to guard them against the eye (al-Qawl al-Mufīd 1/170). A group of men came to give the Prophet (peace be upon him) their pledge; he accepted it from nine and held back from one, because of an amulet the man was wearing. Once it was cut off he took his pledge, and said:"),
            .hadith("ahmed:17422", cite: "Musnad Aḥmad 17422; graded Ṣaḥīḥ by al-Albānī, as-Silsilah aṣ-Ṣaḥīḥah 492", arabic: 56...60, text: "“Whoever hangs an amulet has committed shirk”"),
            .longOnly(.markdown("**The rule.** Ibn al-ʿUthaymīn set it out in al-Qawl al-Mufīd (1/164-165): whoever affirms a cause that Allah made a cause neither in His law nor in His decree has made himself a partner with Allah. If the wearer believes the thing acts by itself apart from Allah, that is major shirk, for he has believed in a creator beside Him. If he believes it is only a cause, that is minor shirk, for he has shared with Allah in ruling it a cause when Allah did not make it one. A real cause is known from revelation, or from experience when its effect is plain and direct, as with medicine.")),
            .text("So the blue bead and the glass “eye”, the open hand, the black thread on a newborn’s wrist, the horseshoe over the door, shells, and the rest are all forbidden, whatever the wearer intends. Ibn Bāz said of beads, shells, and threads hung on children against the eye that they are amulets and minor shirk, and major shirk when the one who hangs them believes they repel harm by themselves."),
            .longOnly(.text("Smoke and household rituals are no different. The Standing Committee was asked about fumigating with alum, herbs, or leaves for someone struck by the eye, and answered that it is not permitted: these are not ordinary causes of its cure, the fumigation may be meant to appease the devils among the jinn, and the eye is treated with the lawful ruqyah established in the authentic hadiths (Fatāwā al-Lajnah ad-Dāʾimah 1/275). Ibn Bāz said that pouring molten lead has no basis and is the practice of soothsayers. The same holds for burning wild rue or salt, passing an egg over the body, and whatever else has no basis in revelation or in plain, direct experience.")),
            .longOnly(.text("Hanging āyāt or the words “Mā shāʾa llāh” for protection is left as well. The Salaf differed over an amulet made only of Quran: some allowed it, and Ibn Masʿūd and his companions disliked every amulet, as Muḥammad ibn ʿAbd al-Wahhāb records in Kitāb at-Tawḥīd. The Standing Committee called the prohibition the sounder of the two views, stronger in proof and safer for the creed (Fatāwā al-Lajnah ad-Dāʾimah 1/300-302, 1/312). Ibn Bāz held it correct for three reasons: the hadiths that forbid amulets are general, the door to shirk is to be closed, and what is hung may be carried into unclean places (Majmūʿ Fatāwā Ibn Bāz 1/51). Ibn al-ʿUthaymīn said that it is not to be done, since it is not established from the Prophet (peace be upon him) as a means (Majmūʿ Fatāwā Ibn al-ʿUthaymīn 1/106-107). Ibn Bāz and the Committee added that an amulet from other than the Quran is the graver of the two.")),
            .shortOnly(.text("Hanging āyāt or the words “Mā shāʾa llāh” for protection is left as well. The Salaf differed over an amulet made only of Quran, and the Standing Committee called the prohibition the sounder of the two views, stronger in proof and safer for the creed (Fatāwā al-Lajnah ad-Dāʾimah 1/300-302).")),
            .longOnly(.ayah("10:107", words: 0...8)),
            .longOnly(.markdown("The same holds for omens. **Ṭiyarah (طِيَرَة)**, from ط-ي-ر, the birds the Arabs read their luck from, is taking anything as a sign of misfortune. Calling a day, a month, a number, or a passing bird unlucky belongs to it, and it has nothing to do with the eye:")),
            .longOnly(.hadith("abudawud:3910", cite: "Sunan Abī Dāwūd 3910; graded Ṣaḥīḥ by al-Albānī", arabic: 32...35, english: [4...11])),
        ]),
        ArticleSection("NOT A REASON TO ACCUSE OR TO FEAR", [
            .longOnly(.markdown("**Not every hardship is the eye.** People fall ill, lose money, fail, and quarrel for ordinary reasons, and every one of those is a test Allah wrote. Blaming the eye for all of it leaves the real cause untreated, and it teaches the heart to see an enemy in every guest. Take the illness to a doctor and the sin to repentance, and recite ruqyah alongside both. Ibn al-ʿUthaymīn said that delusions and whisperings have multiplied among people, so that whenever something ordinary befalls them they say: this is the jinn, or the eye, or magic (Fatāwā Nūr ʿalā ad-Darb, tape 358); and Ibn Bāz said that not all of it is the eye, for it may be an illness inside the body (Fatāwā ad-Durūs, binbaz.org.sa, fatwā 21449).")),
            .shortOnly(.markdown("**Not every hardship is the eye.** People fall ill, lose money, fail, and quarrel for ordinary reasons, and every one of those is a test Allah wrote. Blaming the eye for all of it leaves the real cause untreated. Take the illness to a doctor and the sin to repentance, and recite ruqyah alongside both.")),
            .longOnly(.ayah("57:22")),
            .markdown("**Suspicion is not proof.** The Prophet (peace be upon him) asked “Whom do you suspect?” when the cause was plain: a man praised Sahl, and Sahl collapsed where he stood. Naming a relative or a neighbour because something went wrong weeks after her visit is a guess, and Allah said:"),
            .ayah("49:12", words: 3...10),
            .longOnly(.markdown("**No one learns who it was from a fortune-teller, a “reader”, or a jinn.** Asking them costs a person the acceptance of forty nights of prayer (Ṣaḥīḥ Muslim 2230), and whoever believes what they say has nothing to do with what was sent down to Muḥammad (peace be upon him) (Sunan Abī Dāwūd 3904; graded Ṣaḥīḥ by al-Albānī). A woman struck by the eye went to such a man, and Ibn Bāz answered her that he is a soothsayer, and that going to soothsayers, astrologers, and those who use the jinn is never permitted, for the eye or for anything else.")),
            .longOnly(.hadith("muslim:2230", cite: "Ṣaḥīḥ Muslim 2230", arabic: 36...47, english: [0...20])),
            .longOnly(.hadith("abudawud:3904", cite: "Sunan Abī Dāwūd 3904; graded Ṣaḥīḥ by al-Albānī", arabic: 33...78, english: [4...58])),
            .markdown("**Blessings are not hidden out of dread.** Allah said:"),
            .ayah("93:11"),
            .longOnly(.text("The believer uses what Allah gave him and thanks Him for it openly. There is wisdom in not parading every blessing before everyone, as Yaʿqūb told Yūsuf (peace be upon them both) to keep his dream from his brothers:")),
            .longOnly(.ayah("12:5", words: 2...9)),
            .longOnly(.text("That is lawful precaution, as was Yaʿqūb’s at the gates of Egypt, and Ibn al-ʿUthaymīn said that guarding against the eye beforehand does not contradict reliance on Allah; it is reliance (Majmūʿ Fatāwā Ibn al-ʿUthaymīn 2/117-118). It is not a life spent hiding children from visitors, refusing invitations, and reading every headache as an attack. Whoever keeps the morning and evening remembrances and relies on Allah has taken the strongest means there is:")),
            .shortOnly(.text("The believer uses what Allah gave him and thanks Him for it openly. It is not a life spent hiding children from visitors, refusing invitations, and reading every headache as an attack. Whoever keeps the morning and evening remembrances and relies on Allah has taken the strongest means there is:")),
            .ayah("65:3", words: 5...10),
        ]),
        ArticleSection("WHAT THE SUNNAH TEACHES INSTEAD", [
            .text("The Prophet (peace be upon him) left a complete answer to the eye, and there is nothing in it but words addressed to Allah, and water:"),
            .step("1. **Ask blessing for what you admire.** “Allāhumma bārik ʿalayh”: O Allah, send blessing upon him. The Prophet (peace be upon him) asked ʿĀmir why he had not asked blessing, and Ibn al-Qayyim gave these as the words by which the one who fears his own eye turns its harm away (Zād al-Maʿād 4/155-157)."),
            .longOnly(.step("2. **Seek refuge every day.** Al-Ikhlāṣ, al-Falaq, and an-Nās, three times each morning and evening (Sunan Abī Dāwūd 5082; graded ḥasan by al-Albānī), and the refuge he said over al-Ḥasan and al-Ḥusayn:")),
            .shortOnly(.step("2. **Seek refuge every day.** Al-Ikhlāṣ, al-Falaq, and an-Nās, three times each morning and evening (Sunan Abī Dāwūd 5082; graded ḥasan by al-Albānī):")),
            .hadith("abudawud:5082", cite: "Sunan Abī Dāwūd 5082; graded ḥasan by al-Albānī", arabic: 84...99, english: [70...93]),
            .longOnly(.hadith("abudawud:4737", cite: "Sunan Abī Dāwūd 4737; graded Ṣaḥīḥ by al-Albānī", arabic: 33...44, english: [18...44])),
            .step("3. **Recite ruqyah when it strikes.** He commanded it for the eye by name:"),
            .hadith("bukhari:5738", cite: "Ṣaḥīḥ al-Bukhārī 5738, Ṣaḥīḥ Muslim 2195", arabic: 25...37, english: [0...18]),
            .step("4. **Have the one it came from wash**, when he is known, and pour the water over the one struck, as he commanded in the hadith above: when you are asked to wash, wash (Ṣaḥīḥ Muslim 2188)."),
            .step("5. **Trust Allah.** The means are taken with the hands and the tongue, and the heart rests on Him alone."),
            .text("Each step, with its words and how to do it, is in the How-To Guides:"),
            .figure("evilEyeSteps"),
            .door(.article("EvilEyeGuideView")),
        ]),
        ArticleSection("COMMON QUESTIONS", [
            .longOnly(.markdown("**Is it disbelief to deny the evil eye?**")),
            .longOnly(.text("Whoever denies it has denied what the Prophet (peace be upon him) affirmed in the two Ṣaḥīḥs, and the scholars counted that denial among the positions of the innovators, as al-Māzirī said above. A Muslim who doubts it because he has never been shown the texts is taught them. Ruling on a particular person belongs to the scholars.")),
            .markdown("**Do I say “Mā shāʾa llāh” or “Bārakallāh”?**"),
            .text("What the Prophet (peace be upon him) commanded for the eye is asking blessing: he asked ʿĀmir why he had not asked blessing for Sahl, as Mālik narrates in al-Muwaṭṭaʾ, and said that whoever sees in his brother something that pleases him should pray for blessing for him (Sunan Ibn Mājah 3509, above). So say “Allāhumma bārik ʿalayh” or “Bārakallāhu fīk”. “Mā shāʾa llāh, lā quwwata illā bi-llāh” comes from the story of the two gardens, where the believer tells the owner what he should have said on entering his own garden:"),
            .ayah("18:39", words: 5...11),
            .longOnly(.text("The Standing Committee and Ibn Bāz advised saying it together with the request for blessing; Ibn al-ʿUthaymīn kept it for a person’s own blessings, as in the āyah, and for another’s said “Tabārak Allāhu ʿalayk”. Asked about “Mā shāʾa llāh, tabārak Allah”, Ibn Bāz answered that nothing is reported for “Tabārak Allah”, and that what is reported is the duʿāʾ for blessing, “Allāhumma bārik fīh” or “Bārakallāhu fīh”, said with “Mā shāʾa llāh, lā quwwata illā bi-llāh”. The duʿāʾ for blessing is what they all agree on, so that is the part never to leave out. The hadith that whoever says “Mā shāʾa llāh, lā quwwata illā bi-llāh” will not be harmed by the eye is weak (al-Albānī, Ḍaʿīf al-Jāmiʿ 5588).")),
            .shortOnly(.text("The Standing Committee and Ibn Bāz advised saying it together with the request for blessing, and Ibn al-ʿUthaymīn kept it for a person’s own blessings, as in the āyah. The duʿāʾ for blessing is what they all agree on, so that is the part never to leave out.")),
            .longOnly(.markdown("**Can someone who loves me give me the eye?**")),
            .longOnly(.text("Yes. ʿĀmir was Sahl’s brother in faith and a man of Badr, and a mother can strike her own child with a look of delight. This is why the remedy is a duʿāʾ and not suspicion: asking blessing costs nothing and accuses no one.")),
            .longOnly(.markdown("**Is the one who gave it sinful?**")),
            .longOnly(.text("Ibn Bāz said that the eye can leave a person, by Allah’s permission, without his choosing or intending it, and then there is no sin on him for it, while the one who does it deliberately deserves to be punished. Even so, the one who admired and said nothing has left what he was commanded, which is why the Prophet (peace be upon him) rebuked ʿĀmir. He must wash when asked. Whoever knows his eye is quick must guard it and ask blessing every time. As for a person known for harming people with it, Ibn Baṭṭāl relayed from some of the scholars that the ruler keeps him from mixing with people, and provides for him if he is poor; an-Nawawī called that view correct, and Ibn al-Qayyim said the same (Fatḥ al-Bārī 10/205; Zād al-Maʿād 4/154).")),
            .longOnly(.markdown("**Can it come through a photograph, a screen, or a description?**")),
            .longOnly(.text("Nothing in the texts ties it to seeing a person in the flesh, and Ibn al-Qayyim said it can follow a description alone, as quoted above. So it is possible. That is a reason for good sense about what is shown and to whom, and for keeping the words of refuge. It is not a reason for dread, because the screen has no power the decree does not give it.")),
            .longOnly(.markdown("**Does it strike only people?**")),
            .longOnly(.text("No. Ibn al-Qayyim noted that the eye can strike a thing, an animal, a crop, or wealth, and the charms the Prophet (peace be upon him) ordered cut were hanging on camels. Animals, crops, cars, and businesses are asked blessing for as people are.")),
            .longOnly(.markdown("**Can a non-Muslim give the eye, or be struck by it?**")),
            .longOnly(.text("Yes to both. The āyah in Sūrah al-Qalam is about the eyes of disbelievers, and nothing in the texts ties the eye to the religion of the one it comes from or the one it strikes.")),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("The evil eye is real because Allah and His Messenger said so, and it harms only by Allah’s decree. Take it seriously, and do not let the fear of it rule you. Ask Allah to bless whatever pleases you, guard yourself and your children with the words of refuge, treat it with ruqyah and the washing the Prophet taught, hang nothing, accuse no one, and place your trust in the One in whose hand all harm and all benefit lie."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .term("Al-ʿayn", arabic: "العَين", meaning: "The eye: harm that reaches a person, by Allah’s permission, from a look of envy or of admiration in which Allah is not remembered."),
            .term("ʿĀʾin", arabic: "العَائِن", meaning: "The one the eye comes from, whether he intends it or not."),
            .term("Maʿīn", arabic: "المَعِين", meaning: "The one struck by the eye; also called the **maʿyūn**."),
            .term("Ḥasad", arabic: "الحَسَد", meaning: "Envy: resenting a blessing given to another and wishing it gone. A disease of the heart, forbidden by consensus, and the usual root of the eye."),
            .term("Ghibṭah", arabic: "الغِبطَة", meaning: "Wishing for the like of a blessing without wishing it removed from its owner. Permitted, and praised in matters of the religion."),
            .term("Tabrīk", arabic: "التَّبرِيك", meaning: "Asking Allah to bless something, from ب-ر-ك: “Allāhumma bārik ʿalayh”, “Bārakallāhu fīk”. The Prophet’s remedy for the one who admires."),
            .term("Ruqyah", arabic: "الرُّقيَة", meaning: "Reciting the Quran and the Prophet’s supplications over the one afflicted, asking Allah alone for the cure."),
            .term("Tamīmah", arabic: "التَّمِيمَة", meaning: "An amulet or charm hung or worn for protection. Major shirk when it is believed to protect by itself, minor shirk when it is taken as a means. The Salaf differed over one made only of Quran; the sounder view is that it is not hung either."),
            .term("Ṭiyarah", arabic: "الطِّيَرَة", meaning: "Taking omens: seeing misfortune in a day, a number, a bird, or a chance sight. The Prophet called it shirk."),
            .term("Qadar", arabic: "القَدَر", meaning: "The decree of Allah, which nothing precedes or escapes, the eye included."),
            .term("Tawakkul", arabic: "التَّوَكُّل", meaning: "Relying on Allah with the heart while taking the lawful means with the limbs."),
        ]),
    ]
}
