import SwiftUI

/// The "Answering Other Paths" articles: replies from the Quran and the Sunnah to Sufism, the Shia,
/// Christianity, Judaism, Hinduism, paganism, Buddhism, and atheism, each ending with the invitation.

struct SufismAnswerView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: purifying the heart is part of Islam, but the later Sufi orders added intermediaries, grave veneration, invented dhikr, absolute obedience to shaykhs, and claims that Allah dwells in or is one with creation. Each of these is answered by the Quran and the Sunnah.")
                    #if os(iOS)
                    ArticleFigureCard("sufiYears")
                    #endif
                }

                Section(header: ArticleHeader("WHAT IS SUFISM?")) {
                    ArticleParagraph(articleMarkdown: "**TaSawwuf (تَصَوُّف)**, Sufism, is named after **Soof (صُوف)**, wool, for the coarse woollen garments the early ascetics wore. It began as a name for asceticism and devotion in the second and third centuries AH. The early ascetics of the Salaf, such as al-FuDayl ibn IyaaD and Ibn al-Mubaarak, were men of the Sunnah, and the purification of the heart (**tazkiyah**) is a duty in the Quran:")
                    ScriptureQuote(quran: "91:9-10")

                    ArticleParagraph(articleMarkdown: "Over the centuries, however, organised **Tareeqahs (طُرُق)** appeared: a **Tareeqah (طَرِيقَة)**, from ط-ر-ق, is a road, and here an order with its own way of travelling to Allah. Each had a **shaykh (شَيخ)**, an elder or master, a pledge of obedience to him (**bay‘ah (بَيعَة)**, from ب-ي-ع, the pledge sealed by a clasp of hands), set formulas of **dhikr (ذِكر)**, the remembrance of Allah, and ranks of “saints,” and ideas entered that the Salaf never knew: seeking help from the dead, building over graves, dhikr with music and dancing, the shaykh’s word above the text, and the doctrines of **Hulool (حُلُول)**, from ح-ل-ل, to alight and dwell in a place (Allah dwelling in creation), and **waHdat al-wujood (وَحدَة الوُجُود)**, the oneness of being (that creation and Creator are one). Even al-Junayd (d. 297 AH), whom the Sufis take as their imam, tied the whole matter to the Sunnah:")
                    ScriptureQuote(text: "“All the paths are closed to the creation except for the one who follows the footsteps of the Messenger” (al-Junayd, in al-Qushayri, ar-Risaalah 1/79).", arabic: "الطُّرُقُ كُلُّهَا مَسدُودَةٌ عَلَى الخَلقِ إِلَّا عَلَى مَنِ اقتَفَى أَثَرَ الرَّسُولِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ", dimmed: true)
                    ArticleTreeCard("Tareeqah", arabic: "طَرِيقَة", note: "A road, and here an order with its own way of travelling to Allah. Each order had:", branches: [
                        ArticleBranch("A shaykh", arabic: "شَيخ", "An elder or master."),
                        ArticleBranch("Bay‘ah", arabic: "بَيعَة", "A pledge of obedience to the shaykh, sealed by a clasp of hands."),
                        ArticleBranch("Dhikr", arabic: "ذِكر", "Set formulas of the remembrance of Allah."),
                        ArticleBranch("Ranks of “saints”"),
                    ])
                    ArticleTableCard("Ideas the Salaf never knew", columns: ["What entered", "The answer"], rows: [
                        ["Seeking help from the dead", "No intermediaries between the servant and Allah"],
                        ["Building over graves", "Graves are not shrines"],
                        ["Dhikr with music and dancing", "The Prophet ﷺ taught the words, times, and numbers of dhikr"],
                        ["The shaykh’s word above the text", "The shaykh is not above the text: revelation ended with the Prophet ﷺ"],
                        ["Hulool and waHdat al-wujood", "Allah is the Creator, separate from and above His creation"],
                    ])
                }

                Section(header: ArticleHeader("1. CLOSENESS TO ALLAH IS THROUGH WHAT HE LEGISLATED")) {
                    ArticleParagraph(articleMarkdown: "The Sufi orders offer a “path” to Allah of their own devising. But Allah told us who His **awliyaa’ (أَولِيَاء)**, from و-ل-ي, nearness (the singular is **wali (وَلِي)**, a close friend of Allah), are and how they reach Him:")
                    ScriptureQuote(quran: "10:62-63")

                    ArticleParagraph(verbatim: "And in the hadith qudsi:")
                    ScriptureQuote(hadith: "bukhari:6502", cite: "Sahih al-Bukhari 6502", arabic: 45...62, english: 21...65)

                    ArticleParagraph(verbatim: "Obligations first, then the voluntary acts the Prophet (peace be upon him) taught. There is no third road of secret litanies, and no rank of wali reached by other than faith and taqwa.")
                    ArticleChainDiagram([
                        ArticleChainLink("The obligations", "first"),
                        ArticleChainLink("The voluntary acts", "those the Prophet ﷺ taught"),
                        ArticleChainLink("Closeness to Allah", "no rank of wali is reached by other than faith and taqwa"),
                    ], caption: "How the awliyaa’ of Allah reach Him: there is no third road of secret litanies")
                }

                Section(header: ArticleHeader("2. NO INTERMEDIARIES BETWEEN THE SERVANT AND ALLAH")) {
                    ArticleParagraph(articleMarkdown: "Calling upon dead saints, prophets, or shaykhs for help, children, or rescue, the **istighaathah** practised at shrines, is the shirk that the Quran was revealed against. The pagans of Makkah did exactly this, and with the same excuse:")
                    ScriptureQuote(quran: "39:3", words: 4...32)

                    ScriptureQuote(quran: "46:5-6")

                    ScriptureQuote(quran: "35:14", words: 0...13)

                    ArticleParagraph(verbatim: "Allah is near without any go-between:")
                    ScriptureQuote(quran: "2:186", words: 0...10)

                    ArticleParagraph(verbatim: "The Companions understood this. In a drought, Umar (may Allah be pleased with him) did not go to the Prophet’s grave, a few steps away, to ask him; he asked the Prophet’s living uncle to supplicate:")
                    ScriptureQuote(hadith: "bukhari:1010", cite: "Sahih al-Bukhari 1010", arabic: 45...59, text: "“O Allah! We used to ask our Prophet to invoke You for rain, and You would bless us with rain, and now we ask his uncle to invoke You for rain. O Allah! Bless us with rain”")
                    ArticleVersus(ArticleVersus.Side("What Umar did not do", caption: "In a drought he did not go to the Prophet’s grave, a few steps away, to ask him."),
                                  ArticleVersus.Side("What Umar did", caption: "He asked the Prophet’s living uncle to supplicate for rain."), quranic: false, correct: .right)

                    ArticleParagraph(verbatim: "And the Prophet (peace be upon him) taught Ibn Abbas:")
                    ScriptureQuote(hadith: "tirmidhi:2516", cite: "Jami‘ at-Tirmidhi 2516; graded Sahih by al-Albani", arabic: 72...79, english: 38...50)
                }

                Section(header: ArticleHeader("3. GRAVES ARE NOT SHRINES")) {
                    ArticleParagraph(verbatim: "The domes, tombs, and festivals at the graves of the “saints” are the opposite of what the Prophet (peace be upon him) commanded. Ali (may Allah be pleased with him) said to Abu al-Hayyaaj:")
                    ScriptureQuote(hadith: "muslim:969a", cite: "Sahih Muslim 969", arabic: 40...62, english: 0...29)

                    ScriptureQuote(hadith: "muslim:972a", cite: "Sahih Muslim 972", arabic: 33...39, english: 0...12)

                    ArticleParagraph(verbatim: "Five days before his death he said:")
                    ScriptureQuote(hadith: "muslim:532", cite: "Sahih Muslim 532", arabic: 91...110, english: 65...100)

                    ScriptureQuote(hadith: "bukhari:1330", cite: "Sahih al-Bukhari 1330, Sahih Muslim 529", arabic: 36...43, english: 10...28)
                }

                Section(header: ArticleHeader("4. INVENTED DHIKR AND GATHERINGS")) {
                    ArticleParagraph(verbatim: "Dhikr is the life of the heart, and the Prophet (peace be upon him) taught its words, times, and numbers. The set formulas, counted litanies, swaying circles, music, and dancing of the orders are not from him. When the Companions saw men counting dhikr in circles in the mosque of Kufah, Ibn Mas‘ud (may Allah be pleased with him) said to them:")
                    ScriptureQuote(hadith: "darimi:206", cite: "Sunan ad-Darimi 206; graded Sahih by al-Albani, as-Silsilah as-Sahihah 2005", arabic: 230...245, text: "“By the One in whose hand is my soul, either you are upon a religion more guided than the religion of Muhammad, or you are opening a door of misguidance”")

                    ScriptureQuote(hadith: "muslim:867a", cite: "Sahih Muslim 867", arabic: 73...78, english: 102...114)

                    ArticleParagraph(verbatim: "As for music in worship, the Prophet (peace be upon him) counted musical instruments among the things people would try to make lawful (Sahih al-Bukhari 5590). Worship with drums and flutes is not the Sunnah.")
                    ScriptureQuote(hadith: "bukhari:5590", cite: "Sahih al-Bukhari 5590", arabic: 48...56, english: 7...38)
                    #if os(iOS)
                    ArticleFigureCard("bidahLine")
                    #endif
                }

                Section(header: ArticleHeader("5. NO EXCESS IN ASCETICISM")) {
                    ArticleParagraph(verbatim: "The severe self-denial of some orders, withdrawal from marriage and society, and hunger as worship come from monasticism, which Allah said the Christians invented:")
                    ScriptureQuote(quran: "57:27", words: 18...22)

                    ScriptureQuote(quran: "5:87")

                    ArticleParagraph(verbatim: "When three men resolved to pray all night, fast every day, and never marry, the Prophet (peace be upon him) said:")
                    ScriptureQuote(hadith: "bukhari:5063", cite: "Sahih al-Bukhari 5063", arabic: 105...124, english: 113...161)
                }

                Section(header: ArticleHeader("6. THE SHAYKH IS NOT ABOVE THE TEXT")) {
                    ArticleParagraph(articleMarkdown: "The orders teach that the disciple must be before his shaykh “like a corpse in the hands of its washer,” and that the shaykh’s unveilings (**kashf (كَشف)**, from ك-ش-ف, to uncover) are a source of knowledge beside revelation. Allah described people who gave their scholars that place:")
                    ScriptureQuote(quran: "9:31", words: 0...6)

                    ScriptureQuote(quran: "7:3")

                    ArticleParagraph(verbatim: "Revelation ended with the Prophet (peace be upon him). No dream, vision, or intuition of any shaykh adds to it or overrides it.")
                }

                Section(header: ArticleHeader("7. ALLAH IS NOT HIS CREATION")) {
                    ArticleParagraph(verbatim: "The doctrines of Hulool and waHdat al-wujood, associated with al-Hallaaj (d. 309 AH) and Ibn Arabi (d. 638 AH), say that Allah dwells in creation or that everything is Him. This is not Islam by any school. Allah is the Creator, separate from and above His creation, and nothing is like Him:")
                    ScriptureQuote(quran: "42:11", words: 13...18)

                    ScriptureQuote(quran: "112:1-4")

                    ScriptureQuote(quran: "7:54", words: 0...13)
                    ArticleTreeCard("Two doctrines the Salaf never knew", note: "Not Islam by any school. Allah is the Creator, separate from and above His creation, and nothing is like Him.", branches: [
                        ArticleBranch("Hulool", arabic: "حُلُول", "That Allah dwells in creation."),
                        ArticleBranch("WaHdat al-wujood", arabic: "وَحدَة الوُجُود", "The oneness of being: that everything is Him."),
                    ])

                    ArticleParagraph(verbatim: "His nearness to His servants never means mixing with them: He is above His Throne and near to those who call on Him in a way that befits Him. In this ayah Ibn Kathir explains the “We” as His angels, who are nearer to a man than his jugular vein, as in the ayah of the dying man (Quran 56:85), and notes that there is no need to explain it away as knowledge, since indwelling is excluded by consensus (Tafsir Ibn Kathir, on 50:16):")
                    ScriptureQuote(quran: "50:16")

                    ScriptureQuote(quran: "56:85")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Is all taSawwuf condemned?**")
                        ArticleParagraph(verbatim: "No, and fairness is part of the religion. Ibn Taymiyyah (may Allah have mercy on him) gives the balanced verdict in Majmoo‘ al-Fataawa (11/16-18): the early ascetics were people striving in the obedience of Allah as others strove, some of them foremost and drawn near, some moderate, and among both kinds were those who erred in their striving and those who sinned and repented or did not; so the truth is neither to accept everything called Sufism nor to condemn everyone called a Sufi. Adh-Dhahabi honours al-FuDayl ibn IyaaD, Ibrahim ibn Adham, and al-Junayd in Siyar A‘laam an-Nubalaa’ as imams of worship and the Sunnah, and al-Junayd’s own words about the Sunnah were quoted above. The criterion is not the name but the Sunnah: what agrees with the Book and the Sunnah is accepted, whoever said it, and what opposes them is rejected, whoever said it.")

                        ArticleParagraph(articleMarkdown: "**Were Ibn Taymiyyah, Ibn al-Qayyim, or an-Nawawi Sufis?**")
                        ArticleParagraph(verbatim: "None of them took a Tareeqah, gave bay‘ah to a shaykh, or practised the rites of the orders. Ibn al-Qayyim’s Madaarij as-Saalikeen is a commentary on Manaazil as-Saa’ireen of Abu Isma‘il al-Harawi (d. 481 AH), a Hanbali of Herat who defended the creed of the Salaf; Ibn al-Qayyim praises him where he is right and corrects him openly where his expressions slip toward fana’ (فَنَاء, the passing away of the self) and ittiHaad (إِتِّحَاد, union with Allah), saying:")
                        ScriptureQuote(text: "“Shaykh al-Islam is beloved to us, but the truth is more beloved to us than him” (Ibn al-Qayyim, Madaarij as-Saalikeen 2/38).", arabic: "شَيخُ الإِسلَامِ حَبِيبٌ إِلَينَا، وَالحَقُّ أَحَبُّ إِلَينَا مِنهُ", dimmed: true)

                        ArticleParagraph(verbatim: "Ibn Taymiyyah wrote on the stations of the heart, on the awliyaa’, and on the errors of the orders in the same volumes in which he defended the early ascetics. An-Nawawi wrote Riyad as-Salihin and al-Adhkaar to return remembrance and conduct to the texts. These scholars took the science of the heart from the Quran and the Sunnah and judged the Sufis by them; that is not membership of an order.")

                        ArticleParagraph(articleMarkdown: "**Is iHsaan and purifying the soul (tazkiyah) Sufism?**")
                        ArticleParagraph(articleMarkdown: "**IHsaan (إِحسَان)**, from ح-س-ن, to do a thing well and beautifully, is what the Prophet (peace be upon him) defined as worshipping Allah as though you see Him; **tazkiyah (تَزكِيَة)**, from ز-ك-و, to grow and to be purified, is the purifying of the soul. Both are Islam itself. Allah made purification one of the purposes of sending the Messenger (peace be upon him):")
                        ScriptureQuote(quran: "2:151")

                        ArticleParagraph(verbatim: "He declared success for the one who purifies his soul (Quran 91:9-10, quoted above), and the Prophet (peace be upon him) defined iHsaan in the hadith of Jibril (Sahih Muslim 8, quoted below). Whoever wants tazkiyah has it in the Quran, the prayer, the fast, dhikr as taught, and the company of the righteous, and he needs no order to reach it.")

                        ArticleParagraph(articleMarkdown: "**Is gathering for dhikr an innovation?**")
                        ArticleParagraph(verbatim: "Gathering to learn, to recite, and to remember Allah as He is remembered in the Sunnah is beloved to Allah. The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "muslim:2700a", cite: "Sahih Muslim 2700", arabic: 42...60, english: 25...62)

                        ArticleParagraph(verbatim: "What is rejected is the invented form: chanting in unison, counted formulas assigned by a shaykh, swaying, drums, and the belief that these are the path. That is exactly what Ibn Mas‘ud (may Allah be pleased with him) denounced in Kufah (Sunan ad-Darimi 206, quoted in section 4): the men in those circles were counting Allahu Akbar, la ilaaha illallah, and SubHaanAllah a hundred times each on pebbles, words of truth, and he still called it a door of misguidance because the form was not from the Prophet (peace be upon him). When they protested that they had intended only good, he answered that many who intend good never reach it.")

                        ArticleParagraph(articleMarkdown: "**Are prayer beads allowed?**")
                        ArticleParagraph(verbatim: "The Sunnah is to count on the fingers. The Prophet (peace be upon him) commanded the believing women to keep up the takbeer, taqdees, and tahleel and:")
                        ScriptureQuote(hadith: "abudawud:1501", cite: "Sunan Abi Dawud 1501; graded hasan by al-Albani", arabic: 30...35, english: 34...51)

                        ArticleParagraph(verbatim: "Ibn Taymiyyah held that counting on the fingers is the Sunnah, that counting with date stones or pebbles is good, and that a string of beads is permissible and not disliked when the intention is sound, though some of the scholars disliked it (Majmoo‘ al-Fataawa, vol. 22). What is rejected is making the beads a badge of the order, or a thing worn for show.")

                        ArticleParagraph(articleMarkdown: "**Do the awliyaa’ have karaamaat, and may we ask them for help?**")
                        ArticleParagraph(verbatim: "They may have karaamaat, as shown above from the Quran and the Sahih. Allah tells of the one who brought the throne of the queen of Saba’ to Sulayman:")
                        ScriptureQuote(quran: "27:40", words: 0...13)

                        ArticleParagraph(verbatim: "But a karaamah (كَرَامَة, from ك-ر-م, honour: an honour Allah grants a righteous believer without his asking) gives the servant no share in what belongs to Allah. The dead do not hear the callers, and they will disown those who called them (Quran 35:14 and 46:5-6, quoted in section 2). Calling upon a dead wali for a need is the shirk of the Arabs who said “that they may bring us nearer to Allah” (Quran 39:3, quoted in section 2); asking a living, present, able person for what he can do is permitted, and asking a righteous living person to supplicate for you is what Umar did with al-Abbas (Sahih al-Bukhari 1010, quoted in section 2).")

                        ArticleParagraph(articleMarkdown: "**May we seek blessing from a shaykh’s body, clothes, or grave?**")
                        ArticleParagraph(verbatim: "Tabarruk with the person was specific to the Prophet (peace be upon him) in his lifetime: when he shaved his head at Mina, the Companions took his hair, and Abu Talhah was the first to receive it (Sahih al-Bukhari 171; Sahih Muslim 1305). They did not do this with Abu Bakr, Umar, Uthman, or Ali, who were the best of people after him, and ash-ShaaTibi notes in al-I‘tiSaam that this leaving was an agreement among them that such things belonged to the Prophet alone. As for graves, the Prophet (peace be upon him) forbade taking them as places of worship five days before his death (Sahih Muslim 532, quoted in section 3), and Ibn Taymiyyah explains in IqtiDaa’ aS-SiraaT al-Mustaqeem that seeking blessing at graves is the road to worshipping their occupants.")
                        ScriptureQuote(hadith: "bukhari:171", cite: "Sahih al-Bukhari 171", arabic: 21...38, english: 0...18)
                        ScriptureQuote(hadith: "muslim:1305a", cite: "Sahih Muslim 1305", arabic: 18...52, english: 10...70)

                        ArticleParagraph(articleMarkdown: "**Is the division into sharee‘ah, Tareeqah, and Haqeeqah valid?**")
                        ArticleParagraph(articleMarkdown: "No. The three words are Arabic: **sharee‘ah (شَرِيعَة)**, from ش-ر-ع, is the path to water, and so the revealed law; **Tareeqah (طَرِيقَة)** is a road; and **Haqeeqah (حَقِيقَة)**, from ح-ق-ق, is the reality of a thing. But dividing the religion into an outer law for the common people, an order for the disciple, and an inner reality above the law is an invention: Allah gave the Prophet (peace be upon him) one way and commanded him to follow it:")
                        ScriptureQuote(quran: "45:18")

                        ArticleParagraph(verbatim: "The Book was sent as a criterion over what preceded it (Quran 5:48), and there is no reality above it that frees anyone from it. The claim that the elite reach a Haqeeqah where the sharee‘ah no longer binds them is answered by the Prophet’s words to the three men who wanted more than his Sunnah: “Whoever turns away from my Sunnah is not of me” (Sahih al-Bukhari 5063, quoted in section 5). The sharee‘ah is the Haqeeqah, and the Tareeqah is the Sunnah.")
                        ScriptureQuote(quran: "5:48", words: 0...11)

                        ArticleParagraph(articleMarkdown: "**Was the Prophet created from light before everything else?**")
                        ArticleParagraph(verbatim: "No. Allah commanded him to say:")
                        ScriptureQuote(quran: "18:110", words: 0...10)

                        ArticleParagraph(verbatim: "The report attributed to Jabir, that the first thing Allah created was the light of your Prophet, has no known sound chain, and al-Albani declared it false, noting that the authentic hadith that the angels were created from light and Adam from what has been described to you (Sahih Muslim 2996) points to its falsehood (as-Silsilah as-Sahihah, under no. 458).")
                        ScriptureQuote(hadith: "muslim:2996", cite: "Sahih Muslim 2996", arabic: 34...48, english: 0...39)

                        ArticleParagraph(verbatim: "What the authentic Sunnah says is:")
                        ScriptureQuote(hadith: "abudawud:4700", cite: "Sunan Abi Dawud 4700; graded Sahih by al-Albani", arabic: 57...78, english: 44...77)

                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) is the best of creation, but he was created as a man, from the offspring of Adam, and his honour is in his servitude and his message, not in a light that would make him other than a man.")

                        ArticleParagraph(articleMarkdown: "**Is pledging bay‘ah to a shaykh required?**")
                        ArticleParagraph(verbatim: "No. In the Sunnah, bay‘ah is a pledge to the ruler to hear and obey in what is good. Ubaadah ibn aS-Saamit (may Allah be pleased with him) said:")
                        ScriptureQuote(hadith: "bukhari:7199", cite: "Sahih al-Bukhari 7199, Sahih Muslim 1709", arabic: 20...52, english: 0...77)

                        ArticleParagraph(verbatim: "There is no pledge to a shaykh in the Quran, in the Sunnah, or among the Companions. The only absolute following is of the Prophet (peace be upon him):")
                        ScriptureQuote(quran: "3:31", words: 0...10)

                        ArticleParagraph(articleMarkdown: "**Is fana’ or waHdat al-wujood part of Islam?**")
                        ArticleParagraph(verbatim: "No. The Creator is other than His creation; He originated everything, and nothing is like Him (Quran 42:11 and Surat al-Ikhlas, quoted in section 7):")
                        ScriptureQuote(quran: "6:101")

                        ArticleParagraph(verbatim: "The one who claims that his existence is Allah’s existence, or that he has passed away into Him, has denied the difference between the Creator and the created that every prophet was sent to teach. Ibn Taymiyyah refuted the people of ittiHaad at length, showing that their doctrine ends in declaring the idolaters right, since if everything is Him then nothing was ever worshipped but Him (Majmoo‘ al-Fataawa, vol. 2). Whoever is overcome by a state and says such a word without meaning it is excused for his state, but the state is not the path and the word is not the truth.")

                        ArticleParagraph(articleMarkdown: "**Is music in dhikr allowed?**")
                        ArticleParagraph(verbatim: "No. The Prophet (peace be upon him) counted instruments among the things people would try to make lawful (Sahih al-Bukhari 5590, cited in section 4), and Ibn Mas‘ud (may Allah be pleased with him) swore by Allah that the “amusement of speech” in this ayah is singing, as Ibn Kathir records in his tafsir:")
                        ScriptureQuote(quran: "31:6")

                        ArticleParagraph(verbatim: "If instruments are forbidden in leisure, they are further from being a means of worship. Dhikr in the Sunnah is with the tongue and the heart, in the words the Prophet (peace be upon him) taught, with dignity and without a drum.")
                        #if os(iOS)
                        ArticleFigureCard("sufiMiddle")
                        #endif
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Is all taSawwuf condemned?**")
                        ArticleParagraph(verbatim: "No, and fairness is part of the religion. Ibn Taymiyyah (may Allah have mercy on him) gives the balanced verdict in Majmoo‘ al-Fataawa (11/16-18): the early ascetics were people striving in the obedience of Allah as others strove, some of them foremost and drawn near, some moderate, and among both kinds were those who erred in their striving and those who sinned and repented or did not; so the truth is neither to accept everything called Sufism nor to condemn everyone called a Sufi. Adh-Dhahabi honours al-FuDayl ibn IyaaD, Ibrahim ibn Adham, and al-Junayd in Siyar A‘laam an-Nubalaa’ as imams of worship and the Sunnah, and al-Junayd’s own words about the Sunnah were quoted above. The criterion is not the name but the Sunnah: what agrees with the Book and the Sunnah is accepted, whoever said it, and what opposes them is rejected, whoever said it.")
                        #if os(iOS)
                        ArticleFigureCard("sufiMiddle")
                        #endif
                    }
                }

                Section(header: ArticleHeader("THE INVITATION")) {
                    ArticleParagraph(verbatim: "What is true in Sufism, sincerity, remembrance, weeping over sin, love of Allah and His Messenger, is all in the Sunnah already, without the additions. The books of Ibn al-Qayyim, especially Madaarij as-Saalikeen and al-Waabil aS-Sayyib, take the whole science of the heart and return it to the Quran and the Sunnah. The one who wants Allah finds Him on the road of His Messenger, and the Prophet (peace be upon him) said of that road, in the hadith qudsi:")
                    ScriptureQuote(hadith: "bukhari:7405", cite: "Sahih al-Bukhari 7405", arabic: 56...74, english: 74...120)
                    ArticleChecklist([
                        "Sincerity",
                        "Remembrance",
                        "Weeping over sin",
                        "Love of Allah and His Messenger",
                    ], title: "What is true in Sufism is all in the Sunnah already")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Purify the heart by the Sunnah, call upon Allah alone, leave the graves as the Prophet left them, and keep every shaykh beneath the text. That is the tazkiyah of the Salaf, and it needs no order.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Sufi / taSawwuf (صُوفِيّ / تَصَوُّف)**: from **Soof (صُوف)**, wool, after the coarse woollen garments worn by the early ascetics. Ibn Taymiyyah (may Allah have mercy on him) records that the name was not current in the first three generations, that the Sufis first appeared in Basrah, and that the first small lodge of the Sufis was built there by some of the companions of Abd al-WaaHid ibn Zayd, himself a companion of al-Hasan al-BaSri (Majmoo‘ al-Fataawa 11/5-7). He also shows why the other proposed origins fail the rules of Arabic derivation: the relative adjective from **aS-Suffah** (the poor Companions who lived in the Prophet’s mosque) would be Suffi, from **aS-Saff** (the first row in prayer) it would be Saffi, and from **aS-Safwah** (the elect) it would be Safawi; so the name goes back to wool. The Greek **sophia** (wisdom), which some later writers proposed, is not an Arabic root at all. Al-Qushayri, himself a Sufi, admits in ar-Risaalah that no analogy or derivation in the Arabic language supports the name and that it is rather like a nickname, and Ibn Khaldoon (al-Muqaddimah 1/611) judges wool the most likely origin. The Companions and the Taabi‘een never used the word; their names for the matter were faith, worship, and zuhd.")

                        ArticleParagraph(articleMarkdown: "**Zuhd (زُهد)**: from ز-ه-د, to turn away from a thing because one has no desire for it. True asceticism is not rags, hunger, or withdrawal from people; it is the heart’s freedom from the world. Ibn al-Qayyim relates from his teacher Ibn Taymiyyah that zuhd is to leave what does not benefit in the Hereafter, and wara‘ (scrupulousness) is to leave what one fears will harm there (Madaarij as-Saalikeen 2/12). The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "muslim:2956", cite: "Sahih Muslim 2956", arabic: 28...32, english: 0...12)
                        ScriptureQuote(hadith: "bukhari:6416", cite: "Sahih al-Bukhari 6416", arabic: 41...48, english: 14...26)

                        ArticleParagraph(articleMarkdown: "**Tareeqah (طَرِيقَة)**, pl. Turuq: “way,” from ط-ر-ق; in Sufi usage an organised order with its own chain of shaykhs, litany, and rites. The major orders and the men they are named after: the **Qaadiriyyah** after Abd al-Qaadir al-Jeelaani (d. 561 AH), a Hanbali preacher of Baghdad whose own book al-Ghunyah affirms the creed of the Salaf, and whose later followers went far beyond him; the **Rifaa‘iyyah** after Ahmad ar-Rifaa‘i (d. 578 AH); the **Shaadhiliyyah** after Abu al-Hasan ash-Shaadhili (d. 656 AH); the **Naqshbandiyyah** after Bahaa’ ad-Deen Naqshband (d. 791 AH); and the **Tijaaniyyah** after Ahmad at-Tijaani (d. 1230 AH). None of them existed in the three generations the Prophet (peace be upon him) called the best of people (Sahih al-Bukhari 2652), and a way to Allah that the best generations did not know is not the way of the Prophet (peace be upon him).")
                        ScriptureQuote(hadith: "bukhari:2652", cite: "Sahih al-Bukhari 2652", arabic: 29...37, english: 4...23)

                        ArticleParagraph(articleMarkdown: "**Shaykh / murshid (شَيخ / مُرشِد)**: the head of an order; murshid is from ر-ش-د, to guide aright. The orders make his word binding on the disciple. In Islam the only man who is followed absolutely is the Messenger (peace be upon him); everyone else is followed when he agrees with the Book and the Sunnah and left when he departs from them.")

                        ArticleParagraph(articleMarkdown: "**Murid (مُرِيد)**: “the one who wills,” from إِرَادَة: the disciple who has handed his will over to a shaykh.")

                        ArticleParagraph(articleMarkdown: "**Bay‘ah (بَيعَة)**: a pledge, from ب-ي-ع, to conclude a deal by clasping hands. In the Sunnah, bay‘ah is given to the Prophet (peace be upon him) and after him to the Muslim ruler, to hear and obey in what is good (Sahih al-Bukhari 7199, Sahih Muslim 1709); the orders moved it to the shaykh, with a rite of hand-clasping and a sworn litany.")

                        ArticleParagraph(articleMarkdown: "**Wird / awraad (وِرد / أَورَاد)**: a set daily portion of remembrance, from و-ر-د, to come down to water. Among the Salaf a man’s wird was his nightly portion of Quran and prayer; the orders assigned fixed formulas and counts composed by the shaykh.")

                        ArticleParagraph(articleMarkdown: "**HaDrah (حَضرَة)**: “presence”: the collective dhikr gathering of the orders, with swaying, drumming, and chanting in unison.")

                        ArticleParagraph(articleMarkdown: "**Sama‘ (سَمَاع)**: “listening”: dhikr with singing and instruments, often with dancing. The Prophet (peace be upon him) counted musical instruments among the things people would try to make lawful (Sahih al-Bukhari 5590, cited in section 4 above).")

                        ArticleParagraph(articleMarkdown: "**Wali / awliyaa’ (وَلِيّ / أَولِيَاء)**: from و-ل-ي, nearness and support. The Quran defines the awliyaa’ of Allah as every believer who fears Him (Quran 10:62-63, quoted in section 1 above), not a class of appointed saints. Ibn Taymiyyah’s book al-Furqaan bayna Awliyaa’ ar-RaHmaan wa Awliyaa’ ash-ShayTaan makes following the Sunnah the only test of wilaayah.")

                        ArticleParagraph(articleMarkdown: "**Karaamah (كَرَامَة)**: an honour that Allah grants a righteous servant, from ك-ر-م, nobility and generosity. Ahl as-Sunnah affirm karaamaat: the provision Maryam received in her prayer chamber, the People of the Cave who slept for centuries (Quran 18:9-26), the throne of the queen of Saba’ brought by one who had knowledge of the Scripture (Quran 27:40), and the light that went before Usayd ibn HuDayr and Abbaad ibn Bishr on a dark night (Sahih al-Bukhari 3805). Of Maryam, Allah said:")
                        ScriptureQuote(quran: "3:37", words: 9...33)
                        ScriptureQuote(quran: "18:25")
                        ScriptureQuote(hadith: "bukhari:3805", cite: "Sahih al-Bukhari 3805", arabic: 17...38, english: 0...29)

                        ArticleParagraph(verbatim: "A karaamah is a gift, not a rank; it proves nothing about a person unless he follows the Sunnah, and it never makes him someone to be called upon.")

                        ArticleParagraph(articleMarkdown: "**Fana’ / baqaa’ (فَنَاء / بَقَاء)**: “passing away” and “subsistence”: the claim that the self is annihilated in the witnessing of Allah until nothing but He is seen. Ibn Taymiyyah distinguishes three things called fana’: passing away from willing anything other than Allah, which is the state of the prophets and their followers; passing away from witnessing other than Him, which is a weakness that overcomes some worshippers and is not a goal; and the claim that nothing other than Him exists, which is the doctrine of Hulool and ittiHaad (Majmoo‘ al-Fataawa, vol. 10).")

                        ArticleParagraph(articleMarkdown: "**Hulool (حُلُول)**: “indwelling,” from ح-ل-ل, to alight in a place: the claim that Allah dwells in a creature. **IttiHaad (اتِّحَاد)**: “union”: the claim that the servant becomes one with Allah. **WaHdat al-wujood (وَحدَة الوُجُود)**: “the oneness of existence”: the doctrine of Ibn Arabi (d. 638 AH) that the existence of creation is the very existence of the Creator. Al-Hallaaj (d. 309 AH) was executed in Baghdad for heresy; the words “Ana al-Haqq” (I am the Truth) are attributed to him. Ibn Taymiyyah refuted this doctrine at length (Majmoo‘ al-Fataawa, vol. 2), and section 7 below answers it from the Quran.")

                        ArticleParagraph(articleMarkdown: "**QuTb / ghawth / abdal (قُطب / غَوث / أَبدَال)**: “axis,” “succour,” and “substitutes”: in the orders, a hidden hierarchy of saints who are said to govern the world, the ghawth being the one people cry to for help. Ibn Taymiyyah says that the names ghawth, awtaad, aqTaab, and nujabaa’ are found neither in the Book of Allah nor in any report from the Prophet (peace be upon him), and that the one term with a report behind it, the abdal, rests on a chain that is not established (Majmoo‘ al-Fataawa, vol. 11); Ibn al-Qayyim rules that the hadiths of the abdal, aqTaab, aghwaath, nuqabaa’, nujabaa’, and awtaad are all baseless attributions to the Messenger of Allah (al-Manaar al-Muneef). No creature governs the world; that belongs to Allah alone.")

                        ArticleParagraph(articleMarkdown: "**Kashf (كَشف)**: “unveiling”: an inspiration or vision claimed as a source of knowledge. Revelation ended with the last of the prophets (Quran 33:40), and no kashf is a proof in the religion; it is judged by the texts, never the reverse.")
                        ScriptureQuote(quran: "33:40", words: 7...11)

                        ArticleParagraph(articleMarkdown: "**Khalwah (خَلوَة)**: “seclusion”: a retreat, often of forty days, in a cell with fasting and litanies set by the shaykh. The retreat of the Sunnah is i‘tikaaf in the mosque, which the Prophet (peace be upon him) practised in the last ten nights of Ramadan until he died (Sahih al-Bukhari 2026).")
                        ScriptureQuote(hadith: "bukhari:2026", cite: "Sahih al-Bukhari 2026", arabic: 29...48, english: 5...31)

                        ArticleParagraph(articleMarkdown: "**Sharee‘ah / Tareeqah / Haqeeqah (شَرِيعَة / طَرِيقَة / حَقِيقَة)**: the claimed three levels of the religion: the outer law, the Sufi path, and the inner reality that the elite reach. Answered under Common Questions above.")

                        ArticleParagraph(articleMarkdown: "**IHsaan (إِحسَان)**: “doing well,” from ح-س-ن, beauty and excellence; the third level of the religion in the hadith of Jibril, after Islam and iman. The Prophet (peace be upon him) defined it:")
                        ScriptureQuote(hadith: "muslim:8a", cite: "Sahih Muslim 8a", arabic: 297...307, english: 470...489)

                        ArticleParagraph(verbatim: "This is the real spiritual path: worship with the presence of the heart, inside the sharee‘ah, needing no order.")
                    }
                }

                ArticleSourcesSection(article: "SufismAnswerView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Answering Sufism")
        .englishArticle().selectableArticleList(article: "SufismAnswerView")
    }
}

struct ShiaAnswerView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: the Shia claim that Ali was appointed by divine text, that the imams are infallible, and that the Companions betrayed the Prophet. The Quran praises the Companions, Ali himself ranked Abu Bakr and Umar above himself, and the imamate is found nowhere among the pillars of Islam.")
                    #if os(iOS)
                    ArticleFigureCard("shiaYears")
                    #endif
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("WHO ARE THE SHIA?")) {
                        ArticleParagraph(articleMarkdown: "**Shia (شِيعَة)** means “party”: the party of Ali. The largest group, the **Twelvers (الِاثنَا عَشَرِيَّة)**, hold that the Prophet (peace be upon him) appointed Ali as his successor by explicit command, that Ali and eleven of his descendants are infallible imams appointed by Allah, that belief in the imamate is a pillar of the religion, that the twelfth imam went into hiding in 260 AH and is still alive, and that most of the Companions, above all Abu Bakr, Umar, and A’ishah, betrayed the Prophet after his death. From these beliefs came the cursing of the Companions, the wailing and self-beating of Ashura, the shrines, temporary marriage (**mut‘ah**), and **taqiyyah**, concealing one’s belief.")
                        ArticleTableCard("Twelver beliefs and their answers", columns: ["The Twelvers hold", "The answer"], rows: [
                            ["The Prophet ﷺ appointed Ali by explicit command", "Ali pledged allegiance to Abu Bakr, then Umar, then Uthman"],
                            ["Ali and eleven of his descendants are infallible imams", "No one after the Prophet ﷺ is infallible"],
                            ["Belief in the imamate is a pillar of the religion", "It is in neither the Quran nor the Sunnah"],
                            ["The twelfth imam went into hiding in 260 AH and is still alive", "A hidden imam has no basis in any text"],
                            ["Most of the Companions betrayed the Prophet ﷺ after his death", "Allah declared Himself pleased with the Companions"],
                        ])

                        ArticleParagraph(articleMarkdown: "**Shia (شِيعَة)** means a party or a body of followers, from the root ش-ي-ع, to follow, spread, and support. The Quran uses the word for those who follow a man upon his way, saying of Ibrahim that he was of the party of Nuh, and for the sects into which people split (Quran 6:159):")
                        ScriptureQuote(quran: "37:83")

                        ScriptureQuote(quran: "6:159")

                        ArticleParagraph(articleMarkdown: "Historically, **Shee‘at Ali**, the party of Ali, was the body of Muslims who stood with Ali (may Allah be pleased with him) at Siffeen in 37 AH; it was an alignment in a dispute among Muslims, not a creed, and the Companions who fought beside him, such as Ammar ibn Yasir, whom Umar had appointed governor of Kufah (Sahih al-Bukhari 755), had given bay‘ah to Abu Bakr and Umar and honoured them as Ali did. Only later did the name narrow to those who held that Ali had been appointed by divine text and that whoever preceded him had wronged him.")
                        ScriptureQuote(hadith: "bukhari:755", cite: "Sahih al-Bukhari 755", arabic: 17...31, english: 0...19)

                        ArticleParagraph(verbatim: "In the first sense, Ahl as-Sunnah are the true partisans of Ali. They love him and his household because the Prophet (peace be upon him) loved them; they love those whom the Prophet and Ali loved, Abu Bakr, Umar, Uthman, A’ishah, and the rest of the Companions; and they do not hate anyone whom the two of them loved. Ali’s own conduct toward Abu Bakr, Umar, and Uthman is set out in section 2 below. A love of Ali that requires hatred of those he loved is not his party. The party that Allah calls successful is defined by faith and by loyalty to Allah and His Messenger, and every Companion and every member of the household is inside it:")
                        ScriptureQuote(quran: "58:22", words: 37...50)

                        ArticleParagraph(articleMarkdown: "The Salaf called those who reject the Companions the **RaafiDah (الرَّافِضَة)**, “the rejecters,” from ر-ف-ض, to cast off. The name goes back to Zayd ibn Ali ibn al-Husayn (may Allah have mercy on him), the grandson of al-Husayn, who rose against the Umayyads in Kufah in 122 AH. Those who had gathered to him demanded that he disavow Abu Bakr and Umar; he refused and asked Allah’s mercy on them, so they deserted him, and he said, “You have rejected me” (rafaDtumooni). Those who stayed with him became the **Zaydiyyah**, and those who left became the RaafiDah. Ibn Taymiyyah (Minhaaj as-Sunnah 1/34–35) and Ibn Kathir (al-Bidaayah wan-Nihaayah 13/106–107, events of 122 AH) record the story, ash-Shahrastaani (al-Milal wan-NiHal 1/155) records that they cast him off when they learned that he would not disavow the two shaykhs, and al-Ash‘ari (Maqaalaat al-Islaamiyyeen, p. 16) records that the name was given for their rejection of the caliphates of Abu Bakr and Umar. From then on the Salaf counted honouring the Companions and the Ahlul Bayt (أَهل البَيت, the people of the House: the Prophet’s household and family) together as a mark of the Sunnah, and rejecting the Companions as the mark of the RaafiDah.")
                        ArticleTimelineCard([
                            ArticleMoment("37 AH", "**Shee‘at Ali** stand with Ali at Siffeen", "An alignment in a dispute among Muslims, not a creed. Only later did the name narrow to those who held that Ali had been appointed by divine text."),
                            ArticleMoment("122 AH", "Zayd ibn Ali rises in Kufah", "He refused to disavow Abu Bakr and Umar. Those who deserted him became the **RaafiDah**, “the rejecters”; those who stayed with him, the **Zaydiyyah**."),
                            ArticleMoment("260 AH", "The twelfth imam", "The Twelvers hold that he went into hiding in this year and is still alive."),
                        ], title: "The names and their dates")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("WHO ARE THE SHIA?")) {
                        ArticleParagraph(articleMarkdown: "**Shia (شِيعَة)** means “party”: the party of Ali. The largest group, the **Twelvers (الِاثنَا عَشَرِيَّة)**, hold that the Prophet (peace be upon him) appointed Ali as his successor by explicit command, that Ali and eleven of his descendants are infallible imams appointed by Allah, that belief in the imamate is a pillar of the religion, that the twelfth imam went into hiding in 260 AH and is still alive, and that most of the Companions, above all Abu Bakr, Umar, and A’ishah, betrayed the Prophet after his death. From these beliefs came the cursing of the Companions, the wailing and self-beating of Ashura, the shrines, temporary marriage (**mut‘ah**), and **taqiyyah**, concealing one’s belief.")
                        ArticleTableCard("Twelver beliefs and their answers", columns: ["The Twelvers hold", "The answer"], rows: [
                            ["The Prophet ﷺ appointed Ali by explicit command", "Ali pledged allegiance to Abu Bakr, then Umar, then Uthman"],
                            ["Ali and eleven of his descendants are infallible imams", "No one after the Prophet ﷺ is infallible"],
                            ["Belief in the imamate is a pillar of the religion", "It is in neither the Quran nor the Sunnah"],
                            ["The twelfth imam went into hiding in 260 AH and is still alive", "A hidden imam has no basis in any text"],
                            ["Most of the Companions betrayed the Prophet ﷺ after his death", "Allah declared Himself pleased with the Companions"],
                        ])

                        ArticleParagraph(verbatim: "Ahl as-Sunnah are the true partisans of Ali. They love him and his household, the Ahlul Bayt (أَهل البَيت, the people of the House), because the Prophet (peace be upon him) loved them; they love those whom the Prophet and Ali loved, Abu Bakr, Umar, Uthman, A’ishah, and the rest of the Companions; and they do not hate anyone whom the two of them loved. Ali’s own conduct toward Abu Bakr, Umar, and Uthman is set out in section 2 below. A love of Ali that requires hatred of those he loved is not his party. The party that Allah calls successful is defined by faith and by loyalty to Allah and His Messenger, and every Companion and every member of the household is inside it:")
                        ScriptureQuote(quran: "58:22", words: 37...50)
                    }
                }

                Section(header: ArticleHeader("1. ALLAH PRAISED THE COMPANIONS")) {
                    ArticleRootCard("sahabah")
                    ArticleParagraph(verbatim: "Allah (Glorified and Exalted be He) declared Himself pleased with the Companions, in verses revealed while they were alive, knowing what they would do:")
                    ScriptureQuote(quran: "9:100", words: 0...12)

                    ScriptureQuote(quran: "48:18")

                    ScriptureQuote(quran: "48:29", words: 0...17)

                    ArticleParagraph(verbatim: "Then He made a share of the war spoils for “those who came after them,” on the condition that they pray for the Companions and bear no resentment toward them (Quran 59:10). The Prophet (peace be upon him) said:")
                    ScriptureQuote(hadith: "bukhari:3673", cite: "Sahih al-Bukhari 3673, Sahih Muslim 2541", arabic: 31...46, english: 4...40)

                    ScriptureQuote(hadith: "muslim:2531", cite: "Sahih Muslim 2531", arabic: 128...137, english: 177...206)

                    ArticleParagraph(verbatim: "A claim that these people apostatised is a claim that Allah praised apostates and the Prophet left his religion in the hands of traitors. It is a claim against Allah and His Messenger before it is a claim against the Companions.")
                    ArticleChainDiagram([
                        ArticleChainLink("Allah declared Himself pleased with the Companions", "in verses revealed while they were alive, knowing what they would do"),
                        ArticleChainLink("A claim that they apostatised", "is a claim that Allah praised apostates and the Prophet ﷺ left his religion in the hands of traitors"),
                        ArticleChainLink("A claim against Allah and His Messenger", "before it is a claim against the Companions"),
                    ], caption: "Where the claim against the Companions leads")
                }

                Section(header: ArticleHeader("2. ALI HIMSELF ON ABU BAKR AND UMAR")) {
                    ArticleParagraph(verbatim: "The Prophet (peace be upon him) ordered Abu Bakr, and no one else, to lead the prayer in his final illness, repeating the order three times (Sahih al-Bukhari 664, Sahih Muslim 418), and said from the pulpit:")
                    ScriptureQuote(hadith: "bukhari:3654", cite: "Sahih al-Bukhari 3654, Sahih Muslim 2382", arabic: 93...111, english: 91...137)
                    ScriptureQuote(hadith: "bukhari:664", cite: "Sahih al-Bukhari 664, Sahih Muslim 418", arabic: 32...85, english: 16...109)

                    ArticleParagraph(verbatim: "Ali’s own son, Muhammad ibn al-Hanafiyyah, asked him who the best of people was after the Messenger of Allah. Ali said:")
                    ScriptureQuote(hadith: "bukhari:3671", cite: "Sahih al-Bukhari 3671", arabic: 31...53, english: 19...49)

                    ArticleParagraph(verbatim: "Ali gave his daughter Umm Kulthoom, the granddaughter of the Prophet (peace be upon him), in marriage to Umar (Sahih al-Bukhari 2881; Sunan an-Nasa’i 1978), and had sons named Umar and Uthman and a third known as Abu Bakr, as the Shia biographers themselves record (al-Mufeed, al-Irshaad 1/354). A man does not marry his daughter to the one who “usurped” his right and name his children after his enemies.")
                    ScriptureQuote(hadith: "bukhari:2881", cite: "Sahih al-Bukhari 2881", arabic: 15...57, english: 0...48)
                    ScriptureQuote(hadith: "nasai:1978", cite: "Sunan an-Nasa’i 1978; graded Sahih by al-Albani", arabic: 34...65, english: 38...83)
                    ArticleChecklist([
                        "He ranked Abu Bakr and Umar above himself",
                        "He gave his daughter Umm Kulthoom in marriage to Umar",
                        "He named three of his own sons Abu Bakr, Umar, and Uthman",
                        "He pledged allegiance to Abu Bakr, then Umar, then Uthman, and served under them",
                    ], title: "Ali’s own conduct toward Abu Bakr, Umar, and Uthman")
                    #if os(iOS)
                    ArticleFigureCard("caliphYears")
                    #endif
                    #if os(iOS)
                    ArticleFigureCard("aliChildren")
                    #endif
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("3. THE IMAMATE IS NOT A PILLAR")) {
                        ArticleParagraph(verbatim: "If belief in twelve imams were the greatest pillar of the religion, it would be the clearest thing in the Quran and the Sunnah. It is in neither. The Prophet (peace be upon him) counted the pillars:")
                        ScriptureQuote(hadith: "bukhari:8", cite: "Sahih al-Bukhari 8, Sahih Muslim 16", arabic: 33...53, text: "“Islam is based on (the following) five (principles): To testify that none has the right to be worshipped but Allah and Muhammad is Allah's Messenger (ﷺ). To offer the (compulsory congregational) prayers dutifully and perfectly. To pay Zakaat (i.e. obligatory charity). To perform Hajj. (i.e. Pilgrimage to Mecca) To observe fast during the month of Ramadan”")

                        ArticleParagraph(verbatim: "And when Jibril asked him about faith, he counted six things (Sahih Muslim 8), none of them an imam. Allah completed the religion (Quran 5:3) without a word about it.")
                        ScriptureQuote(hadith: "muslim:8a", cite: "Sahih Muslim 8a", arabic: 267...284, english: 399...442)

                        ScriptureQuote(quran: "5:3", words: 39...49)

                        ArticleParagraph(verbatim: "As for the hadith of Ghadeer Khumm, the Prophet (peace be upon him) said there, on the way back from the Farewell Hajj after complaints against Ali from the army of Yemen:")
                        ScriptureQuote(hadith: "tirmidhi:3713", cite: "Jami‘ at-Tirmidhi 3713; graded Sahih by al-Albani", arabic: 40...44, english: 4...14)

                        ArticleParagraph(articleMarkdown: "**Mawla** means beloved, ally, and supporter, the sense in which Allah is the mawla of the believers (Quran 47:11); it is not the word for ruler, and it was said to defend Ali’s honour, not to appoint him. In the same sermon the Prophet (peace be upon him) commanded holding fast to the Book of Allah and reminded the people of the rights of his household (Sahih Muslim 2408), which Ahl as-Sunnah do. If it had been an appointment, the Companions at Saqeefah would have raised it, and Ali, who was not among them there (Sahih al-Bukhari 6830), would have pressed it afterwards; instead he pledged allegiance to Abu Bakr, then Umar, then Uthman, and served under them.")
                        ScriptureQuote(hadith: "bukhari:6830", cite: "Sahih al-Bukhari 6830", arabic: 499...532, english: 869...912)
                        ArticleVersus(ArticleVersus.Side("“Mawla” does not mean", caption: "Ruler. The word was not said to appoint Ali."),
                                      ArticleVersus.Side("“Mawla” means", caption: "Beloved, ally, and supporter. At Ghadeer Khumm it was said to defend Ali’s honour."), quranic: false, correct: .right)
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("3. THE IMAMATE IS NOT A PILLAR")) {
                        ArticleParagraph(verbatim: "If belief in twelve imams were the greatest pillar of the religion, it would be the clearest thing in the Quran and the Sunnah. It is in neither. The Prophet (peace be upon him) counted the pillars:")
                        ScriptureQuote(hadith: "bukhari:8", cite: "Sahih al-Bukhari 8, Sahih Muslim 16", arabic: 33...53, text: "“Islam is based on (the following) five (principles): To testify that none has the right to be worshipped but Allah and Muhammad is Allah's Messenger (ﷺ). To offer the (compulsory congregational) prayers dutifully and perfectly. To pay Zakaat (i.e. obligatory charity). To perform Hajj. (i.e. Pilgrimage to Mecca) To observe fast during the month of Ramadan”")

                        ArticleParagraph(verbatim: "And when Jibril asked him about faith, he counted six things (Sahih Muslim 8), none of them an imam. Allah completed the religion (Quran 5:3) without a word about it.")
                        ScriptureQuote(hadith: "muslim:8a", cite: "Sahih Muslim 8a", arabic: 267...284, english: 399...442)

                        ScriptureQuote(quran: "5:3", words: 39...49)

                        ArticleParagraph(verbatim: "As for the hadith of Ghadeer Khumm, the Prophet (peace be upon him) said there, on the way back from the Farewell Hajj after complaints against Ali from the army of Yemen:")
                        ScriptureQuote(hadith: "tirmidhi:3713", cite: "Jami‘ at-Tirmidhi 3713; graded Sahih by al-Albani", arabic: 40...44, english: 4...14)

                        ArticleParagraph(articleMarkdown: "**Mawla** means beloved, ally, and supporter; it is not the word for ruler, and it was said to defend Ali’s honour, not to appoint him. If it had been an appointment, the Companions at Saqeefah would have raised it, and Ali would have pressed it afterwards; instead he pledged allegiance to Abu Bakr, then Umar, then Uthman, and served under them.")
                        ArticleVersus(ArticleVersus.Side("“Mawla” does not mean", caption: "Ruler. The word was not said to appoint Ali."),
                                      ArticleVersus.Side("“Mawla” means", caption: "Beloved, ally, and supporter. At Ghadeer Khumm it was said to defend Ali’s honour."), quranic: false, correct: .right)
                    }
                }

                Section(header: ArticleHeader("4. NOBODY IS INFALLIBLE AFTER THE PROPHET")) {
                    ArticleParagraph(verbatim: "The Quran addresses even the Prophet (peace be upon him) with correction:")
                    ScriptureQuote(quran: "80:1-2")

                    ScriptureQuote(quran: "66:1")

                    ArticleParagraph(verbatim: "If the Messenger is corrected by revelation, no one after him is infallible; Ali said of himself, “I am only a man among the Muslims” (Sahih al-Bukhari 3671, quoted in section 2). And the idea of a hidden imam, alive for over a thousand years and needed by the religion yet absent from it, has no basis in any text.")
                }

                Section(header: ArticleHeader("5. AA’ISHAH, THE MOTHER OF THE BELIEVERS")) {
                    ArticleParagraph(verbatim: "Allah declared the innocence of A’ishah (may Allah be pleased with her) in ten verses of Surat an-Noor (24:11-20) when the hypocrites slandered her, and a few verses later, in words the commentators explain as revealed about her, said:")
                    ScriptureQuote(quran: "24:26", words: 8...15)

                    ScriptureQuote(quran: "24:11")

                    ScriptureQuote(quran: "33:6", words: 0...6)

                    ArticleParagraph(verbatim: "The Prophet (peace be upon him) died in her house, on her day, leaning against her chest (Sahih al-Bukhari 4449). Whoever curses her curses the mother of the believers, and whoever slanders her has opposed the Quran.")
                    ScriptureQuote(hadith: "bukhari:4449", cite: "Sahih al-Bukhari 4449", arabic: 28...55, english: 0...42)
                }

                Section(header: ArticleHeader("6. FATIMAH AND THE INHERITANCE")) {
                    ArticleParagraph(verbatim: "The Shia say Abu Bakr wronged Fatimah (may Allah be pleased with her) over the land of Fadak. Abu Bakr applied the Prophet’s own words:")
                    ScriptureQuote(hadith: "bukhari:6725", cite: "Sahih al-Bukhari 6725, Sahih Muslim 1759", arabic: 57...87, english: 49...98)

                    ArticleParagraph(verbatim: "Ali and al-Abbas later confirmed to Umar that they knew the Prophet had said this, and when Ali became caliph he did not distribute Fadak as inheritance either. Abu Bakr followed the Sunnah, and Fatimah, a human being, was hurt; the Sunnah is not overturned by that.")
                    #if os(iOS)
                    ArticleFigureCard("propheticFamily")
                    #endif
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("7. MUT‘AH, WAILING, AND TAQIYYAH")) {
                        ArticleParagraph(verbatim: "Temporary marriage was forbidden by the Prophet (peace be upon him), and the narrator of its prohibition is Ali himself:")
                        ScriptureQuote(hadith: "bukhari:5115", cite: "Sahih al-Bukhari 5115, Sahih Muslim 1407", arabic: 32...46, english: 5...21)

                        ArticleParagraph(verbatim: "The self-beating and wailing of Ashura for al-Husayn (may Allah be pleased with him), whose martyrdom Ahl as-Sunnah grieve as a crime and a tragedy, is what the Prophet (peace be upon him) disowned:")
                        ScriptureQuote(hadith: "bukhari:1294", cite: "Sahih al-Bukhari 1294, Sahih Muslim 103", arabic: 29...38, english: 4...27)

                        ArticleParagraph(verbatim: "And the doctrine that concealing one’s belief is a virtue has no place in a religion whose Prophet and Companions proclaimed it under torture; the Quran allows hiding faith only under real compulsion (Quran 16:106).")
                        ArticleTableCard("Three practices and the texts", columns: ["Practice", "What the texts say"], rows: [
                            ["Mut‘ah", "Temporary marriage was forbidden by the Prophet ﷺ, and Ali himself narrates the prohibition"],
                            ["Wailing", "The self-beating and wailing of Ashura is what the Prophet ﷺ disowned"],
                            ["Taqiyyah", "The Quran allows hiding faith only under real compulsion (Quran 16:106)"],
                        ])
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("7. MUT‘AH, WAILING, AND TAQIYYAH")) {
                        ArticleParagraph(verbatim: "Temporary marriage was forbidden by the Prophet (peace be upon him), and the narrator of its prohibition is Ali himself:")
                        ScriptureQuote(hadith: "bukhari:5115", cite: "Sahih al-Bukhari 5115, Sahih Muslim 1407", arabic: 32...46, english: 5...21)

                        ArticleParagraph(verbatim: "The self-beating and wailing of Ashura for al-Husayn (may Allah be pleased with him), whose martyrdom Ahl as-Sunnah grieve as a crime and a tragedy, is what the Prophet (peace be upon him) disowned:")
                        ScriptureQuote(hadith: "bukhari:1294", cite: "Sahih al-Bukhari 1294, Sahih Muslim 103", arabic: 29...38, english: 4...27)

                        ArticleParagraph(verbatim: "And the doctrine that concealing one’s belief is a virtue has no place in a religion whose Prophet and Companions proclaimed it under torture; the Quran allows hiding faith only under real compulsion (Quran 16:106).")
                        ScriptureQuote(quran: "16:106", words: 6...11)
                        ArticleTableCard("Three practices and the texts", columns: ["Practice", "What the texts say"], rows: [
                            ["Mut‘ah", "Temporary marriage was forbidden by the Prophet ﷺ, and Ali himself narrates the prohibition"],
                            ["Wailing", "The self-beating and wailing of Ashura is what the Prophet ﷺ disowned"],
                            ["Taqiyyah", "The Quran allows hiding faith only under real compulsion (Quran 16:106)"],
                        ])
                    }
                }

                Section(header: ArticleHeader("8. THE QURAN IS PRESERVED")) {
                    ArticleParagraph(verbatim: "Some classical Twelver sources, including narrations in al-Kulayni’s al-Kaafi (2/634), claim the Quran was altered and that the true Quran is with the hidden imam. Ahl as-Sunnah reject this absolutely, and hold every Muslim, Sunni or Shia, to Allah’s promise:")
                    ScriptureQuote(quran: "15:9")

                    ArticleParagraph(verbatim: "The Quran the Shia recite is the same muSHaf Uthman sent to the cities, which shows that the claim is false even by their own practice.")
                    ArticleVersus(ArticleVersus.Side("Some classical Twelver sources", caption: "Including narrations in al-Kulayni’s al-Kaafi: they claim the Quran was altered and that the true Quran is with the hidden imam."),
                                  ArticleVersus.Side("Ahl as-Sunnah", caption: "Reject this absolutely and hold every Muslim to Allah’s promise (Quran 15:9). The Quran the Shia recite is the same muSHaf Uthman sent to the cities."), quranic: false, correct: .right)
                }

                // What the imams said about the RaafiDah (Abu, 2026-11-30: "Include Bukhari and Tirmidhi
                // and other statements about Shias"). Every statement checked against its printed source;
                // al-Bukhari's line has no و ("الجهمي الرافضي") in either edition, and Malik's words are
                // the Hilyah's, not Ibn Kathir's paraphrase of them.
                ArticleOnly(.long) {
                    Section(header: ArticleHeader("AL-BUKHARI AND THE IMAMS ON THE RAAFIDAH")) {
                        ArticleParagraph(articleMarkdown: "The imams of Ahl as-Sunnah spoke plainly about the **RaafiDah (الرَّافِضَة)**, the Shia who reject Abu Bakr and Umar (where the name comes from is told under WHO ARE THE SHIA? above). They also kept apart two things that are easily blurred: preferring Ali, which some of the early Muslims did, and rejecting the two shaykhs. Ibn Hajar draws the line:")
                        ScriptureQuote(text: "“Tashayyu‘ is love of Ali and preferring him over the Companions. Whoever puts him ahead of Abu Bakr and Umar is extreme in it and is called a RaafiDi; otherwise he is a Shee‘i. If cursing or open hatred is added, he is extreme in rafD” (Ibn Hajar, Hady as-Saari, p. 459).", arabic: "وَالتَّشَيُّعُ مَحَبَّةُ عَلِيٍّ وَتَقدِيمُهُ عَلَى الصَّحَابَةِ، فَمَن قَدَّمَهُ عَلَى أَبِي بَكرٍ وَعُمَرَ فَهُوَ غَالٍ فِي تَشَيُّعِهِ، وَيُطلَقُ عَلَيهِ رَافِضِيٌّ، وَإِلَّا فَشِيعِيٌّ، فَإِنِ انضَافَ إِلَى ذَلِكَ السَّبُّ أَوِ التَّصرِيحُ بِالبُغضِ فَغَالٍ فِي الرَّفضِ", dimmed: true)
                        ArticleParagraph(verbatim: "Imam al-Bukhari, the compiler of the Sahih, wrote in his book against the Jahmiyyah:")
                        ScriptureQuote(text: "“I do not care whether I pray behind the Jahmi, the RaafiDi, or behind the Jews and the Christians. They are not greeted with salaam, not visited when ill, not married, not taken as witnesses, and their slaughtered animals are not eaten” (al-Bukhari, Khalq Af‘aal al-Ibaad, p. 35).", arabic: "مَا أُبَالِي صَلَّيتُ خَلفَ الجَهمِيِّ الرَّافِضِيِّ أَم صَلَّيتُ خَلفَ اليَهُودِ وَالنَّصَارَى، وَلَا يُسَلَّمُ عَلَيهِم، وَلَا يُعَادُونَ، وَلَا يُنَاكَحُونَ، وَلَا يُشهَدُونَ، وَلَا تُؤكَلُ ذَبَائِحُهُم", dimmed: true)
                        ArticleParagraph(verbatim: "He meant two groups: right after it he relays Abd ar-RaHmaan ibn Mahdi, “they are two religions, the Jahmiyyah and the RaafiDiyyah.”")

                        ArticleParagraph(verbatim: "A generation before him, Sufyan ath-Thawri said of whoever claims that Ali had more right to the caliphate than Abu Bakr and Umar that")
                        ScriptureQuote(hadith: "abudawud:4630", cite: "Sunan Abi Dawud 4630; al-Albani: its chain to Sufyan is sahih", arabic: 14...39, english: 24...59)

                        ArticleParagraph(verbatim: "When a man who disparaged the Companions was mentioned to Imam Malik, he recited the end of Surah al-Fath, where Allah says that the Companions’ strength enrages the disbelievers (Quran 48:29), and said:")
                        ScriptureQuote(text: "“Whoever wakes with rage in his heart against any of the Companions of the Messenger of Allah ﷺ, the verse has struck him” (Abu Nu‘aym, Hilyat al-Awliya’ 6/327; al-Khallaal, as-Sunnah 760).", arabic: "مَن أَصبَحَ فِي قَلبِهِ غَيظٌ عَلَى أَحَدٍ مِن أَصحَابِ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ فَقَد أَصَابَتهُ الآيَةُ", dimmed: true)
                        ArticleParagraph(verbatim: "Asked about the RaafiDah by name, he said:")
                        ScriptureQuote(text: "“Do not speak with them and do not narrate from them, for they lie” (Malik, with its chain in Ibn Taymiyyah, Minhaaj as-Sunnah 1/59-60).", arabic: "لَا تُكَلِّمهُم، وَلَا تَروِ عَنهُم، فَإِنَّهُم يَكذِبُونَ", dimmed: true)

                        ArticleParagraph(verbatim: "Imam ash-Shafi‘i accepted the testimony of other people of desires who erred by interpretation (al-Umm 6/222), and singled these out:")
                        ScriptureQuote(text: "“I have not seen anyone among the people of desires more given to false testimony than the RaafiDah” (Ibn Abi Haatim, Adab ash-Shafi‘i, p. 187; al-KhaTeeb, al-Kifaayah, p. 126).", arabic: "لَم أَرَ أَحَدًا مِن أَصحَابِ الأَهوَاءِ أَشهَدَ بِالزُّورِ مِنَ الرَّافِضَةِ", dimmed: true)

                        ArticleParagraph(verbatim: "Imam Ahmad said who they are, and what reviling the Companions does to a man:")
                        ScriptureQuote(text: "“I asked my father: Who are the RaafiDah? He said: The one who reviles and curses Abu Bakr and Umar, may Allah have mercy on them both” (Abdullah ibn Ahmad, in al-Khallaal, as-Sunnah 777).", arabic: "قُلتُ لِأَبِي: مَنِ الرَّافِضَةُ؟ قَالَ: الَّذِي يَشتِمُ وَيَسُبُّ أَبَا بَكرٍ وَعُمَرَ رَحِمَهُمَا اللَّهُ", dimmed: true)
                        ScriptureQuote(text: "“I asked Abu Abdillah about one who reviles Abu Bakr, Umar and A’ishah. He said: I do not consider him to be upon Islam” (al-Marroodhi, in al-Khallaal, as-Sunnah 779).", arabic: "سَأَلتُ أَبَا عَبدِ اللَّهِ عَن مَن يَشتِمُ أَبَا بَكرٍ وَعُمَرَ وَعَائِشَةَ؟ قَالَ: مَا أُرَاهُ عَلَى الإِسلَامِ", dimmed: true)

                        ArticleParagraph(verbatim: "Abu Zur‘ah ar-Raazi gave the reason it is so grave:")
                        ScriptureQuote(text: "“If you see a man disparaging any of the Companions of the Messenger of Allah ﷺ, know that he is a zindeeq. The Messenger ﷺ is true to us and the Quran is true, and it was the Companions of the Messenger of Allah who conveyed this Quran and the Sunnah to us. They want to discredit our witnesses to annul the Book and the Sunnah; they themselves deserve discrediting more, and they are zanaadiqah” (al-KhaTeeb, al-Kifaayah, p. 49).", arabic: "إِذَا رَأَيتَ الرَّجُلَ يَنتَقِصُ أَحَدًا مِن أَصحَابِ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ فَاعلَم أَنَّهُ زِندِيقٌ، وَذَلِكَ أَنَّ الرَّسُولَ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ عِندَنَا حَقٌّ، وَالقُرآنُ حَقٌّ، وَإِنَّمَا أَدَّى إِلَينَا هَذَا القُرآنَ وَالسُّنَنَ أَصحَابُ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ، وَإِنَّمَا يُرِيدُونَ أَن يَجرَحُوا شُهُودَنَا لِيُبطِلُوا الكِتَابَ وَالسُّنَّةَ، وَالجَرحُ بِهِم أَولَى وَهُم زَنَادِقَةٌ", dimmed: true)
                        ArticleParagraph(verbatim: "He and Abu Haatim ar-Raazi recorded, as what they had found the scholars of every land upon, “that the Jahmiyyah are disbelievers, that the RaafiDah have rejected Islam, and that the Khawaarij have gone out of it” (al-Laalakaa’i 321).")

                        ArticleParagraph(verbatim: "These are rulings on doctrines and on those who call to them. Imam Ahmad withheld the funeral prayer and the greeting only from a Jahmi, a Qadari or a RaafiDi who calls others to it (al-Khallaal, as-Sunnah 785). Ibn Taymiyyah ruled that claiming the Companions apostatised after the Prophet ﷺ, all but a dozen or so, is disbelief beyond doubt (aS-Saarim al-Maslool, pp. 586-587), and wrote of the RaafiDah’s sayings:")
                        ScriptureQuote(text: "“The correct view is that these sayings of theirs, known to contradict what the Messenger brought, are unbelief … but declaring a specific one of them an unbeliever, and ruling that he abides in the Fire, depends on the conditions being met and the impediments being absent” (Ibn Taymiyyah, Majmoo‘ al-Fataawa 28/500).", arabic: "وَالصَّحِيحُ أَنَّ هَذِهِ الأَقوَالَ الَّتِي يَقُولُونَهَا الَّتِي يُعلَمُ أَنَّهَا مُخَالِفَةٌ لِمَا جَاءَ بِهِ الرَّسُولُ كُفرٌ … لَكِنَّ تَكفِيرَ الوَاحِدِ المُعَيَّنِ مِنهُم وَالحُكمَ بِتَخلِيدِهِ فِي النَّارِ مَوقُوفٌ عَلَى ثُبُوتِ شُرُوطِ التَّكفِيرِ وَانتِفَاءِ مَوَانِعِهِ", dimmed: true)

                        ArticleTableCard("What the imams said about the RaafiDah", columns: ["Imam", "What he said"], rows: [
                            ["Sufyan ath-Thawri (d. 161 AH / 778 CE)", "Whoever holds that Ali had more right to rule than Abu Bakr and Umar has declared the Muhajirun and Ansar wrong"],
                            ["Malik (d. 179 AH / 795 CE)", "Rage against any Companion is struck by Quran 48:29; do not narrate from the RaafiDah"],
                            ["Ash-Shafi‘i (d. 204 AH / 820 CE)", "No people of desires are more given to false testimony"],
                            ["Ahmad (d. 241 AH / 855 CE)", "The RaafiDi reviles Abu Bakr and Umar; whoever reviles them and A’ishah is not upon Islam"],
                            ["Al-Bukhari (d. 256 AH / 870 CE)", "Praying behind a Jahmi or a RaafiDi is like praying behind Jews and Christians"],
                            ["Abu Zur‘ah (d. 264 AH / 878 CE)", "Whoever disparages a Companion is a zindeeq attacking the witnesses of the Quran"],
                        ])
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("AL-BUKHARI AND THE IMAMS ON THE RAAFIDAH")) {
                        ArticleParagraph(articleMarkdown: "The imams of Ahl as-Sunnah spoke plainly about the **RaafiDah (الرَّافِضَة)**, the Shia who reject Abu Bakr and Umar. Preferring Ali, which some of the early Muslims did, they called tashayyu‘; putting him ahead of the two shaykhs is rafD, and cursing them is its extreme (Ibn Hajar, Hady as-Saari, p. 459).")
                        ArticleParagraph(verbatim: "Imam al-Bukhari, the compiler of the Sahih, wrote in his book against the Jahmiyyah:")
                        ScriptureQuote(text: "“I do not care whether I pray behind the Jahmi, the RaafiDi, or behind the Jews and the Christians. They are not greeted with salaam, not visited when ill, not married, not taken as witnesses, and their slaughtered animals are not eaten” (al-Bukhari, Khalq Af‘aal al-Ibaad, p. 35).", arabic: "مَا أُبَالِي صَلَّيتُ خَلفَ الجَهمِيِّ الرَّافِضِيِّ أَم صَلَّيتُ خَلفَ اليَهُودِ وَالنَّصَارَى، وَلَا يُسَلَّمُ عَلَيهِم، وَلَا يُعَادُونَ، وَلَا يُنَاكَحُونَ، وَلَا يُشهَدُونَ، وَلَا تُؤكَلُ ذَبَائِحُهُم", dimmed: true)

                        ArticleParagraph(verbatim: "Imam Ahmad was asked about one who reviles Abu Bakr, Umar and A’ishah:")
                        ScriptureQuote(text: "“I do not consider him to be upon Islam” (al-Khallaal, as-Sunnah 779).", arabic: "مَا أُرَاهُ عَلَى الإِسلَامِ", dimmed: true)

                        ArticleParagraph(verbatim: "These are rulings on doctrines and on those who call to them: Ahmad withheld the funeral prayer only from the one who calls others to it (al-Khallaal, as-Sunnah 785), and a specific person is declared a disbeliever only once the conditions are met and the impediments are absent (Ibn Taymiyyah, Majmoo‘ al-Fataawa 28/500).")

                        ArticleTableCard("What the imams said about the RaafiDah", columns: ["Imam", "What he said"], rows: [
                            ["Malik (d. 179 AH / 795 CE)", "Rage against any Companion is struck by Quran 48:29; do not narrate from the RaafiDah"],
                            ["Ash-Shafi‘i (d. 204 AH / 820 CE)", "No people of desires are more given to false testimony"],
                            ["Ahmad (d. 241 AH / 855 CE)", "The RaafiDi reviles Abu Bakr and Umar; whoever reviles them and A’ishah is not upon Islam"],
                            ["Al-Bukhari (d. 256 AH / 870 CE)", "Praying behind a Jahmi or a RaafiDi is like praying behind Jews and Christians"],
                            ["Abu Zur‘ah (d. 264 AH / 878 CE)", "Whoever disparages a Companion is a zindeeq attacking the witnesses of the Quran"],
                        ])
                    }
                }

                Section(header: ArticleHeader("AT-TIRMIDHI’S NARRATIONS ON ABU BAKR AND UMAR")) {
                    ArticleParagraph(verbatim: "No statement of Imam at-Tirmidhi’s own about the Shia has reached us. What he left is what he narrated, and his Jaami‘ ranks Abu Bakr and Umar as the rest of the Sunnah does. The Prophet (peace be upon him) said:")
                    ScriptureQuote(hadith: "tirmidhi:3662", cite: "Jami‘ at-Tirmidhi 3662; graded Sahih by al-Albani", arabic: 34...40, english: 7...16)

                    ArticleParagraph(verbatim: "Ali himself narrates what the Prophet (peace be upon him) told him about the two:")
                    ScriptureQuote(hadith: "tirmidhi:3666", cite: "Jami‘ at-Tirmidhi 3666; graded Sahih by al-Albani", arabic: 28...45, english: 5...41)

                    ArticleParagraph(verbatim: "At-Tirmidhi also narrates “Do not abuse my Companions,” grading it hasan sahih (Jami‘ at-Tirmidhi 3861; quoted from al-Bukhari in section 1), and A’ishah’s answer that the dearest of the Companions to the Prophet (peace be upon him) were Abu Bakr, then Umar, then Abu Ubaydah (Jami‘ at-Tirmidhi 3657).")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Do Sunnis love Ali and the Ahlul Bayt?**")
                        ArticleParagraph(verbatim: "Yes, and it is part of the creed, not a courtesy. Ali (may Allah be pleased with him) said that the Prophet (peace be upon him) gave him a promise:")
                        ScriptureQuote(hadith: "muslim:#146", cite: "Sahih Muslim 78", arabic: 50...57, english: 27...44)

                        ArticleParagraph(verbatim: "On the eve of the conquest of Khaybar the Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:4210", cite: "Sahih al-Bukhari 4210", arabic: 33...47, english: 9...40)

                        ArticleParagraph(verbatim: "In the morning he called for Ali, prayed for his sore eyes, and gave him the flag. At Ghadeer Khumm he said three times, “I remind you of Allah regarding my household” (Sahih Muslim 2408), and Abu Bakr, the first caliph, lived by it:")
                        ScriptureQuote(hadith: "bukhari:3751", cite: "Sahih al-Bukhari 3751", arabic: 30...38, english: 0...13)

                        ArticleParagraph(verbatim: "Of al-Hasan the Prophet (peace be upon him) said from the pulpit:")
                        ScriptureQuote(hadith: "bukhari:3746", cite: "Sahih al-Bukhari 3746", arabic: 33...44, english: 33...57)
                        ScriptureQuote(hadith: "tirmidhi:3768", cite: "Jami‘ at-Tirmidhi 3768; graded Sahih by al-Albani", arabic: 37...42, english: 7...17)

                        ArticleParagraph(verbatim: "Ahl as-Sunnah send blessings on the family of Muhammad in every prayer, and their books of creed name love of the household among the marks of the Sunnah.")

                        ArticleParagraph(articleMarkdown: "**Did the Prophet appoint Ali at Ghadeer Khumm?**")
                        ArticleParagraph(articleMarkdown: "No. The words were “Whoever I am his mawla, then Ali is his mawla” (Jami‘ at-Tirmidhi 3713, quoted in section 3), said on the way back from the Farewell Hajj after some of the men of the Yemen expedition had complained about Ali (Ibn Kathir, al-Bidaayah wan-Nihaayah 7/665–667). **Mawla** means beloved, ally, and supporter, and Allah uses the same word for His relation to every believer:")
                        ScriptureQuote(quran: "47:11")

                        ArticleParagraph(verbatim: "Not one Companion who heard it understood a caliphate from it; had it been an appointment, the Muhajirun and Ansar would have raised it at Saqeefah, and Ali himself would have. Instead, Ali gave bay‘ah to Abu Bakr (Sahih al-Bukhari 4240), served Umar as his counsellor in Madinah and married his daughter to him, and served Uthman. Ibn Taymiyyah discusses the hadith and its context at length in Minhaaj as-Sunnah.")

                        ArticleParagraph(articleMarkdown: "**Why did Ali give bay‘ah to Abu Bakr and serve under the three caliphs?**")
                        ArticleParagraph(verbatim: "Because he believed them to be the rightful caliphs and the best of the ummah after the Prophet (peace be upon him). A’ishah relates that after Fatimah’s death Ali sought reconciliation with Abu Bakr, and in the mosque, after the Dhuhr prayer:")
                        ScriptureQuote(hadith: "bukhari:4240", cite: "Sahih al-Bukhari 4240", arabic: 332...371, english: 549...645)

                        ArticleParagraph(verbatim: "His own ranking, “Abu Bakr, then Umar,” was quoted in section 2 (Sahih al-Bukhari 3671). A man of Ali’s courage, who feared no one, did not conceal his belief for twenty-five years and then serve as a counsellor and judge under those he thought had usurped him. The claim requires that Ali was either a coward or a hypocrite, and he was neither.")

                        ArticleParagraph(articleMarkdown: "**Did Umar attack Fatimah’s house?**")
                        ArticleParagraph(verbatim: "The story that Umar struck Fatimah, broke her rib, or caused her to miscarry has no chain of narration in the Sahih, the Sunan, or the Musnad, and Ibn Taymiyyah answers the claim in Minhaaj as-Sunnah. What is established is the opposite: Umar married Umm Kulthoom, the daughter of Ali and Fatimah, and when he distributed garments in Madinah his companions called her “your wife, the daughter of the Messenger of Allah” (Sahih al-Bukhari 2881); the funeral prayer over “Umm Kulthoom bint Ali, the wife of Umar ibn al-KhaTTaab,” was offered together with that of her son Zayd, with Ibn Umar and Abu Hurayrah among those present (Sunan an-Nasa’i 1978; graded Sahih by al-Albani). Ali also named one of his sons Umar. A father does not give his daughter to the man who broke her mother’s rib.")

                        ArticleParagraph(articleMarkdown: "**Did Abu Bakr wrong Fatimah over Fadak?**")
                        ArticleParagraph(verbatim: "No. He applied the Prophet’s own words, “We are not inherited from; what we leave is charity” (Sahih al-Bukhari 6725, Sahih Muslim 1759, quoted in section 6), and he maintained the Prophet’s household from that property exactly as the Prophet had done. When Ali met him about it, Abu Bakr wept and said:")
                        ScriptureQuote(hadith: "bukhari:4240", cite: "Sahih al-Bukhari 4240", arabic: 261...276, english: 404...435)

                        ArticleParagraph(verbatim: "Ali and al-Abbas later acknowledged the same hadith before Umar (Sahih al-Bukhari 3094, Sahih Muslim 1757), and when Ali became caliph he left Fadak as charity and did not distribute it as inheritance. Fatimah (may Allah be pleased with her) was hurt, and she is honoured for her station; but a hadith of the Prophet is not overturned by anyone’s hurt.")
                        ScriptureQuote(hadith: "bukhari:3094", cite: "Sahih al-Bukhari 3094, Sahih Muslim 1757", arabic: 199...258, english: 276...360)

                        ArticleParagraph(articleMarkdown: "**What do Sunnis say about Karbala and Yazeed?**")
                        ArticleParagraph(verbatim: "That al-Husayn (may Allah be pleased with him) was killed unjustly, as a martyr, on 10 Muharram 61 AH by the army of Ubaydullah ibn Ziyaad, and that his killing is one of the greatest crimes committed in this ummah. The Prophet (peace be upon him) had said “Husayn is from me, and I am from Husayn” (Jami‘ at-Tirmidhi 3775, quoted below). Ahl as-Sunnah grieve for him as the Prophet permitted grief, with sorrow of the heart and tears, and without wailing, striking the cheeks, or tearing the garments (Sahih al-Bukhari 1294, quoted in section 7). As for Yazeed ibn Mu‘awiyah, Ibn Taymiyyah records the position of Ahmad ibn Hanbal and the imams: he was a king among the kings of the Muslims, neither loved nor cursed, not a Companion and not one of the righteous, and the crime at Karbala is not excused; but the Muslim does not make cursing a named individual a part of his religion (Majmoo‘ al-Fataawa 4/481-484).")

                        ArticleParagraph(articleMarkdown: "**Do the Shia have a different Quran?**")
                        ArticleParagraph(verbatim: "Fairness requires exactness. The MuSHaf printed and recited by the Shia is the same Uthmaani text, in the same order, as the MuSHaf of the Muslims everywhere, and no Shia today produces a different one. But the classical Twelver sources contain narrations claiming that the Quran was altered and that the complete Quran is with the hidden imam, including narrations in al-Kaafi (section 8 above), and some of their scholars held to them. Ahl as-Sunnah reject every such claim from any source by the promise of Allah to guard His Book (Quran 15:9, quoted in section 8), and they hold the Shia to the MuSHaf in their own hands, which refutes the narrations.")

                        ArticleParagraph(articleMarkdown: "**Is mut‘ah lawful?**")
                        ArticleParagraph(verbatim: "No. It was permitted in the early period, then forbidden. Ali himself narrates its prohibition at Khaybar (Sahih al-Bukhari 5115, Sahih Muslim 1407, quoted in section 7), and Sabrah al-Juhani heard the Prophet (peace be upon him) declare in the year of the conquest of Makkah:")
                        ScriptureQuote(hadith: "muslim:1406l", cite: "Sahih Muslim 1406", arabic: 40...48, english: 11...25)

                        ArticleParagraph(verbatim: "A prohibition until the Day of Resurrection, narrated by Ali among others, cannot be revived by anyone. Marriage in Islam is a bond intended to last, with rights of inheritance, lineage, and maintenance that a marriage set to expire does not carry.")

                        ArticleParagraph(articleMarkdown: "**Is taqiyyah part of Islam?**")
                        ArticleParagraph(verbatim: "Only as a concession under real threat to life, not as a way of life. Allah said:")
                        ScriptureQuote(quran: "16:106", words: 6...11)

                        ArticleParagraph(verbatim: "and He allowed the believer to guard himself against the disbelievers when he is in their power (Quran 3:28).")
                        ScriptureQuote(quran: "3:28", words: 16...20)

                        ArticleParagraph(verbatim: "Ibn Kathir records in his tafsir that the ayah of compulsion was revealed about Ammar ibn Yasir under torture in Makkah. It is not permission to conceal one’s creed among Muslims, to swear to what one does not believe, or to teach the religion one way in public and another in private. Concealing belief as a settled practice is what the Prophet (peace be upon him) described as the mark of the hypocrite:")
                        ScriptureQuote(hadith: "bukhari:33", cite: "Sahih al-Bukhari 33", arabic: 33...44, text: "“The signs of a hypocrite are three: Whenever he speaks, he tells a lie. Whenever he promises, he always breaks it (his promise ). If you trust him, he proves to be dishonest”")

                        ArticleParagraph(verbatim: "The Companions proclaimed their faith under the whips of Makkah, and Ali, who is said to have practised taqiyyah for decades, was the boldest of men.")

                        ArticleParagraph(articleMarkdown: "**Do Sunnis reject the fiqh of the Ahlul Bayt?**")
                        ArticleParagraph(verbatim: "No. The imams of the household are imams of Ahl as-Sunnah in hadith and fiqh. Ja‘far aS-Saadiq narrates from his father Muhammad al-Baaqir from Jabir in Sahih Muslim, and it is Malik, the imam of Madinah, who carries his narration of the Prophet’s Tawaaf to Muslim (Sahih Muslim 1263); the long hadith of the Prophet’s Hajj comes through the same father and son (Sahih Muslim 1218). Malik recorded him in the MuwaTTa’, and Abu Hanifah is reported to have said that he had not seen anyone more learned in fiqh than Ja‘far ibn Muhammad (adh-Dhahabi, Siyar A‘laam an-Nubalaa’ 6/257). Ali Zayn al-Aabideen and Muhammad al-Baaqir are narrators in both Sahihs. What Ahl as-Sunnah reject is not the household’s fiqh but the narrations forged in their names, which the imams themselves disowned.")
                        ScriptureQuote(hadith: "muslim:1263a", cite: "Sahih Muslim 1263", arabic: 19...55, english: 0...18)
                        ScriptureQuote(hadith: "muslim:1218a", cite: "Sahih Muslim 1218", arabic: 29...47, english: 0...32)

                        ArticleParagraph(articleMarkdown: "**Are the Shia disbelievers, and may we pray with them?**")
                        ArticleParagraph(verbatim: "Fairness here is a duty. The common Shia are Muslims of Ahl al-Qiblah, who testify to the two testimonies, pray toward the Ka‘bah, and fast Ramadan, and they are judged by their deeds like everyone else; the Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:391", cite: "Sahih al-Bukhari 391", arabic: 31...45, english: 4...27)

                        ArticleParagraph(verbatim: "No specific person is declared a disbeliever without the conditions being met and the obstacles removed, and the scholars warn with the Prophet’s words:")
                        ScriptureQuote(hadith: "bukhari:6103", cite: "Sahih al-Bukhari 6103", arabic: 40...49, english: 4...23)

                        ArticleParagraph(verbatim: "But certain beliefs are disbelief by the texts, whoever holds them: deifying Ali or the imams, claiming that the Quran was altered, or accusing A’ishah of what Allah declared her innocent of (Quran 24:26, quoted in section 5). The scholars of Ahl as-Sunnah distinguish the ordinary Shia from those who hold these, and prayer behind an imam is judged by what he manifests; the safest course is to pray behind one whose creed is sound, while treating every Muslim with justice and good conduct.")

                        ArticleParagraph(articleMarkdown: "**What about the hadith of the twelve caliphs?**")
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "muslim:1821f", cite: "Sahih Muslim 1821", english: [20...34, 62...73], arabicText: "لاَ يَزَالُ هَذَا الدِّينُ عَزِيزًا مَنِيعًا إِلَى اثنَى عَشَرَ خَلِيفَةً … كُلُّهُم مِن قُرَيشٍ")

                        ArticleParagraph(verbatim: "The hadith speaks of caliphs under whom the religion is strong and the people are gathered; that describes the rightly guided caliphs and the great caliphs of the Umayyads and early Abbasids, whom the ummah actually united under, as Ibn Kathir explains in his commentary on Quran 5:12. It cannot describe imams of whom only Ali, and al-Hasan for a few months before he made peace, ever ruled, and a twelfth who has been hidden for more than a thousand years, and the hadith makes no mention of Ali’s line, of infallibility, or of an appointment.")
                        ScriptureQuote(quran: "5:12", words: 7...11)

                        ArticleParagraph(articleMarkdown: "**Was Abu Talib a Muslim?**")
                        ArticleParagraph(verbatim: "No. Ahl as-Sunnah honour his protection of the Prophet (peace be upon him) and his defence of him against Quraysh, but the Sahih is explicit that he died on the religion of Abd al-Muttalib, refusing to say la ilaaha illallah though the Prophet pleaded with him at his deathbed (Sahih al-Bukhari 1360, Sahih Muslim 24), and when al-Abbas asked what his protection had availed him, the Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:3883", cite: "Sahih al-Bukhari 3883", arabic: 42...54, english: 39...62)
                        ScriptureQuote(hadith: "bukhari:1360", cite: "Sahih al-Bukhari 1360, Sahih Muslim 24a", arabic: 24...120, english: 0...148)

                        ArticleParagraph(verbatim: "The claim that he was a secret believer contradicts these hadiths, one of them reported by his own brother al-Abbas, and it is made only to serve the doctrine that the imams’ ancestors must all have been believers.")

                        ArticleParagraph(articleMarkdown: "**Who are the “Shee‘at Ali” whom the Quran calls successful?**")
                        ArticleParagraph(verbatim: "The Quran does not speak of a party of Ali; it speaks of the party of Allah (Quran 58:22, quoted above), the people of faith whom Allah is pleased with and who are pleased with Him, and it names among them the first Muhajirun and Ansar (Quran 9:100, quoted in section 1), of whom Ali was one and Abu Bakr and Umar were the foremost. Those who love the Companions and the household together, without cursing anyone the Prophet (peace be upon him) loved, are the party of Allah, and they alone are the true party of Ali.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Are the Shia disbelievers, and may we pray with them?**")
                        ArticleParagraph(verbatim: "Fairness here is a duty. The common Shia are Muslims of Ahl al-Qiblah, who testify to the two testimonies, pray toward the Ka‘bah, and fast Ramadan, and they are judged by their deeds like everyone else; the Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:391", cite: "Sahih al-Bukhari 391", arabic: 31...45, english: 4...27)

                        ArticleParagraph(verbatim: "No specific person is declared a disbeliever without the conditions being met and the obstacles removed, and the scholars warn with the Prophet’s words:")
                        ScriptureQuote(hadith: "bukhari:6103", cite: "Sahih al-Bukhari 6103", arabic: 40...49, english: 4...23)

                        ArticleParagraph(verbatim: "But certain beliefs are disbelief by the texts, whoever holds them: deifying Ali or the imams, claiming that the Quran was altered, or accusing A’ishah of what Allah declared her innocent of (Quran 24:26, quoted in section 5). The scholars of Ahl as-Sunnah distinguish the ordinary Shia from those who hold these, and prayer behind an imam is judged by what he manifests; the safest course is to pray behind one whose creed is sound, while treating every Muslim with justice and good conduct.")
                    }
                }

                Section(header: ArticleHeader("THE INVITATION")) {
                    ArticleParagraph(verbatim: "Ahl as-Sunnah love Ali more truly than those who curse his companions in his name. He is the fourth of the rightly guided caliphs, the one of whom the Prophet (peace be upon him) said, “You are to me as Harun was to Musa, except that there is no prophet after me” (Sahih Muslim 2404), and the husband of Fatimah and father of the two masters of the youth of Paradise.")
                    ScriptureQuote(hadith: "muslim:2404a", cite: "Sahih Muslim 2404", arabic: 58...68, english: 0...29)

                    ArticleParagraph(verbatim: "Loving him and loving Abu Bakr, Umar, Uthman, and A’ishah are one love, because they loved one another. The Muslim asks for all of them:")
                    ScriptureQuote(quran: "59:10", words: 5...22)
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Allah praised the Companions, Ali ranked Abu Bakr and Umar above himself and married his daughter to Umar, no imamate is among the pillars, and no one after the Prophet is infallible. Love of the Ahlul Bayt, which Ahl as-Sunnah share, does not require any of the beliefs built upon it.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Shia / Shia (شِيعَة)**: from ش-ي-ع, to follow and support: a party of followers, as explained above. In the language every man has his Shia; as a name it came to mean those who hold that the leadership after the Prophet (peace be upon him) belonged to Ali and his descendants by divine text.")

                        ArticleParagraph(articleMarkdown: "**Ahlul Bayt (أَهل البَيت)**: “the people of the house”: the household of the Prophet (peace be upon him). The ayah of purification comes in the middle of an address to his wives (Quran 33:32-34), so they are inside it by its context:")
                        ScriptureQuote(quran: "33:33", words: 15...24)

                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) then wrapped al-Hasan, al-Husayn, Fatimah, and Ali in his cloak and recited it over them (Sahih Muslim 2424), so they are inside it by his word.")
                        ScriptureQuote(hadith: "muslim:2424", cite: "Sahih Muslim 2424", arabic: 35...78, english: 0...19)

                        ArticleParagraph(verbatim: "Zayd ibn Arqam (may Allah be pleased with him), who heard the sermon at Ghadeer Khumm, was asked who the household are, and answered:")
                        ScriptureQuote(hadith: "muslim:2408a", cite: "Sahih Muslim 2408", arabic: 212...236, english: 269...323)

                        ArticleParagraph(verbatim: "Ahl as-Sunnah love all of them, the wives and the relatives together, and it is part of their creed.")

                        ArticleParagraph(articleMarkdown: "**RaafiDah (الرَّافِضَة)**: “the rejecters,” from ر-ف-ض: those who rejected Abu Bakr and Umar and deserted Zayd ibn Ali for refusing to disavow them, as explained above. The Salaf used the name for whoever curses the Companions.")

                        ArticleParagraph(articleMarkdown: "**Zaydiyyah (الزَّيدِيَّة)**: the followers of Zayd ibn Ali (d. 122 AH). They are the closest of the Shia to Ahl as-Sunnah: Zayd himself and the early Zaydiyyah accepted the caliphates of Abu Bakr and Umar, holding that the less excellent may lead while the more excellent is present, and did not curse the Companions (the Jaaroodiyyah, who later prevailed in Yemen, fault the two caliphs), and they claim neither infallibility nor a hidden imam; their imam is any descendant of Fatimah who is learned and rises openly (ash-Shahrastaani, al-Milal wan-NiHal 1/154–158).")

                        ArticleParagraph(articleMarkdown: "**Imaamiyyah / Ithna Ashariyyah (الإِمَامِيَّة / الِاثنَا عَشَرِيَّة)**: “the Twelvers,” the largest body of the Shia today. Their twelve imams are Ali, al-Hasan, al-Husayn, Ali Zayn al-Aabideen, Muhammad al-Baaqir, Ja‘far aS-Saadiq, Musa al-KaaDhim, Ali ar-RiDa, Muhammad al-Jawaad, Ali al-Haadi, al-Hasan al-Askari, and Muhammad ibn al-Hasan, who is said to have gone into occultation as a small child in Samarra in 260 AH. Ahl as-Sunnah honour the first of these as the fourth rightly guided caliph, the next two as the masters of the youth of Paradise, and Zayn al-Aabideen, al-Baaqir, and aS-Saadiq as imams of knowledge and piety whose narrations are in the books of the Sunnah; the dispute is not over loving them but over the claims of divine appointment and infallibility made for them.")

                        ArticleParagraph(articleMarkdown: "**Ismaa‘eeliyyah (الإِسمَاعِيلِيَّة)**: named after Isma‘il ibn Ja‘far aS-Saadiq, who died in his father’s lifetime and whom they hold to be the seventh imam. From them came the Fatimid dynasty that ruled North Africa and Egypt (297-567 AH), and the **QaraamiTah** of BaHrayn, who in 317 AH attacked Makkah during the Hajj, slaughtered the pilgrims inside the sanctuary, and carried off the Black Stone, which stayed away from the Ka‘bah for about twenty-two years (Ibn Kathir, al-Bidaayah wan-Nihaayah, events of 317 AH). Their doctrine of a hidden meaning (baaTin) behind the texts emptied the sharee‘ah of its rulings.")

                        ArticleParagraph(articleMarkdown: "**NuSayriyyah (النُّصَيرِيَّة)**: named after Muhammad ibn NuSayr (third century AH), who claimed that Ali was divine. They hold Ali to be God made manifest, believe in the transmigration of souls, and keep their doctrine secret from outsiders. Ibn Taymiyyah, asked about them, ruled that they are outside Islam altogether (Majmoo‘ al-Fataawa, vol. 35), and the early Twelver sources themselves name Ibn NuSayr among the ghulaat whom their imams cursed; no school of the Muslims accepts the doctrine of Ali’s divinity as Islam.")

                        ArticleParagraph(articleMarkdown: "**Ghulaat (غُلَاة)**: “extremists,” from غ-ل-و, to exceed the bound: those who raised Ali or the imams to divinity or prophethood. The first were the **Saba’iyyah**, the followers of Abdullah ibn Saba’, whom al-Ash‘ari (Maqaalaat al-Islaamiyyeen, p. 15) and ash-Shahrastaani (al-Milal wan-NiHal 1/174) count among the ghulaat, ash-Shahrastaani as the first of them, the root from which the other kinds branched. Ali (may Allah be pleased with him) burned a group of these heretics, whom the commentators, including Ibn Hajar in Fath al-Bari, identify as people who had claimed divinity for him, and Ibn Abbas commented:")
                        ScriptureQuote(hadith: "bukhari:3017", cite: "Sahih al-Bukhari 3017", arabic: 11...54, english: 0...55)

                        ArticleParagraph(verbatim: "Ali was the first to disown those who exaggerated about him, and the Imaami Shia themselves disown the ghulaat.")

                        ArticleParagraph(articleMarkdown: "**Imaamah (إِمَامَة)**: “leadership.” For Ahl as-Sunnah the caliphate is a trust established by the choice and pledge of the Muslims for the good of the religion and the people; for the Twelvers it is a pillar of faith, the appointment by Allah of twelve named men, without which faith is incomplete. The pillars the Prophet (peace be upon him) counted are in section 3 above.")

                        ArticleParagraph(articleMarkdown: "**ISmah (عِصمَة)**: “protection” from sin and error. Ahl as-Sunnah affirm it for the prophets in what they convey from Allah; the Twelvers claim it for the twelve imams and for Fatimah, which makes their words a revelation beside the Quran.")

                        ArticleParagraph(articleMarkdown: "**Ghaybah (غَيبَة)**: “occultation”: the claim that the twelfth imam has been hidden since 260 AH and will return as the Mahdi. Ahl as-Sunnah believe in a Mahdi from the household of the Prophet (peace be upon him), of the descendants of Fatimah, whose name will be the Prophet’s name and whose father’s name will be his father’s name, and who will fill the earth with justice as it was filled with oppression (Sunan Abi Dawud 4282, graded hasan Sahih by al-Albani; Sunan Abi Dawud 4284, graded Sahih by al-Albani); that is Muhammad ibn Abdullah, not Muhammad ibn al-Hasan, and not a child hidden for more than a thousand years.")
                        ScriptureQuote(hadith: "abudawud:4282", cite: "Sunan Abi Dawud 4282; graded hasan Sahih by al-Albani", arabic: 70...149, english: 4...99)
                        ScriptureQuote(hadith: "abudawud:4284", cite: "Sunan Abi Dawud 4284; graded Sahih by al-Albani", arabic: 42...47, english: 4...15)

                        ArticleParagraph(articleMarkdown: "**Raj‘ah (رَجعَة)**: “return”: the Twelver belief that the imams and their enemies will be brought back to life before the Day of Resurrection so that the imams may take their due. No text of the Quran or the Sunnah mentions it.")

                        ArticleParagraph(articleMarkdown: "**Badaa’ (بَدَاء)**: “the appearing of what was hidden”: the belief that Allah decides a matter and then a new view appears to Him; it entered the Shia sources to explain why an expected imam died before his father. Ahl as-Sunnah reject it, because Allah has encompassed all things in knowledge (Quran 65:12) and nothing appears to Him that He did not know.")
                        ScriptureQuote(quran: "65:12", words: 18...24)

                        ArticleParagraph(articleMarkdown: "**Taqiyyah (تَقِيَّة)**: from و-ق-ي, to guard: concealing one’s belief to escape harm. Discussed under Common Questions above.")

                        ArticleParagraph(articleMarkdown: "**Tawalla / tabarra (تَوَلِّي / تَبَرِّي)**: loyalty to the imams and disavowal of their enemies. In Twelver usage the “enemies” include Abu Bakr, Umar, Uthman, and A’ishah, so tabarra becomes a duty of hating the Companions. The loyalty and disavowal of Ahl as-Sunnah is for the sake of Allah toward faith and disbelief, and never between the Companions of one Prophet.")

                        ArticleParagraph(articleMarkdown: "**Mut‘ah (مُتعَة)**: “enjoyment”: marriage contracted for a fixed period against a payment, ending by itself. Discussed under Common Questions above.")

                        ArticleParagraph(articleMarkdown: "**Ashura and laTm (عَاشُورَاء / لَطم)**: Ashura is the tenth of Muharram, which the Prophet (peace be upon him) fasted and commanded to be fasted in thanks for the deliverance of Musa (Sahih al-Bukhari 2004). LaTm means striking the face or chest. The Twelvers made the day a season of mourning for al-Husayn with breast-beating, wailing, and self-wounding, which the Prophet (peace be upon him) disowned in the hadith quoted in section 7.")
                        ScriptureQuote(hadith: "bukhari:2004", cite: "Sahih al-Bukhari 2004", arabic: 26...66, english: 0...71)

                        ArticleParagraph(articleMarkdown: "**Ghadeer Khumm (غَدِير خُمّ)**: the pool between Makkah and Madinah where the Prophet (peace be upon him) halted on the way back from the Farewell Hajj and said, “Whoever I am his mawla, then Ali is his mawla” (Jami‘ at-Tirmidhi 3713, quoted in section 3), after commanding the people to hold to the Book of Allah and reminding them three times of his household (Sahih Muslim 2408). The Twelvers keep the day as the festival of Ali’s appointment; what was actually said is explained in section 3 and under Common Questions.")

                        ArticleParagraph(articleMarkdown: "**Karbala (كَربَلَاء)**: the place in Iraq where al-Husayn ibn Ali (may Allah be pleased with him) was killed on 10 Muharram 61 AH, with most of his family and companions, by the army sent by Ubaydullah ibn Ziyaad, the governor of Kufah for Yazeed ibn Mu‘awiyah, after the people of Kufah who had invited him abandoned him (Ibn Kathir, al-Bidaayah wan-Nihaayah, events of 61 AH). Ahl as-Sunnah hold his killing to be one of the gravest crimes in the history of the ummah. The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "tirmidhi:3775", cite: "Jami‘ at-Tirmidhi 3775; graded hasan by al-Albani", arabic: 34...43, english: 7...20)

                        ArticleParagraph(articleMarkdown: "**Marja‘ (مَرجِع)**: “the one referred to,” from ر-ج-ع, to return: in Twelver usage the senior jurist (marja‘ at-taqleed) whom the laity must follow during the occultation. Ahl as-Sunnah ask the people of knowledge (Quran 16:43) but bind themselves absolutely to no one but the Messenger (peace be upon him).")
                        ScriptureQuote(quran: "16:43", words: 8...14)

                        ArticleParagraph(articleMarkdown: "**SaHaabi (صَحَابِيّ)**: a Companion: in the definition of Ibn Hajar, whoever met the Prophet (peace be upon him) believing in him and died upon Islam (al-ISaabah). Allah’s praise of them is quoted in section 1 above, and no one who met the Prophet in faith and died upon it is outside it.")
                    }
                }

                ArticleSourcesSection(article: "ShiaAnswerView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Answering the Shia")
        .englishArticle().selectableArticleList(article: "ShiaAnswerView")
    }
}

struct ChristianityAnswerView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Muslims honour Isa (Jesus) as one of the greatest messengers, born of a virgin, and reject that he is God, the son of God, or part of a trinity. The Quran, the words of Jesus in the Gospels, and reason all point the same way: Jesus called to the worship of one God.")
                    #if os(iOS)
                    ArticleFigureCard("claimsGrid")
                    #endif
                }

                Section(header: ArticleHeader("WHAT MUSLIMS BELIEVE ABOUT JESUS")) {
                    ArticleRootCard("masih")
                    ArticleParagraph(articleMarkdown: "No Muslim is a Muslim without believing in **Isa ibn Maryam (عِيسَى ابنُ مَريَمَ)**: that he is a messenger of Allah and His word, born of the virgin Maryam without a father, that he spoke in the cradle, healed the blind and the leper, and raised the dead by Allah’s permission, that he was neither killed nor crucified but raised alive to heaven, and that he will return before the end of the world. The Prophet (peace be upon him) said:")
                    ScriptureQuote(hadith: "bukhari:3435", cite: "Sahih al-Bukhari 3435", arabic: 34...71, english: 4...81)

                    ScriptureQuote(quran: "3:42")

                    ScriptureQuote(hadith: "bukhari:3443", cite: "Sahih al-Bukhari 3443", arabic: 31...46, english: 4...39)
                    ArticleChecklist([
                        "A messenger of Allah and His word",
                        "Born of the virgin Maryam without a father",
                        "He spoke in the cradle",
                        "He healed the blind and the leper and raised the dead, by Allah’s permission",
                        "He was neither killed nor crucified, but raised alive to heaven",
                        "He will return before the end of the world",
                    ], title: "What every Muslim believes about Isa ibn Maryam")

                    ArticleParagraph(verbatim: "So the disagreement is not about whether to honour Jesus, but about what he was.")
                    #if os(iOS)
                    ArticleFigureCard("holyLandMap")
                    #endif
                    #if os(iOS)
                    ArticleFigureCard("jesusShared")
                    #endif
                }

                Section(header: ArticleHeader("1. JESUS IS NOT GOD")) {
                    ScriptureQuote(quran: "5:72", words: 18...32)

                    ScriptureQuote(quran: "5:75")

                    ArticleParagraph(verbatim: "One who eats, sleeps, prays, grows, and dies is a creature. A virgin birth does not make him divine; Adam had neither father nor mother:")
                    ScriptureQuote(quran: "3:59")

                    ArticleParagraph(verbatim: "The Gospels themselves record Jesus praying to God, saying he could do nothing of himself (John 5:30), not knowing the hour that only the Father knows (Mark 13:32), and calling the Father “the only true God” and himself the one He sent (John 17:3). Nowhere in them does he say “I am God, worship me.”")
                    ArticleTableCard("Jesus in the Gospels", columns: ["Gospel", "What it records"], rows: [
                        ["John 5:30", "He said he could do nothing of himself"],
                        ["Mark 13:32", "He did not know the hour that only the Father knows"],
                        ["John 17:3", "He called the Father “the only true God” and himself the one He sent"],
                    ], note: "The Gospels also record Jesus praying to God. Nowhere in them does he say “I am God, worship me.”")
                }

                Section(header: ArticleHeader("2. GOD HAS NO SON")) {
                    ScriptureQuote(quran: "19:88-93")

                    ScriptureQuote(quran: "112:1-4")

                    ArticleParagraph(verbatim: "The Quran even records how Jesus himself will answer on the Day of Judgement:")
                    ScriptureQuote(quran: "5:116", words: 0...30)

                    ScriptureQuote(quran: "5:117", words: 0...11)
                }

                Section(header: ArticleHeader("3. THE TRINITY")) {
                    ScriptureQuote(quran: "4:171", words: 0...37)

                    ScriptureQuote(quran: "5:73", words: 0...13)

                    ArticleParagraph(verbatim: "The word “trinity” is not in the Bible. The doctrine was fixed by councils of bishops at Nicaea in 325 CE and Constantinople in 381 CE, three centuries after Jesus, over the objection of Christians who held that he was created. The commandment Jesus called the first was the one every prophet taught: “Hear, O Israel: the Lord our God, the Lord is one” (Mark 12:29, quoting Deuteronomy 6:4). Muslims hold to that.")
                    ArticleTimelineCard([
                        ArticleMoment("Jesus’s time", "The commandment he called the first", "The one every prophet taught: “Hear, O Israel: the Lord our God, the Lord is one” (Mark 12:29, quoting Deuteronomy 6:4)."),
                        ArticleMoment("325 CE", "Council of bishops at Nicaea"),
                        ArticleMoment("381 CE", "Council of bishops at Constantinople", "By these councils the doctrine was fixed, three centuries after Jesus, over the objection of Christians who held that he was created."),
                    ], title: "When the Trinity was fixed")
                    #if os(iOS)
                    ArticleFigureCard("trinityYears")
                    #endif
                }

                Section(header: ArticleHeader("4. THE CRUCIFIXION AND ORIGINAL SIN")) {
                    ScriptureQuote(quran: "4:157-158")

                    ArticleParagraph(verbatim: "The doctrine that all mankind inherits Adam’s sin (inherited guilt in the Western churches, inherited death and corruption in the Eastern) and that God had to sacrifice His son to forgive it contradicts justice and the mercy of Allah. Adam repented and was forgiven (Quran 2:37); no one carries another’s guilt; and Allah forgives whom He wills, without a victim:")
                    ScriptureQuote(quran: "2:37")

                    ScriptureQuote(quran: "6:164", words: 9...19)

                    ScriptureQuote(quran: "39:53")
                    ArticleVersus(ArticleVersus.Side("Original sin", caption: "All mankind inherits Adam’s sin, and God had to sacrifice His son to forgive it."),
                                  ArticleVersus.Side("The answer", caption: "Adam repented and was forgiven (Quran 2:37). No one carries another’s guilt, and Allah forgives whom He wills, without a victim."), quranic: false, correct: .right)
                }

                Section(header: ArticleHeader("5. JESUS FORETOLD MUHAMMAD")) {
                    ScriptureQuote(quran: "61:6", words: 0...23)

                    ScriptureQuote(quran: "7:157", words: 0...11)

                    ArticleParagraph(verbatim: "Jesus promised “another Comforter” who would abide forever and guide to all truth (John 14:16, 16:13); Moses promised a prophet like himself “from among their brethren” (Deuteronomy 18:18), whom Ibn Taymiyyah and Ibn al-Qayyim identified as coming from the children of Ishmael, since no Israelite prophet after Moses came with a law and a nation as he did. And Jesus will return, the Prophet (peace be upon him) said, as a follower of the final revelation:")
                    ScriptureQuote(hadith: "bukhari:3448", cite: "Sahih al-Bukhari 3448, Sahih Muslim 155", arabic: 34...50, english: 4...52)
                    ArticleChainDiagram([
                        ArticleChainLink("Moses", "promised a prophet like himself “from among their brethren” (Deuteronomy 18:18), whom Ibn Taymiyyah and Ibn al-Qayyim identified as coming from the children of Ishmael"),
                        ArticleChainLink("Jesus", "promised “another Comforter” who would abide forever and guide to all truth (John 14:16, 16:13)"),
                        ArticleChainLink("Muhammad ﷺ", "the one who would come after him, whom Jesus foretold"),
                    ], caption: "What Moses and Jesus promised")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Do Muslims believe in Jesus?**")
                        ArticleParagraph(verbatim: "Yes, and it is an article of faith, as the hadith of the testimony quoted above shows (Sahih al-Bukhari 3435): whoever denies Jesus is not a Muslim. Allah commands the believers to say:")
                        ScriptureQuote(quran: "2:136")
                        ArticleParagraph(verbatim: "Muslims believe in his virgin birth, his miracles by Allah’s permission (Quran 3:49), his being raised alive to heaven, and his return.")
                        ScriptureQuote(quran: "3:49", words: 23...29)
                        ArticleParagraph(verbatim: "The Quran records his first words, spoken from the cradle, and they are the whole of what Muslims say about him:")
                        ScriptureQuote(quran: "19:30")

                        ArticleParagraph(articleMarkdown: "**Do Muslims and Christians worship the same God?**")
                        ArticleParagraph(verbatim: "The Creator of the heavens and the earth, the God of Abraham, Moses and Jesus, is one, and Allah commands Muslims to say so to the People of the Scripture:")
                        ScriptureQuote(quran: "29:46", words: 20...25)
                        ArticleParagraph(verbatim: "But to describe Him as three, or as a man who was born and died, is to misdescribe Him: He neither begets nor is born (Quran 112:3, quoted above). The God they claim, the God of Abraham and Moses, is Allah, and in that sense the Lord is one (Quran 29:46); but worship directed to Jesus or his mother is worship of a creature (Quran 5:116), so what Islam corrects is both the description of God and the direction of the worship. That is why Ibn Taymiyyah (may Allah have mercy on him) titled his great work al-Jawaab as-Sahih li man baddala deen al-MaseeH, “the correct answer to those who changed the religion of the Messiah”: the dispute is over what they changed in the religion of the Messiah, both in how God is described and in whom they worship.")

                        ArticleParagraph(articleMarkdown: "**Did Jesus ever say “I am God, worship me”?**")
                        ArticleParagraph(verbatim: "No. His own words in the Gospels say the opposite. “I can of mine own self do nothing” (John 5:30). “My Father is greater than I” (John 14:28). “Why callest thou me good? there is none good but one, that is, God” (Mark 10:18). “This is life eternal, that they might know thee the only true God, and Jesus Christ, whom thou hast sent” (John 17:3). Asked for the first commandment, he answered, “Hear, O Israel; the Lord our God is one Lord” (Mark 12:29). And he fell on his face and prayed, “not as I will, but as thou wilt” (Matthew 26:39). No one prays to himself. The Quran records that he commanded the Children of Israel to worship Allah, his Lord and theirs (Quran 5:72, quoted above), and it records what he did say:")
                        ScriptureQuote(quran: "43:63-64")
                        ArticleParagraph(verbatim: "And on the Day of Judgement he will disown those who worshipped him (Quran 5:116-117, quoted above).")

                        ArticleParagraph(articleMarkdown: "**Did Jesus die on the cross?**")
                        ArticleParagraph(verbatim: "No. The Quran states that they neither killed nor crucified him, but another was made to resemble him (Quran 4:157-158, quoted above). Allah said to him:")
                        ScriptureQuote(quran: "3:55", words: 3...11)
                        ArticleParagraph(verbatim: "Ibn Kathir relates from Ibn Abbas (may Allah be pleased with them) that when the house was surrounded, the likeness of Jesus was cast upon one of his companions, who was taken and crucified while Jesus was raised alive. Even the early history of Christianity shows the disagreement the Quran describes: the church father Irenaeus records that the followers of Basilides, in the second century, held that another man was crucified in his place (Against Heresies 1.24.4). Jesus did not die then; he will return, and the Prophet (peace be upon him) told us what follows:")
                        ScriptureQuote(hadith: "abudawud:4324", cite: "Sunan Abi Dawud 4324; graded Sahih by al-Albani", arabic: 72...84, english: 83...107)

                        ArticleParagraph(articleMarkdown: "**Was Jesus the son of God?**")
                        ArticleParagraph(verbatim: "No. The Quran’s rejection of this (Quran 19:88-93 and 112:1-4, quoted above) is reasoned, not merely asserted:")
                        ScriptureQuote(quran: "6:101")
                        ScriptureQuote(quran: "2:116-117")
                        ArticleParagraph(verbatim: "A son requires a mate, a beginning, and a likeness to the father; none of that is possible for the One who created everything. When the Bible calls Adam, Israel, David and the peacemakers sons of God, it means beloved servants, and that is what Jesus was, as Allah says of every single creature:")
                        ScriptureQuote(quran: "19:93")

                        ArticleParagraph(articleMarkdown: "**Who was Paul, and why does it matter?**")
                        ArticleParagraph(verbatim: "Paul (Saul of Tarsus) never met Jesus in his lifetime. He persecuted his followers, then reported a vision of him (Acts 9). Thirteen letters of the New Testament are attributed to him, and they, not the words of Jesus, are the source of the doctrines that the death of Jesus atones for sin and that the Law of Moses is finished for believers (Romans 10:4, Galatians 2-3). He clashed with Peter, the chief of the disciples, over whether Gentile converts must keep the Law (Galatians 2:11-14), and the Ebionites, the early Jewish followers of Jesus, rejected him as an apostate from the Law (Irenaeus, Against Heresies 1.26.2). It matters because a religion built on a man who never heard Jesus, and who overrode those who did, is not the religion of Jesus. The Quran describes the pattern:")
                        ScriptureQuote(quran: "5:14", words: 0...11)

                        ArticleParagraph(articleMarkdown: "**Is the Bible the word of God?**")
                        ArticleParagraph(verbatim: "Muslims believe that Allah revealed the Tawrah to Musa, the Zabur to Dawud and the Injil (الإِنجِيل, the Gospel) to Isa, and that the books in circulation today contain some of that revelation mixed with the writing, editing, and translating of men. The Quran says of the People of the Scripture:")
                        ScriptureQuote(quran: "2:79", words: 0...14)
                        ScriptureQuote(quran: "3:78")
                        ScriptureQuote(quran: "5:13", words: 7...15)
                        ArticleParagraph(verbatim: "The Quran says the same of the Torah: a party of them distorted it after they had understood it (Quran 2:75). The manuscripts confirm it. The last twelve verses of Mark (16:9-20) and the story of the woman taken in adultery (John 7:53-8:11) are absent from the oldest complete manuscripts, Codex Sinaiticus and Codex Vaticanus of the fourth century. The one verse that states the Trinity in so many words (1 John 5:7 in the King James Version) is missing from every early Greek manuscript and is dropped by modern translations. The thousands of surviving manuscripts differ from one another in countless readings, and no original of any book exists. The Quran, by contrast, was memorised and written down in the Prophet’s lifetime, and Allah guaranteed its preservation (Quran 15:9).")
                        ScriptureQuote(quran: "2:75")
                        ScriptureQuote(quran: "15:9")

                        ArticleParagraph(articleMarkdown: "**Did Jesus foretell Muhammad?**")
                        ArticleParagraph(verbatim: "Yes, as the Quran states (Quran 61:6 and 7:157, quoted above). Jesus promised “another Comforter” who would abide forever, “the Spirit of truth,” who “shall not speak of himself; but whatsoever he shall hear, that shall he speak” and who “will shew you things to come” (John 14:16, 16:13). Christians read this as the Holy Spirit, since John 14:26 names him so; Muslims, following Quran 61:6, read it as pointing to Ahmad, and Ibn Taymiyyah argued in al-Jawaab as-Sahih that one who “shall not speak of himself” and “will shew you things to come” is a human messenger who conveys only what he is given, which is exactly how the Quran describes Muhammad (peace be upon him):")
                        ScriptureQuote(quran: "53:3-4")
                        ArticleParagraph(verbatim: "The Jews of Jesus’s time were themselves awaiting three figures: the Messiah, Elijah, and “that Prophet” (John 1:19-21, 25), the prophet like Moses of Deuteronomy 18:18. Ibn al-Qayyim gathered these prophecies in Hidaayat al-Hayaara fi Ajwibat al-Yahood wan-NaSaara, and Ibn Taymiyyah in al-Jawaab as-Sahih.")

                        ArticleParagraph(articleMarkdown: "**Do Muslims worship Muhammad?**")
                        ArticleParagraph(verbatim: "No, and Islam forbids it more strictly than any religion forbids anything. Muslims are not “Muhammadans”: they worship Allah alone and follow Muhammad (peace be upon him) as His messenger. Allah commanded him to say:")
                        ScriptureQuote(quran: "18:110", words: 0...10)
                        ScriptureQuote(quran: "7:188", words: 0...10)
                        ArticleParagraph(verbatim: "He himself forbade what the Christians did with Jesus:")
                        ScriptureQuote(hadith: "bukhari:3445", cite: "Sahih al-Bukhari 3445", arabic: 36...49, english: 6...35)
                        ScriptureQuote(hadith: "bukhari:1330", cite: "Sahih al-Bukhari 1330, Sahih Muslim 529", arabic: 36...43, english: 10...28)
                        ArticleParagraph(verbatim: "When he died, Abu Bakr (may Allah be pleased with him) stood and said, “Whoever worshipped Muhammad, then Muhammad is dead; but whoever worshipped Allah, then Allah is alive and shall never die,” and recited (Sahih al-Bukhari 3667):")
                        ScriptureQuote(quran: "3:144", words: 0...15)
                        ScriptureQuote(hadith: "bukhari:3667", cite: "Sahih al-Bukhari 3667", arabic: 123...144, english: 134...162)

                        ArticleParagraph(articleMarkdown: "**Will Jesus return?**")
                        ArticleParagraph(verbatim: "Yes, as the hadith quoted above states (Sahih al-Bukhari 3448, Sahih Muslim 155). He will descend, kill the false messiah (the Dajjal) (Sahih Muslim 2937), break the cross, and rule by the Quran; every Christian and Jew alive will then believe in him as he truly is.")
                        ScriptureQuote(hadith: "muslim:2937a", cite: "Sahih Muslim 2937", arabic: 359...364, english: 599...621)
                        ArticleParagraph(verbatim: "The Quran points to this:")
                        ScriptureQuote(quran: "43:61")
                        ScriptureQuote(quran: "4:159")
                        ArticleParagraph(verbatim: "Ibn Kathir explains, following Ibn Jareer at-Tabari, that “before his death” means before the death of Jesus: when he returns, the People of the Scripture who remain will believe in him as the servant and messenger of Allah, and Abu Hurayrah (may Allah be pleased with him) recited this very ayah after narrating the hadith of his descent.")

                        ArticleParagraph(articleMarkdown: "**Was Islam spread by the sword?**")
                        ArticleParagraph(verbatim: "No. Jihad was legislated to repel aggression and to remove those who bar people from hearing the message, but faith itself cannot be compelled, and Allah forbids trying:")
                        ScriptureQuote(quran: "2:256", words: 0...8)
                        ScriptureQuote(quran: "10:99")
                        ArticleParagraph(verbatim: "The Prophet’s own practice shows it. The Christians of Najraan sent their leaders to Madinah; after debate they declined Islam, made a treaty that left them their religion and their churches, and asked him to send a trustworthy man back with them, and he sent Abu Ubaydah (may Allah be pleased with him) (Sahih al-Bukhari 4380); the terms of the treaty are recorded by Abu Yusuf in Kitaab al-Kharaaj and al-Balaadhuri in FutooH al-Buldaan. He forbade the killing of women and children in war (Sahih al-Bukhari 3015) and commanded that the Copts of Egypt be treated well when the Muslims reached them (Sahih Muslim 2543). The assurance of Umar (may Allah be pleased with him) to the Christians of Jerusalem guaranteed their churches and crosses (Taareekh at-Tabari 3/609). The ancient churches of Egypt and Syria are still standing and still in use after fourteen centuries of Muslim rule; had Islam been spread by the sword, they would not be. And the lands with the largest Muslim populations today, in the islands and coasts of the East, were reached by merchants and preachers, not by armies.")
                        ScriptureQuote(hadith: "bukhari:4380", cite: "Sahih al-Bukhari 4380", arabic: 20...107, english: 0...147)
                        ScriptureQuote(hadith: "bukhari:3015", cite: "Sahih al-Bukhari 3015", arabic: 22...44, english: 0...24)
                        ScriptureQuote(hadith: "muslim:2543b", cite: "Sahih Muslim 2543", arabic: 39...55, english: 0...42)
                        ArticleParagraph(verbatim: "Allah commands:")
                        ScriptureQuote(quran: "60:8")

                        ArticleParagraph(articleMarkdown: "**Can Muslims eat the food of Christians and marry their women?**")
                        ScriptureQuote(quran: "5:5", words: 0...22)
                        ArticleParagraph(verbatim: "Ibn Abbas (may Allah be pleased with them) explained that “their food” means their slaughtered animals, as al-Bukhari records in the chapter on the slaughter of the People of the Scripture. Pork, wine, and carrion remain forbidden, and the meat must be properly slaughtered, not strangled or beaten to death (Quran 5:3). A Muslim man may marry a chaste Christian woman; she keeps her religion, and their children are raised as Muslims. A Muslim woman may not marry a non-Muslim (Quran 2:221). These rulings show how Islam sees the People of the Scripture: nearer to the Muslims than the idolaters, and called to the truth.")
                        ScriptureQuote(quran: "5:3", words: 0...12)
                        ScriptureQuote(quran: "2:221", words: 12...16)

                        ArticleParagraph(articleMarkdown: "**Are Christians going to Hell?**")
                        ArticleParagraph(verbatim: "Whoever hears the message of Muhammad (peace be upon him) and dies rejecting it is not saved by attributing a son to Allah. The Quran says so of those who call Allah the Messiah or one of three (Quran 5:72-73, quoted above), and adds:")
                        ScriptureQuote(quran: "3:85")
                        ScriptureQuote(hadith: "muslim:153", cite: "Sahih Muslim 153", arabic: 29...54, english: 0...52)
                        ArticleParagraph(verbatim: "At the same time the Quran does not treat them as one mass (Quran 3:113). It praises those among the People of the Scripture who believed, and it records what is good in the Christians in particular:")
                        ScriptureQuote(quran: "3:113")
                        ScriptureQuote(quran: "3:199")
                        ScriptureQuote(quran: "5:82", words: 10...26)
                        ArticleParagraph(verbatim: "As for the ayah that promises reward to Jews, Christians and Sabians who believed and did righteousness (Quran 2:62), Ibn Kathir explains that it concerns those who followed their own prophet in his time, before the next was sent: after Muhammad (peace be upon him) nothing is accepted except following him, as Ibn Abbas said and as 3:85 makes clear.")
                        ScriptureQuote(quran: "2:62")
                        ArticleParagraph(verbatim: "And Allah does not punish one whom the message never reached:")
                        ScriptureQuote(quran: "17:15", words: 15...20)
                        ArticleParagraph(verbatim: "So the question is not about a label but about knowing the truth and rejecting it. Judgement of individuals belongs to Allah; the Muslim’s duty is to convey the message with wisdom and good instruction (Quran 16:125).")
                        ScriptureQuote(quran: "16:125", words: 0...10)

                        ArticleParagraph(articleMarkdown: "**What did Jesus actually teach?**")
                        ArticleParagraph(verbatim: "The same religion as every prophet. In the Gospels he named the first commandment as the oneness of God (Mark 12:29); said he came to fulfil the Law of Moses, not to destroy it (Matthew 5:17); prayed with his face to the ground (Matthew 26:39); fasted forty days (Matthew 4:2); was circumcised on the eighth day (Luke 2:21); said “my Father is greater than I” (John 14:28); greeted his disciples with “Peace be unto you” (John 20:19); and called God “my Father, and your Father; and my God, and your God” (John 20:17). A man who prostrates, fasts, keeps the Law, avoids pork, and says that God is greater than himself is recognisably a Muslim. The Quran gives his message:")
                        ScriptureQuote(quran: "3:50-51")
                        ScriptureQuote(quran: "19:31", words: 5...10)

                        ArticleParagraph(articleMarkdown: "**Is “Allah” a different god from the God of the Bible?**")
                        ArticleParagraph(verbatim: "No. Allah is the Arabic word for God, the one Creator. Arabic-speaking Christians and Jews have always said Allah, and Arabic Bibles use the word on every page; the Prophet’s own father was named Abdullah, servant of Allah, before Islam. The language of Jesus, Aramaic, calls God Alaha, and the Hebrew of the Torah uses Eloah and Elohim, all from the same Semitic root. The Quran itself counts churches and synagogues among the places in which the name of Allah is mentioned:")
                        ScriptureQuote(quran: "22:40", words: 11...26)
                        ArticleParagraph(verbatim: "The difference is not the name but the description, and the Muslim invites the Christian to describe Him as Jesus did.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Was Islam spread by the sword?**")
                        ArticleParagraph(verbatim: "No. Jihad was legislated to repel aggression and to remove those who bar people from hearing the message, but faith itself cannot be compelled, and Allah forbids trying:")
                        ScriptureQuote(quran: "2:256", words: 0...8)
                        ScriptureQuote(quran: "10:99")
                        ArticleParagraph(verbatim: "The ancient churches of Egypt and Syria are still standing and still in use after fourteen centuries of Muslim rule; had Islam been spread by the sword, they would not be. And the lands with the largest Muslim populations today, in the islands and coasts of the East, were reached by merchants and preachers, not by armies.")
                        ArticleParagraph(verbatim: "Allah commands:")
                        ScriptureQuote(quran: "60:8")

                        ArticleParagraph(articleMarkdown: "**Are Christians going to Hell?**")
                        ArticleParagraph(verbatim: "Whoever hears the message of Muhammad (peace be upon him) and dies rejecting it is not saved by attributing a son to Allah. The Quran says so of those who call Allah the Messiah or one of three (Quran 5:72-73, quoted above), and adds:")
                        ScriptureQuote(quran: "3:85")
                        ScriptureQuote(hadith: "muslim:153", cite: "Sahih Muslim 153", arabic: 29...54, english: 0...52)
                        ArticleParagraph(verbatim: "At the same time the Quran does not treat them as one mass (Quran 3:113). It praises those among the People of the Scripture who believed, and it records what is good in the Christians in particular:")
                        ScriptureQuote(quran: "3:113")
                        ScriptureQuote(quran: "3:199")
                        ScriptureQuote(quran: "5:82", words: 10...26)
                        ArticleParagraph(verbatim: "As for the ayah that promises reward to Jews, Christians and Sabians who believed and did righteousness (Quran 2:62), Ibn Kathir explains that it concerns those who followed their own prophet in his time, before the next was sent: after Muhammad (peace be upon him) nothing is accepted except following him, as Ibn Abbas said and as 3:85 makes clear.")
                        ScriptureQuote(quran: "2:62")
                        ArticleParagraph(verbatim: "And Allah does not punish one whom the message never reached:")
                        ScriptureQuote(quran: "17:15", words: 15...20)
                        ArticleParagraph(verbatim: "So the question is not about a label but about knowing the truth and rejecting it. Judgement of individuals belongs to Allah; the Muslim’s duty is to convey the message with wisdom and good instruction (Quran 16:125).")
                        ScriptureQuote(quran: "16:125", words: 0...10)
                    }
                }

                Section(header: ArticleHeader("THE INVITATION")) {
                    ScriptureQuote(quran: "3:64")

                    ArticleParagraph(verbatim: "The Quran also notes what is good in them, that among them are priests and monks who are not arrogant (Quran 5:82), and commands kindness and justice to those who do not fight the Muslims (Quran 60:8). The Muslim invites the Christian to the religion of Jesus himself: one God, worshipped alone, and His messenger obeyed.")
                    ArticleTreeCard("The religion of Jesus himself", note: "What the Muslim invites the Christian to", branches: [
                        ArticleBranch("One God"),
                        ArticleBranch("Worshipped alone"),
                        ArticleBranch("His messenger obeyed"),
                    ])
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Islam gives Jesus his true place: a mighty messenger and the word of Allah, not God and not His son. He ate food, prayed, and called to the worship of his Lord and ours, and he foretold the one who would come after him.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**NaSaara (النَّصَارَى)**: the Quran’s name for the Christians. Ibn Kathir (may Allah have mercy on him) gives two derivations in his tafsir of 2:62: from **an-NaaSirah (النَّاصِرَة)**, Nazareth, the town of Jesus, or from **naSr (نَصر)**, help, because they helped one another, as the disciples answered when Jesus asked who would be his helpers for Allah (Quran 3:52, 61:14):")
                        ScriptureQuote(quran: "3:52", words: 11...20)
                        ScriptureQuote(quran: "61:14", words: 6...20)

                        ArticleParagraph(articleMarkdown: "**Ahl al-Kitaab (أَهلُ الكِتَاب)**: “the People of the Scripture,” the Jews and the Christians, the two communities that received a revealed Book before the Quran. Islam gives them a standing distinct from the idolaters: their slaughtered meat and their chaste women are lawful to Muslims (Quran 5:5), they are to be argued with only in the best manner (Quran 29:46), and yet their doctrines are refuted without apology (Quran 4:171).")

                        ArticleParagraph(articleMarkdown: "**Isa ibn Maryam (عِيسَى ابنُ مَريَم)**: Jesus, the son of Mary. The Quran names him by his mother, a standing reminder that he had no father, and mentions him by name more often than it mentions Muhammad (peace be upon them both). Muslims say “alayhis-salaam” (peace be upon him) after his name as after every prophet.")

                        ArticleParagraph(articleMarkdown: "**Al-MaseeH (المَسِيح)**: “the Messiah,” from **masaHa (مَسَحَ)**, to wipe or to anoint; the Hebrew mashiah and the Greek christos mean the same, “the anointed one.” Ibn Kathir notes several explanations of the name, among them that he wiped over the sick and they were healed by Allah’s permission. The Quran confirms that this title belongs to Jesus alone, so a Muslim who says “Messiah” affirms exactly what the Jews denied:")
                        ScriptureQuote(quran: "3:45", words: 3...19)

                        ArticleParagraph(articleMarkdown: "**Injil (الإِنجِيل)**: from the Greek euangelion, “good news”: the revelation Allah gave to Jesus. It is not the same thing as the four Gospels. The Injil of the Quran is what Jesus received and taught, and no copy of it survives in the tongue he spoke:")
                        ScriptureQuote(quran: "5:46", words: 12...16)

                        ArticleParagraph(articleMarkdown: "**The Gospels (الأَنَاجِيل)**: Matthew, Mark, Luke and John, the four accounts of Jesus at the start of the New Testament. They were written in Greek by others, decades after him (scholars date them to roughly 65–100 CE), while Jesus spoke Aramaic; their authors do not name themselves, and the titles were attached later. So they are at best reports about Jesus containing some of his words in translation, not the Injil itself. Muslims judge their contents by the Quran: what agrees with it is accepted, what contradicts it is rejected, and the rest is left alone.")

                        ArticleParagraph(articleMarkdown: "**The Bible**: the Old Testament (the Jewish scriptures) and the New Testament (Gospels, Acts, the letters, Revelation). Protestants count 66 books and Catholics 73 (adding the books they call deuterocanonical), and the Orthodox churches count more still. The list itself was fixed by councils of bishops, at Hippo (393 CE) and Carthage (397 CE), and for Catholics finally at Trent (1546 CE). A book whose table of contents was voted on by men centuries after Jesus is not what Islam means by the Injil.")

                        ArticleParagraph(articleMarkdown: "**Paul of Tarsus (بُولُس)**: a Jew of Tarsus who persecuted the followers of Jesus, never met him in his lifetime, and then reported a vision of him on the road to Damascus (Acts 9). Thirteen letters of the New Testament are attributed to him, more than to any other writer, and they, not the words of Jesus, are the source of the doctrines that the death of Jesus atones for sin and that the Law of Moses is no longer binding (Romans 10:4, Galatians 3). Jesus himself said he came to fulfil the Law, not to destroy it (Matthew 5:17). Muslim scholars who examined the Christian texts, such as Ibn Hazm in al-FiSal and Ibn Taymiyyah in al-Jawaab as-Sahih, traced the alteration of the religion of the Messiah to those who came after him.")

                        ArticleParagraph(articleMarkdown: "**Trinity (التَّثلِيث)**: the doctrine that God is one essence in three persons, Father, Son and Holy Spirit. The word is not in the Bible. The doctrine was defined at the Council of Nicaea (325 CE), which declared the Son “of one substance” with the Father, and completed at the Council of Constantinople (381 CE), which added the Holy Spirit. The Quran names it and rejects it (Quran 4:171, 5:73).")

                        ArticleParagraph(articleMarkdown: "**Incarnation (التَّجَسُّد)**: the belief that God became flesh in Jesus. Islam holds that the Creator does not enter His creation: Jesus was a word from Allah cast to Maryam, a human being who ate food like his mother (Quran 5:75).")

                        ArticleParagraph(articleMarkdown: "**Crucifixion (الصَّلب)**: Christianity teaches that Jesus was crucified, died, and rose on the third day. The Quran denies that he was killed or crucified: another was made to resemble him, and Allah raised him alive (Quran 4:157-158).")

                        ArticleParagraph(articleMarkdown: "**Atonement and original sin (الفِدَاء والخَطِيئَة الأَصلِيَّة)**: the Western Christian doctrine (Catholic and Protestant) that all mankind inherits the guilt of Adam, and the Eastern doctrine of inherited death and corruption; all agree that it is removed only through the sacrifice of the son of God. Islam teaches that Adam repented and was forgiven (Quran 2:37), that no soul bears the burden of another (Quran 6:164), and that Allah forgives whom He wills directly, without a victim (Quran 39:53).")

                        ArticleParagraph(articleMarkdown: "**“Son of God” (ابنُ اللَّهِ)**: in the Bible the phrase is used loosely. Adam is “the son of God” (Luke 3:38), Israel is God’s “firstborn son” (Exodus 4:22), David is told “Thou art my Son” (Psalm 2:7), and the peacemakers “shall be called the children of God” (Matthew 5:9). It meant a beloved and obedient servant. Later Christians made it literal for Jesus alone, and the Quran rejects that in the strongest terms (Quran 9:30, 19:88-93, 112:1-4).")
                        ScriptureQuote(quran: "9:30", words: 5...9)

                        ArticleParagraph(articleMarkdown: "**The Holy Spirit (رُوحُ القُدُس)**: in the Quran RooH al-Qudus is the angel Jibril, by whom Allah supported Jesus (Quran 2:87, 5:110) and by whom He sent down the Quran:")
                        ScriptureQuote(quran: "2:87", words: 8...15)
                        ScriptureQuote(quran: "5:110", words: 11...14)
                        ScriptureQuote(quran: "16:102")
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) prayed for the poet Hassaan ibn Thaabit (may Allah be pleased with him) with the same words, and in another narration named the angel:")
                        ScriptureQuote(hadith: "bukhari:453", cite: "Sahih al-Bukhari 453, Sahih Muslim 2485", arabic: 41...54, english: 17...33)
                        ScriptureQuote(hadith: "bukhari:3213", cite: "Sahih al-Bukhari 3213", arabic: 27...33, english: 6...15)
                        ArticleParagraph(verbatim: "So the Holy Spirit is a created angel, not a person of the Godhead.")

                        ArticleParagraph(articleMarkdown: "**Kalimat Allah and RooH minhu (كَلِمَةُ اللهِ ورُوحٌ مِنه)**: Jesus is called “His word” and “a soul from Him” (Quran 4:171, quoted above). Ibn Kathir explains that he is a word from Allah because he was created by Allah’s word “Be,” without a father, not because he is a part of Allah’s speech; and “a spirit from Him” means a spirit created by Him, just as Allah says He subjected to us all that is in the heavens and the earth “from Him” (Quran 45:13), that is, as His creation, not from His essence.")
                        ScriptureQuote(quran: "45:13", words: 0...9)
                        ArticleParagraph(verbatim: "The angel said to Maryam:")
                        ScriptureQuote(quran: "3:47", words: 10...22)

                        ArticleParagraph(articleMarkdown: "**Maryam (مَريَم)**: Mary, the daughter of Imran, the only woman named in the Quran, and a surah bears her name. She was chosen above the women of the worlds (Quran 3:42, quoted above), conceived Jesus as a virgin, and is called a supporter of truth (Quran 5:75). Muslims honour her without worshipping her, and the Quran rejects taking her as a deity besides Allah (Quran 5:116):")
                        ScriptureQuote(quran: "19:20")
                        ScriptureQuote(quran: "66:12")

                        ArticleParagraph(articleMarkdown: "**The Hawaariyyoon (الحَوَارِيُّون)**: the disciples of Jesus, from **Hawar (حَوَر)**, whiteness, said to refer to their white garments or to the purity of their hearts. They declared themselves Muslims (Quran 3:52, quoted above), asked Allah for a table from heaven (Quran 5:112-115), and were supported against those who disbelieved (Quran 61:14).")
                        ScriptureQuote(quran: "5:112")

                        ArticleParagraph(articleMarkdown: "**Arius (آرِيُوس) and the early Christians who denied the Trinity**: Arius (d. 336 CE), a priest of Alexandria, taught that the Son was created and had a beginning, and that the Father alone is God without beginning. His view was condemned at Nicaea, yet for decades afterwards much of the church, and later whole Gothic nations, held it. Before him the Ebionites, described by the church fathers Irenaeus and Eusebius, held Jesus to be a man and not God, kept the Law of Moses, and rejected Paul. The Quran’s account of Jesus was therefore not foreign to early Christianity; it was the side that lost.")

                        ArticleParagraph(articleMarkdown: "**Catholic, Orthodox, Protestant**: the three main branches of Christianity. The Catholic Church under the Pope of Rome and the Eastern Orthodox churches divided in 1054 CE; the Protestants broke from Rome in the Reformation begun by Martin Luther in 1517 CE, rejecting papal authority and holding to the Bible alone. All three affirm the Trinity, the Incarnation, and the Crucifixion; they differ over authority, sacraments, and the saints. Islam’s discussion with them concerns what all three share.")

                        ArticleParagraph(articleMarkdown: "**The “Gospel of Barnabas”**: a book that presents Jesus as foretelling Muhammad by name. Muslims should not rely on it. No manuscript of it older than the sixteenth century is known, it contains historical errors, and it even denies that Jesus is the Messiah, which contradicts the Quran (Quran 3:45). The case of Islam rests on the Quran and the Sunnah, not on disputed books.")
                    }
                }

                // Where the same question is argued at length (Proving Islam, 2026-09-29).
                Section(header: ArticleHeader("GO DEEPER")) {
                    ArticleDoorRow(door: .article("ProvingJesusView"))
                    ArticleDoorRow(door: .article("ProvingBibleView"))
                    ArticleDoorRow(door: .provingIslam)
                }

                ArticleSourcesSection(article: "ChristianityAnswerView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Answering Christianity")
        .englishArticle().selectableArticleList(article: "ChristianityAnswerView")
    }
}

struct JudaismAnswerView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Muslims believe in Musa (Moses), the Torah, and all the prophets of the Children of Israel. The Quran answers the rejection of Jesus and Muhammad, the changing of the scripture, and the claim of a chosen race, and calls the Jews back to the covenant of their own prophets.")
                    #if os(iOS)
                    ArticleFigureCard("ibrahimTree")
                    #endif
                }

                Section(header: ArticleHeader("WHAT MUSLIMS BELIEVE")) {
                    ArticleParagraph(articleMarkdown: "Islam affirms **Musa (مُوسَى)** as one of the five greatest messengers, the **Tawrah (التَّورَاة)** as revelation, and Ibrahim, Ishaq, Ya‘qub, Yusuf, Dawud, Sulayman, and the other prophets of the Children of Israel, and it forbids distinguishing between them:")
                    ScriptureQuote(quran: "2:136")

                    ScriptureQuote(quran: "5:44", words: 0...5)
                    ArticleTreeCard("What Islam affirms", note: "Musa, the Tawrah, and the prophets of the Children of Israel. It forbids distinguishing between them.", branches: [
                        ArticleBranch("Musa", arabic: "مُوسَى", "One of the five greatest messengers."),
                        ArticleBranch("The Tawrah", arabic: "التَّورَاة", "Affirmed as revelation."),
                        ArticleBranch("The prophets", "Ibrahim, Ishaq, Ya‘qub, Yusuf, Dawud, Sulayman, and the others."),
                    ])

                    ArticleParagraph(verbatim: "When the Prophet (peace be upon him) came to Madinah and found the Jews fasting Ashura for the deliverance of Musa, he said, “We have more right to Musa than you,” fasted it, and commanded fasting it (Sahih al-Bukhari 2004). Moses is a Muslim’s prophet, mentioned in the Quran more than any other.")
                    ScriptureQuote(hadith: "bukhari:2004", cite: "Sahih al-Bukhari 2004", arabic: 26...66, english: 0...71)
                }

                Section(header: ArticleHeader("1. THE COVENANT AND THE PROPHETS WHO CAME AFTER")) {
                    ArticleParagraph(verbatim: "Allah reminds the Children of Israel of His favour upon them and of the covenant they gave, to believe in what He would send after Musa:")
                    ScriptureQuote(quran: "2:40-41")

                    ScriptureQuote(quran: "2:87")

                    ArticleParagraph(verbatim: "Believing in Moses and rejecting Jesus and Muhammad is not faith in God; it is choosing among His messengers:")
                    ScriptureQuote(quran: "4:150-151")
                    ArticleVersus(ArticleVersus.Side("Choosing among His messengers", caption: "Believing in Moses and rejecting Jesus and Muhammad is not faith in God."),
                                  ArticleVersus.Side("The covenant they gave", caption: "To believe in what Allah would send after Musa."), quranic: false, correct: .right)
                }

                Section(header: ArticleHeader("2. MUHAMMAD IS IN THEIR SCRIPTURE")) {
                    ScriptureQuote(quran: "2:146")

                    ScriptureQuote(quran: "7:157", words: 0...11)

                    ArticleParagraph(verbatim: "Moses told his people that God would raise up for them “a Prophet from among their brethren, like unto thee,” and put His words in his mouth (Deuteronomy 18:18): Ibn Taymiyyah (al-Jawaab as-Sahih 5/157, 5/188) and Ibn al-Qayyim (Hidaayat al-Hayaara, pp. 119–121) read the prophet like Moses, with a law, a nation, and victory, as Muhammad (peace be upon him), since no Israelite prophet after Moses matched him in that; Ibn al-Qayyim adds that “their brethren” are the children of Ishmael. The rabbi Abdullah ibn Salaam knew on first seeing his face in Madinah that it was not the face of a liar (Jami‘ at-Tirmidhi 2485; graded Sahih by al-Albani), tested him with questions “that only a prophet knows,” and declared, “I testify that you are the Messenger of Allah” (Sahih al-Bukhari 3329).")
                    ScriptureQuote(hadith: "tirmidhi:2485", cite: "Jami‘ at-Tirmidhi 2485; graded Sahih by al-Albani", arabic: 58...72, english: 41...64)
                    ScriptureQuote(hadith: "bukhari:3329", cite: "Sahih al-Bukhari 3329", arabic: 134...138, english: 180...194)
                    ArticleChainDiagram([
                        ArticleChainLink("The promise to Moses", "God would raise up “a Prophet from among their brethren, like unto thee,” and put His words in his mouth"),
                        ArticleChainLink("“Their brethren”", "the children of Ishmael"),
                        ArticleChainLink("“Like unto thee”", "like Moses, with a law, a nation, and victory; no Israelite prophet after Moses matched him in that"),
                        ArticleChainLink("Muhammad ﷺ", "the prophet like Moses"),
                    ], caption: "Deuteronomy 18:18 as Ibn Taymiyyah and Ibn al-Qayyim read it")
                    #if os(iOS)
                    ArticleFigureCard("isaiahMap")
                    #endif
                }

                Section(header: ArticleHeader("3. THE SCRIPTURE WAS CHANGED")) {
                    ArticleRootCard("tahrif")
                    ScriptureQuote(quran: "5:13", words: 0...15)

                    ScriptureQuote(quran: "2:79", words: 0...14)

                    ArticleParagraph(verbatim: "The Torah of Moses was revelation; the text that exists today was written down and transmitted by hands after him, as its own tradition concedes for its closing verses (Talmud, Bava Batra 15a) and as academic scholars of the text hold for much more, and it contains the account of Moses’ death and burial. The Quran, by contrast, is guarded by Allah (Quran 15:9), memorised in full by millions, and unchanged since it was revealed.")
                    ScriptureQuote(quran: "15:9")
                    ArticleVersus(ArticleVersus.Side("The Torah today", caption: "The Torah of Moses was revelation. The text that exists today was written down and transmitted by hands after him, and contains the account of his death and burial."),
                                  ArticleVersus.Side("The Quran", caption: "Guarded by Allah (Quran 15:9), memorised in full by millions, and unchanged since it was revealed."), quranic: false, correct: .right)
                }

                Section(header: ArticleHeader("4. NO CHOSEN RACE")) {
                    ArticleParagraph(verbatim: "The Children of Israel were favoured with prophets and revelation, and the Quran says so (Quran 2:47). But favour is a trust, not a bloodline, and nobility before Allah is by faith and righteousness alone:")
                    ScriptureQuote(quran: "49:13", words: 0...15)

                    ScriptureQuote(quran: "62:6")

                    ArticleParagraph(verbatim: "Ibrahim, whom both peoples claim, was neither a Jew nor a Christian:")
                    ScriptureQuote(quran: "3:67-68")
                    ArticleTableCard("Favour is a trust, not a bloodline", columns: ["The matter", "What the Quran says"], rows: [
                        ["The favour", "The Children of Israel were favoured with prophets and revelation (Quran 2:47)"],
                        ["Nobility", "Before Allah it is by faith and righteousness alone"],
                        ["Ibrahim", "Neither a Jew nor a Christian, though both peoples claim him"],
                    ])
                    #if os(iOS)
                    ArticleFigureCard("ibrahimYears")
                    #endif
                }

                Section(header: ArticleHeader("5. WHAT THE QURAN CONDEMNS AND WHAT IT DOES NOT")) {
                    ArticleParagraph(verbatim: "The Quran’s censure is of those who broke the covenant, killed the prophets, and concealed the truth, not of a people as such. It says of the People of the Scripture:")
                    ScriptureQuote(quran: "3:113-114")
                    ArticleTreeCard("The Quran’s censure", note: "Not of a people as such, but of those who:", branches: [
                        ArticleBranch("Broke the covenant"),
                        ArticleBranch("Killed the prophets"),
                        ArticleBranch("Concealed the truth"),
                    ])

                    ArticleParagraph(verbatim: "Jews who accepted Islam, such as Abdullah ibn Salaam, are among the Companions, and the Prophet (peace be upon him) dealt justly with the Jews of Madinah by treaty, and Umar made fulfilling Allah’s covenant with the People of the Scripture part of his final advice (Sahih al-Bukhari 3162).")
                    ScriptureQuote(hadith: "bukhari:3162", cite: "Sahih al-Bukhari 3162", arabic: 32...39, english: 15...48)
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Do Muslims believe in Moses and the Torah?**")
                        ArticleParagraph(verbatim: "Yes, as the ayah of faith in all the prophets (Quran 2:136, quoted above) and the Prophet’s fasting of Ashura for the deliverance of Musa (Sahih al-Bukhari 2004) show. Musa is one of the five messengers of firm resolve, and Allah honoured him by speaking to him directly:")
                        ScriptureQuote(quran: "4:164", words: 10...13)
                        ScriptureQuote(quran: "2:53")
                        ArticleParagraph(verbatim: "When a Muslim struck a Jew who had sworn by the one who preferred Musa over all people, the Prophet (peace be upon him) rebuked the Muslim:")
                        ScriptureQuote(hadith: "bukhari:2411", cite: "Sahih al-Bukhari 2411", arabic: 90...109, english: 89...135)

                        ArticleParagraph(articleMarkdown: "**Are the Jews the chosen people?**")
                        ArticleParagraph(verbatim: "Allah did favour Bani Isra’il (بَنُو إِسرَائِيل, the Children of Israel; Isra’il is the name Allah gave the prophet Ya‘qub) in their time, with prophets, revelation, and kingdom, and the Quran says so plainly, twice in the same surah (Quran 2:47, 2:122):")
                        ScriptureQuote(quran: "2:47")
                        ScriptureQuote(quran: "2:122")
                        ScriptureQuote(quran: "45:16")
                        ArticleParagraph(verbatim: "But the favour was a trust, conditional on the covenant, and the covenant never included the wrongdoers. When Ibrahim asked that leadership be for his descendants:")
                        ScriptureQuote(quran: "2:124", words: 15...19)
                        ArticleParagraph(verbatim: "When they claimed to be Allah’s children and beloved:")
                        ScriptureQuote(quran: "5:18", words: 0...15)
                        ArticleParagraph(verbatim: "Nobility before Allah is by piety (Quran 49:13, quoted above), and the nation Allah calls the best is defined by what it does, not by whose son it is:")
                        ScriptureQuote(quran: "3:110", words: 0...11)

                        ArticleParagraph(articleMarkdown: "**Is Islam anti-Jewish?**")
                        ArticleParagraph(verbatim: "No. The Quran’s censure is of deeds, breaking covenants, killing prophets, concealing the truth, and taking usury (Quran 4:161), and it praises the believers among the People of the Scripture in the same breath (Quran 3:113-114, quoted above):")
                        ScriptureQuote(quran: "3:199")
                        ScriptureQuote(quran: "4:161", words: 0...4)
                        ArticleParagraph(verbatim: "Even the ayah that describes the Jews of the Prophet’s time as the most hostile of people to the believers (Quran 5:82) is a report of conduct, not a verdict on descent, which is why the same Quran excepts those among them who believe (Quran 3:113-114).")
                        ScriptureQuote(quran: "5:82", words: 1...9)
                        ArticleParagraph(verbatim: "The Prophet’s own life settles the matter. Anas (may Allah be pleased with him) narrated:")
                        ScriptureQuote(hadith: "bukhari:1356", cite: "Sahih al-Bukhari 1356", arabic: 21...75, english: 0...71)
                        ScriptureQuote(hadith: "bukhari:2916", cite: "Sahih al-Bukhari 2916", arabic: 20...34, english: 0...17)
                        ScriptureQuote(hadith: "bukhari:1312", cite: "Sahih al-Bukhari 1312, Sahih Muslim 961", arabic: 40...59, english: 52...86)
                        ArticleParagraph(verbatim: "Safiyyah bint Huyayy (may Allah be pleased with her), a Mother of the Believers, was the daughter of the chief of Banu an-NaDeer; the Prophet (peace be upon him) freed her and married her (Sahih al-Bukhari 371), and when Hafsah (may Allah be pleased with her) taunted her as “the daughter of a Jew” he said:")
                        ScriptureQuote(hadith: "tirmidhi:3894", cite: "Jami‘ at-Tirmidhi 3894; graded Sahih by al-Albani", arabic: 58...69, english: 52...80)
                        ScriptureQuote(hadith: "bukhari:371", cite: "Sahih al-Bukhari 371", arabic: 141...199, english: 170...260)
                        ArticleParagraph(verbatim: "And the rule Allah laid down for every non-Muslim who is not at war with the Muslims applies to the Jews as to anyone else:")
                        ScriptureQuote(quran: "60:8")

                        ArticleParagraph(articleMarkdown: "**What happened between the Prophet and the Jewish tribes of Madinah?**")
                        ArticleParagraph(verbatim: "When the Prophet (peace be upon him) arrived in Madinah he made a written covenant with its Jewish tribes, recorded in the Seerah of Ibn Hishaam: they kept their religion and property, and each side would defend the city and not aid its enemies. The three main tribes broke it in turn. Banu Qaynuqa broke the peace after Badr and were besieged and expelled. Banu an-NaDeer plotted to kill the Prophet, were besieged, and were exiled with what their camels could carry; Surat al-Hashr describes it (Quran 59:2-4):")
                        ScriptureQuote(quran: "59:4")
                        ArticleParagraph(verbatim: "Banu QurayDhah were left in place after that, as Ibn Umar (may Allah be pleased with them) reports, until they too fought against him (Sahih al-Bukhari 4028), siding with the Confederates who besieged Madinah in the Battle of the Trench, as Surat al-Ahzab records (Quran 33:26-27). When they surrendered they chose to accept the verdict of Sa‘d ibn Mu‘adh (may Allah be pleased with him), their former ally, who ruled that the fighting men be executed and the rest taken captive, and the Prophet (peace be upon him) said he had judged with the judgement of Allah (Sahih al-Bukhari 4121); the sentence was also what their own Torah prescribes for a city taken in war (Deuteronomy 20:12-14).")
                        ScriptureQuote(hadith: "bukhari:4028", cite: "Sahih al-Bukhari 4028", arabic: 25...37, english: 0...42)
                        ScriptureQuote(hadith: "bukhari:4121", cite: "Sahih al-Bukhari 4121", arabic: 25...81, english: 0...100)
                        ArticleParagraph(verbatim: "Allah says:")
                        ScriptureQuote(quran: "33:26")
                        ArticleParagraph(verbatim: "The cause in each case was treachery and war, not religion. The Jews of Khaybar, after their defeat, were left on their land as tenants paying half the harvest (Sahih al-Bukhari 2328), and at the Prophet’s death his armour was still in pledge with a Jew (Sahih al-Bukhari 2916, quoted above).")
                        ScriptureQuote(hadith: "bukhari:2328", cite: "Sahih al-Bukhari 2328", arabic: 24...39, english: 0...29)

                        ArticleParagraph(articleMarkdown: "**Why did most Jews reject Muhammad?**")
                        ArticleParagraph(verbatim: "Not for lack of recognition. The Quran says they knew him as they knew their own sons (Quran 2:146, quoted above), and that they had been praying for his coming:")
                        ScriptureQuote(quran: "2:89", words: 16...25)
                        ScriptureQuote(quran: "2:109", words: 0...20)
                        ScriptureQuote(quran: "6:20")
                        ArticleParagraph(verbatim: "The cause the Quran names is envy that prophethood had passed from Bani Isra’il to the children of Isma‘il (Quran 2:90). The story of Abdullah ibn Salaam (may Allah be pleased with him) shows it. Before announcing his Islam he asked the Prophet (peace be upon him) to question the Jews about him; they called him the best of them and the son of the best of them, and when he then declared his faith they called him the worst of them and the son of the worst (Sahih al-Bukhari 3938).")
                        ScriptureQuote(quran: "2:90", words: 9...19)
                        ScriptureQuote(hadith: "bukhari:3938", cite: "Sahih al-Bukhari 3938", arabic: 136...204, english: 247...381)
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:3941", cite: "Sahih al-Bukhari 3941", arabic: 20...28, english: 4...20)

                        ArticleParagraph(articleMarkdown: "**Is the Torah of today preserved?**")
                        ArticleParagraph(verbatim: "Not intact. The Quran says that they distorted words, forgot a portion, and wrote with their own hands (Quran 5:13 and 2:79, quoted above), and that a party of them altered the Torah knowingly:")
                        ScriptureQuote(quran: "2:75")
                        ScriptureQuote(quran: "5:15", words: 0...15)
                        ArticleParagraph(verbatim: "The text itself bears this out. Deuteronomy 34 narrates the death of Musa. Three ancient versions of the Torah survive, the Hebrew Masoretic text, the Samaritan Pentateuch, and the Greek Septuagint, and they differ from one another in thousands of readings; in the ages of the patriarchs in Genesis 5 and 11 the differences add up to more than a thousand years of chronology. The Dead Sea Scrolls show these differing text-types already circulating side by side before the time of Jesus. The oldest complete Hebrew manuscript dates from around 1000 CE. What is true in it is confirmed by the Quran, which Allah Himself has guarded (Quran 15:9).")

                        ArticleParagraph(articleMarkdown: "**Is Muhammad mentioned in the Torah?**")
                        ArticleParagraph(verbatim: "Yes (Quran 7:157, quoted above). Abdullah ibn Amr (may Allah be pleased with them), who had read the earlier scriptures, was asked about the Prophet’s description in the Torah and answered:")
                        ScriptureQuote(hadith: "bukhari:2125", cite: "Sahih al-Bukhari 2125", arabic: 48...70, english: 50...112)
                        ArticleParagraph(verbatim: "In the Torah as it stands, Musa is promised a prophet “like unto” himself from the “brethren” of Israel (Deuteronomy 18:18), which Ibn Taymiyyah and Ibn al-Qayyim read as the children of Isma‘il, of whom Allah had promised Ibrahim twelve princes and a great nation (Genesis 17:20). The blessing of Musa says the Lord “came from Sinai, and rose up from Seir unto them; he shined forth from mount Paran” (Deuteronomy 33:2): Sinai is the revelation to Musa, Seir the land of Isa, and Paran the wilderness where Isma‘il settled (Genesis 21:21), that is, the Hijaz. Isaiah 42 foretells a servant who brings law to the nations and calls on Kedar, the son of Isma‘il (Genesis 25:13), to sing a new song. Ibn al-Qayyim gathered these in Hidaayat al-Hayaara, and Ibn Taymiyyah in al-Jawaab as-Sahih.")

                        ArticleParagraph(articleMarkdown: "**Which son did Ibrahim take to sacrifice?**")
                        ArticleParagraph(verbatim: "Isma‘il. The Quran tells the story without naming him, but the order of the narrative settles it:")
                        ScriptureQuote(quran: "37:102")
                        ScriptureQuote(quran: "37:112")
                        ArticleParagraph(verbatim: "The good news of Ishaq comes after the sacrifice, so the boy of the sacrifice was the son Ibrahim already had, Isma‘il. Moreover Ishaq was announced together with Ya‘qub, his son, to come after him (Quran 11:71), so Ibrahim could not have been commanded to sacrifice him as a boy; and the ransom of the ram is tied to the rites of Makkah, where Isma‘il was raised (Sahih al-Bukhari 3364). This is the view of Ibn Taymiyyah (Majmoo‘ al-Fataawa 4/331–336), Ibn al-Qayyim (Zad al-Ma‘aad 1/71–72), and Ibn Kathir (in his tafsir at Quran 37:101 and al-Bidaayah wan-Nihaayah 1/363–366). The Torah itself supports it: Genesis 22:2 calls the son to be sacrificed “thine only son,” and Isma‘il was born some fourteen years before Ishaq (Genesis 16:16, 21:5), so for those years he alone was the only son. Ibn Kathir regarded the name of Ishaq in that verse as an insertion (al-Bidaayah wan-Nihaayah 1/366).")
                        ScriptureQuote(quran: "11:71")
                        ScriptureQuote(hadith: "bukhari:3364", cite: "Sahih al-Bukhari 3364", arabic: 47...72, english: 25...70)

                        ArticleParagraph(articleMarkdown: "**Was Ibrahim a Jew?**")
                        ScriptureQuote(quran: "3:65")
                        ArticleParagraph(verbatim: "The Torah came centuries after Ibrahim, and the very word “Jew” comes from his great-grandson Yahoodha. He was a hanif, a Muslim (Quran 3:67-68, quoted above), and so were his sons:")
                        ScriptureQuote(quran: "2:131-132")

                        ArticleParagraph(articleMarkdown: "**What laws do Jews and Muslims share?**")
                        ArticleParagraph(verbatim: "A great deal, because the source is one. Circumcision (Sahih al-Bukhari 3356, quoted below). Dietary law: no pork, no blood, no carrion, and slaughter by the throat, so that Allah made their food lawful for Muslims:")
                        ScriptureQuote(quran: "5:5", words: 4...12)
                        ArticleParagraph(verbatim: "Fasting, which the Torah and Ashura show:")
                        ScriptureQuote(quran: "2:183", words: 3...13)
                        ArticleParagraph(verbatim: "Ritual purity, with washing after impurity and before worship (Leviticus 15, Exodus 30:19-21). Prayer at fixed times, morning, noon and evening (Daniel 6:10, Psalm 55:17), with prostration on the face (Numbers 20:6, Genesis 17:3). Modest dress and the head covering of women (Genesis 24:65). The prohibition of images and of usury among the people (Deuteronomy 23:19-20), which Islam extends to all mankind. A Jew who visits a mosque and a Muslim who visits a synagogue each recognise the other.")

                        ArticleParagraph(articleMarkdown: "**Will the Jews believe in Isa when he returns?**")
                        ScriptureQuote(quran: "4:159")
                        ArticleParagraph(verbatim: "Ibn Kathir explains, following Ibn Jareer at-Tabari, that “before his death” means before the death of Isa: when he descends, every Jew and Christian who remains will believe in him as he truly is, the servant and messenger of Allah, and Abu Hurayrah (may Allah be pleased with him) recited this ayah after narrating the hadith of his descent (Sahih al-Bukhari 3448). Before that, the Dajjal will claim to be the Messiah and gather followers from among them (Sahih Muslim 2944, quoted below), and Isa will kill him (Sahih Muslim 2937).")
                        ScriptureQuote(hadith: "bukhari:3448", cite: "Sahih al-Bukhari 3448, Sahih Muslim 155", arabic: 34...87, english: 4...144)
                        ScriptureQuote(hadith: "muslim:2937a", cite: "Sahih Muslim 2937", arabic: 359...364, english: 599...621)

                        ArticleParagraph(articleMarkdown: "**Are Jews disbelievers, and what is owed to them?**")
                        ArticleParagraph(verbatim: "Whoever hears of Muhammad (peace be upon him) and rejects him is a disbeliever in the Quran’s terms, whatever his lineage, just as the Quran says of the Christians who call Allah one of three (Quran 5:73).")
                        ScriptureQuote(quran: "5:73", words: 0...13)
                        ArticleParagraph(verbatim: "Surat al-Bayyinah opens by naming “those who disbelieved among the People of the Scripture” (Quran 98:1) and states their end:")
                        ScriptureQuote(quran: "98:1")
                        ScriptureQuote(quran: "98:6")
                        ScriptureQuote(hadith: "muslim:153", cite: "Sahih Muslim 153", arabic: 29...54, english: 0...52)
                        ArticleParagraph(verbatim: "Judgement of individuals belongs to Allah, who does not punish anyone the message never reached (Quran 17:15).")
                        ScriptureQuote(quran: "17:15", words: 15...20)
                        ArticleParagraph(verbatim: "What is owed to them in this world is justice, kindness where there is no war (Quran 60:8, quoted above), the honouring of treaties, and the protection of their lives and property:")
                        ScriptureQuote(quran: "5:8")
                        ScriptureQuote(hadith: "bukhari:3166", cite: "Sahih al-Bukhari 3166", arabic: 32...45, english: 4...31)
                        ArticleParagraph(verbatim: "Umar (may Allah be pleased with him) made fulfilling Allah’s covenant with the People of the Scripture part of his final advice (Sahih al-Bukhari 3162, mentioned above).")

                        ArticleParagraph(articleMarkdown: "**Should Muslims hate Jews?**")
                        ArticleParagraph(verbatim: "Not for their lineage. The Muslim loves and hates for the sake of Allah: he disavows disbelief and its people as Ibrahim and those with him disavowed theirs (Quran 60:4), but that enmity is for the religion held against the truth, never for a bloodline, and it never licenses injustice.")
                        ScriptureQuote(quran: "60:4", words: 9...31)
                        ArticleParagraph(verbatim: "A Jew who accepts Islam is a brother in full, as Abdullah ibn Salaam and Safiyyah were, and the Prophet (peace be upon him) rebuked his own wife for a taunt about Safiyyah’s birth (Jami‘ at-Tirmidhi 3894, quoted above). Allah commands:")
                        ScriptureQuote(quran: "5:2", words: 26...45)
                        ScriptureQuote(quran: "16:90", words: 1...13)
                        ArticleParagraph(verbatim: "Ibn Taymiyyah (may Allah have mercy on him) explains in Majmoo‘ al-Fataawa (28/208-209) that love and enmity for the sake of Allah follow faith and deeds, and Allah commands justice even toward those one opposes (Quran 5:8, quoted above). The Muslim disavows what the Jews hold against the truth and invites them to it; his enmity is for disbelief, not for descent.")

                        ArticleParagraph(articleMarkdown: "**What is the Muslim view of the Jewish expectation of a Messiah?**")
                        ArticleParagraph(verbatim: "The Messiah already came. He was Isa ibn Maryam (Quran 3:45, quoted below), and he announced the messenger who would follow him:")
                        ScriptureQuote(quran: "61:6")
                        ArticleParagraph(verbatim: "The one who will come claiming to be the awaited Messiah is the Dajjal, of whom every prophet warned his people:")
                        ScriptureQuote(hadith: "bukhari:7131", cite: "Sahih al-Bukhari 7131", arabic: 22...41, english: 4...45)
                        ArticleParagraph(verbatim: "Then the true Messiah will return (Sahih al-Bukhari 3448, Sahih Muslim 155), and those who have waited for a Messiah will find him to be the one their fathers rejected.")
                        #if os(iOS)
                        ArticleFigureCard("jewsShared")
                        #endif
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Are the Jews the chosen people?**")
                        ArticleParagraph(verbatim: "Allah did favour Bani Isra’il (بَنُو إِسرَائِيل, the Children of Israel; Isra’il is the name Allah gave the prophet Ya‘qub) in their time, with prophets, revelation, and kingdom, and the Quran says so plainly, twice in the same surah (Quran 2:47, 2:122):")
                        ScriptureQuote(quran: "2:47")
                        ScriptureQuote(quran: "2:122")
                        ScriptureQuote(quran: "45:16")
                        ArticleParagraph(verbatim: "But the favour was a trust, conditional on the covenant, and the covenant never included the wrongdoers. When Ibrahim asked that leadership be for his descendants:")
                        ScriptureQuote(quran: "2:124", words: 15...19)
                        ArticleParagraph(verbatim: "When they claimed to be Allah’s children and beloved:")
                        ScriptureQuote(quran: "5:18", words: 0...15)
                        ArticleParagraph(verbatim: "Nobility before Allah is by piety (Quran 49:13, quoted above), and the nation Allah calls the best is defined by what it does, not by whose son it is:")
                        ScriptureQuote(quran: "3:110", words: 0...11)

                        ArticleParagraph(articleMarkdown: "**Is Islam anti-Jewish?**")
                        ArticleParagraph(verbatim: "No. The Quran’s censure is of deeds, breaking covenants, killing prophets, concealing the truth, and taking usury (Quran 4:161), and it praises the believers among the People of the Scripture in the same breath (Quran 3:113-114, quoted above):")
                        ScriptureQuote(quran: "3:199")
                        ScriptureQuote(quran: "4:161", words: 0...4)
                        ArticleParagraph(verbatim: "Even the ayah that describes the Jews of the Prophet’s time as the most hostile of people to the believers (Quran 5:82) is a report of conduct, not a verdict on descent, which is why the same Quran excepts those among them who believe (Quran 3:113-114).")
                        ScriptureQuote(quran: "5:82", words: 1...9)
                        ArticleParagraph(verbatim: "The Prophet’s own life settles the matter. Anas (may Allah be pleased with him) narrated:")
                        ScriptureQuote(hadith: "bukhari:1356", cite: "Sahih al-Bukhari 1356", arabic: 21...75, english: 0...71)
                        ScriptureQuote(hadith: "bukhari:2916", cite: "Sahih al-Bukhari 2916", arabic: 20...34, english: 0...17)
                        ScriptureQuote(hadith: "bukhari:1312", cite: "Sahih al-Bukhari 1312, Sahih Muslim 961", arabic: 40...59, english: 52...86)
                        ArticleParagraph(verbatim: "Safiyyah bint Huyayy (may Allah be pleased with her), a Mother of the Believers, was the daughter of the chief of Banu an-NaDeer; the Prophet (peace be upon him) freed her and married her (Sahih al-Bukhari 371), and when Hafsah (may Allah be pleased with her) taunted her as “the daughter of a Jew” he said:")
                        ScriptureQuote(hadith: "tirmidhi:3894", cite: "Jami‘ at-Tirmidhi 3894; graded Sahih by al-Albani", arabic: 58...69, english: 52...80)
                        ScriptureQuote(hadith: "bukhari:371", cite: "Sahih al-Bukhari 371", arabic: 141...199, english: 170...260)
                        ArticleParagraph(verbatim: "And the rule Allah laid down for every non-Muslim who is not at war with the Muslims applies to the Jews as to anyone else:")
                        ScriptureQuote(quran: "60:8")
                        #if os(iOS)
                        ArticleFigureCard("jewsShared")
                        #endif
                    }
                }

                Section(header: ArticleHeader("THE INVITATION")) {
                    ScriptureQuote(quran: "3:64", words: 0...24)

                    ArticleParagraph(verbatim: "The God of Abraham, Isaac, Jacob, and Moses is Allah, and the religion they brought was submission to Him. The Muslim invites the Jew to the last prophet of that same line, foretold by Moses, and to the Book that confirms the truth of what came before it.")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Islam honours Moses and the Torah, and asks the Children of Israel to keep the covenant they gave: to believe in the messengers who came after him, whom their own scripture foretold, and to worship the God of Abraham as Abraham did.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Yahood (اليَهُود)**: the Jews. Ibn Kathir (may Allah have mercy on him), in his tafsir of 2:62, relates that the name comes from **haada (هَادَ)**, to return and repent, from the words of Musa’s people, “inna hudna ilayk” (indeed, we have turned back to You); the commentators also mention **Yahoodha (يَهُوذَا)**, Judah, the son of Ya‘qub whose tribe gave its name to the kingdom of Judah and then to the whole people:")
                        ScriptureQuote(quran: "7:156", words: 1...11)

                        ArticleParagraph(articleMarkdown: "**Bani Isra’il (بَنُو إِسرَائِيل)**: the Children of Israel. Isra’il is the prophet Ya‘qub (Jacob), as the Quran shows when it says that Israel forbade a food upon himself before the Torah was revealed (Quran 3:93); Ibn Kathir notes that the name means “servant of Allah.”")
                        ScriptureQuote(quran: "3:93", words: 1...17)

                        ArticleParagraph(articleMarkdown: "His twelve sons became the twelve tribes, the **asbaaT (الأَسبَاط)**:")
                        ScriptureQuote(quran: "7:160", words: 0...4)

                        ArticleParagraph(articleMarkdown: "**Ahl al-Kitaab (أَهلُ الكِتَاب)**: “the People of the Scripture,” the Jews and the Christians, who received a revealed Book before the Quran. Islam gives them a standing distinct from the idolaters: their slaughtered meat and their chaste women are lawful to Muslims (Quran 5:5), they are argued with in the best manner (Quran 29:46), and they are invited to the common word of worshipping Allah alone (Quran 3:64, quoted above).")
                        ScriptureQuote(quran: "29:46", words: 1...8)

                        ArticleParagraph(articleMarkdown: "**Tawrah (التَّورَاة)**: the Hebrew torah, “instruction”: the revelation given to Musa, in which was guidance and light (Quran 5:44, quoted above). Today “Torah” names the first five books of the Bible, the Pentateuch (Genesis, Exodus, Leviticus, Numbers, Deuteronomy). These contain much of what was revealed, but they were not all written by Musa: Deuteronomy 34 records his death and burial, says that no one knows his grave “unto this day,” and speaks of him in the past. This agrees with what the Quran says, that a portion was forgotten and that men wrote with their own hands (Quran 5:13, 2:79, quoted above).")

                        ArticleParagraph(articleMarkdown: "**Talmud (التَّلمُود)**: the “oral law” of the rabbis: the Mishnah, a code compiled around 200 CE, and the Gemara, the commentary on it completed around 500 CE in the Babylonian Talmud. Rabbinic Judaism is built on it as much as on the Torah. For Muslims it is the opinion of scholars, not revelation, and the Quran warns against turning the words of scholars into law beside Allah’s (Quran 9:31, quoted below).")

                        ArticleParagraph(articleMarkdown: "**Zabur (الزَّبُور)**: from **zabara (زَبَرَ)**, to write; the Book given to Dawud (David), corresponding to the Psalms. The Quran mentions it three times (Quran 4:163, 17:55, 21:105). Muslims hold that Dawud was a prophet and a king, not merely a poet:")
                        ScriptureQuote(quran: "4:163", words: 23...25)
                        ScriptureQuote(quran: "17:55", words: 12...14)
                        ScriptureQuote(quran: "21:105")

                        ArticleParagraph(articleMarkdown: "**AHbaar (أَحبَار) and rabbaaniyyoon (رَبَّانِيُّون)**: the scholars of the Jews. AHbaar is the plural of **Habr (حَبر)**, a learned man; rabbaani is from **rabb (رَبّ)**, one who raises people with knowledge, and the title “rabbi” comes from the Hebrew rav, master. The Quran honours those who judged by the Tawrah (Quran 5:44, quoted above) and condemns those who concealed the truth and sold it (Quran 5:63, 2:174).")
                        ScriptureQuote(quran: "5:63")
                        ScriptureQuote(quran: "2:174", words: 0...11)
                        ArticleParagraph(verbatim: "It then says of their followers:")
                        ScriptureQuote(quran: "9:31", words: 0...19)
                        ArticleParagraph(verbatim: "The Salaf explained that taking scholars as lords does not mean bowing to them; it means obeying them when they made lawful what Allah had forbidden and forbade what He had allowed. Hudhayfah and Ibn Abbas (may Allah be pleased with them) said so, as at-Tabari records in his tafsir, and Ibn Taymiyyah explains it at length in Majmoo‘ al-Fataawa. The warning applies to Muslims who do the same with their own scholars.")

                        ArticleParagraph(articleMarkdown: "**Sabbath, as-Sabt (السَّبت)**: Saturday, the day of rest imposed on Bani Isra’il as part of their covenant, on which they were forbidden to work. The Quran recalls the oath they took, the town by the sea whose people fished on the Sabbath and were punished (Quran 7:163, 2:65), and states that the Sabbath was a test for that people, not a law for all:")
                        ScriptureQuote(quran: "4:154", words: 9...18)
                        ScriptureQuote(quran: "16:124")
                        ScriptureQuote(quran: "7:163")
                        ScriptureQuote(quran: "2:65")
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:876", cite: "Sahih al-Bukhari 876", arabic: 41...70, english: 7...92)
                        ArticleParagraph(verbatim: "Islam’s day is Friday, a day of congregational prayer, not of rest.")

                        ArticleParagraph(articleMarkdown: "**The Messiah, al-MaseeH (المَسِيح), Hebrew Mashiah**: “the anointed one,” the king from the line of Dawud whom the Jews awaited. The Quran declares that Isa ibn Maryam was that Messiah, and that the Jews rejected him:")
                        ScriptureQuote(quran: "3:45", words: 9...19)
                        ArticleParagraph(verbatim: "They still await another, and the Prophet (peace be upon him) warned that a false messiah, al-MaseeH ad-Dajjal, will come before the Hour and that many of them will follow him:")
                        ScriptureQuote(hadith: "muslim:2944", cite: "Sahih Muslim 2944", arabic: 31...39, english: 0...13)

                        ArticleParagraph(articleMarkdown: "**Bayt al-Maqdis (بَيتُ المَقدِس) and the Temple of Sulayman**: “the Holy House,” the sanctuary of Jerusalem, which the Quran calls **al-Masjid al-AqSa (المَسجِدُ الأَقصَى)**, the farthest mosque. It was the first qiblah of the Muslims and the destination of the Prophet’s night journey:")
                        ScriptureQuote(quran: "17:1")
                        ArticleParagraph(articleMarkdown: "The Prophet (peace be upon him) said it was the second mosque built on earth, forty years after the Ka‘bah (Sahih al-Bukhari 3366), and one of only three mosques to which a journey may be undertaken (Sahih al-Bukhari 1189). The prophet Sulayman (Solomon) built its temple, with the jinn Allah had subjected to him working for him (Quran 34:12-13), and when he finished he asked Allah for three things, among them that whoever came to it only to pray there would leave as free of sin as on the day his mother bore him (Sunan an-Nasa’i 693; graded Sahih by al-Albani). The Quran records that the Children of Israel were twice punished for corruption by enemies who entered the sanctuary (Quran 17:4-7). Muslims call the city **al-Quds (القُدس)**, the Holy.")
                        ScriptureQuote(hadith: "bukhari:3366", cite: "Sahih al-Bukhari 3366", arabic: 24...55, english: 0...52)
                        ScriptureQuote(hadith: "bukhari:1189", cite: "Sahih al-Bukhari 1189", arabic: 25...41, english: 4...30)
                        ScriptureQuote(quran: "34:12-13")
                        ScriptureQuote(hadith: "nasai:693", cite: "Sunan an-Nasa’i 693; graded Sahih by al-Albani", arabic: 39...100, english: 0...85)
                        ScriptureQuote(quran: "17:4-7")

                        ArticleParagraph(articleMarkdown: "**The Ark, at-Taaboot (التَّابُوت)**: the chest of the covenant of the Bible (Exodus 25), which held relics of the family of Musa and Harun. The Quran mentions its return as the sign of the kingship of Talut (Saul):")
                        ScriptureQuote(quran: "2:248", words: 3...21)

                        ArticleParagraph(articleMarkdown: "**Circumcision (الخِتَان) and kosher (الكَاشِير)**: two laws Jews and Muslims share. Circumcision is the covenant of Ibrahim, and the Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:3356", cite: "Sahih al-Bukhari 3356", arabic: 32...42, english: 4...15)
                        ArticleParagraph(verbatim: "Kosher (Hebrew kasher, “fit”) is the Jewish dietary law: no pork, no blood, animals slaughtered by cutting the throat. The Halaal of Islam is close to it, which is why Allah made the food of the People of the Scripture lawful (Quran 5:5, quoted above). But some Jewish prohibitions were a punishment specific to them, which Jesus was sent to lift in part (Quran 3:50):")
                        ScriptureQuote(quran: "6:146", words: 0...6)
                        ScriptureQuote(quran: "3:50", words: 6...11)

                        ArticleParagraph(articleMarkdown: "**Samaritans (السَّامِرِيُّون)**: a small community, fewer than a thousand people today, that accepts only the Torah (in its own version, the Samaritan Pentateuch), worships on Mount Gerizim rather than in Jerusalem, and has been at odds with the Jews since ancient times (John 4:9). The Quran names **as-Saamiri (السَّامِرِيّ)** as the man who made the calf for Bani Isra’il in the absence of Musa; the exegetes differ on his origin, and some said he was of a tribe of that name:")
                        ScriptureQuote(quran: "20:85")

                        ArticleParagraph(articleMarkdown: "**Orthodox, Conservative, Reform**: the main branches of Judaism today. Orthodox Jews hold the written and oral law binding in full; Reform Judaism, begun in nineteenth-century Germany, treats the law as adaptable to modern life; Conservative Judaism stands between them. A Muslim finds the Orthodox nearest to what the Quran describes of the religion of Musa, and all of them further from it than Islam is.")

                        ArticleParagraph(articleMarkdown: "**Israa’eeliyyaat (الإِسرَائِيلِيَّات)**: reports taken from Jewish sources that found their way into the books of tafsir and history. The Prophet (peace be upon him) permitted narrating them and forbade taking them as truth:")
                        ScriptureQuote(hadith: "bukhari:3461", cite: "Sahih al-Bukhari 3461", arabic: 29...46, english: 4...55)
                        ScriptureQuote(hadith: "bukhari:4485", cite: "Sahih al-Bukhari 4485", arabic: 47...58, english: 30...52)
                        ArticleParagraph(verbatim: "Ibn Kathir set out the rule in the introduction to his tafsir: what the Quran and Sunnah confirm is accepted, what they contradict is rejected, and what they are silent about is neither believed nor denied, and it is not narrated as religion.")
                    }
                }

                ArticleSourcesSection(article: "JudaismAnswerView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Answering Judaism")
        .englishArticle().selectableArticleList(article: "JudaismAnswerView")
    }
}

struct HinduismAnswerView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Hinduism worships many gods through images and teaches rebirth and caste. The Quran answers with the argument of Ibrahim against idols, the oneness of the Creator, the resurrection instead of reincarnation, and the equality of all people before Allah.")
                    #if os(iOS)
                    ArticleFigureCard("oneLife")
                    #endif
                }

                Section(header: ArticleHeader("WHAT HINDUISM TEACHES")) {
                    ArticleParagraph(articleMarkdown: "Hinduism is not one creed but a family of traditions from India. Most Hindus worship many deities (Brahma, Vishnu, Shiva, Krishna, Rama, Ganesha, Durga, and others) through **murtis**, images and statues, in temples and homes; many also speak of one supreme reality, **Brahman**, behind them all, and some hold that the deities are its faces. Central are **karma** and **samsara**, the cycle of rebirth in which the soul returns in a new body according to its deeds, and the ordering of society into hereditary **castes**.")

                    ArticleTreeCard("What Hinduism teaches", note: "Not one creed but a family of traditions from India", branches: [
                        ArticleBranch("Many deities", "Most Hindus worship them through **murtis**: images and statues, in temples and homes."),
                        ArticleBranch("Brahman", "One supreme reality that many also speak of, behind all the deities. Some hold that the deities are its faces."),
                        ArticleBranch("Karma and samsara", "The cycle of rebirth, in which the soul returns in a new body according to its deeds."),
                        ArticleBranch("Castes", "The ordering of society into hereditary castes."),
                    ])

                    ArticleParagraph(articleMarkdown: "Notably, the oldest Hindu scriptures contain statements of one God without image: “One only, without a second” (Chandogya Upanishad 6:2:1), and a verse whose Sanskrit says **na tasya pratima asti**, “there is no pratima of Him” (Shvetashvatara Upanishad 4:19; Yajurveda 32:3), which Muslims read as “no image” and many Hindu commentators read as “no likeness” or “no equal.” Either reading says the same thing about worship: what has no likeness cannot be represented by a carved one. Islam calls Hindus back to that.")

                    ArticleTableCard("What the oldest Hindu scriptures say", columns: ["Scripture", "Its words"], rows: [
                        ["Chandogya Upanishad 6:2:1", "“One only, without a second”"],
                        ["Shvetashvatara Upanishad 4:19; Yajurveda 32:3", "“There is no pratima of Him”"],
                    ], note: "Muslims read “no pratima” as “no image,” and many Hindu commentators as “no likeness” or “no equal.” Either reading says the same thing about worship: what has no likeness cannot be represented by a carved one.")
                }

                Section(header: ArticleHeader("1. THE ARGUMENT OF IBRAHIM")) {
                    ArticleParagraph(verbatim: "Ibrahim (peace be upon him) grew up among a people who carved and worshipped images, and the Quran records his challenge:")
                    ScriptureQuote(quran: "21:52-54")

                    ArticleParagraph(verbatim: "He broke the idols and left the largest, and when they asked who had done it, he told them to ask the big one, if it could speak. They knew it could not, and he said:")
                    ScriptureQuote(quran: "21:66-67")

                    ScriptureQuote(quran: "2:170")

                    ArticleChainDiagram([
                        ArticleChainLink("A people who carved and worshipped images", "Ibrahim grew up among them and challenged them"),
                        ArticleChainLink("He broke the idols and left the largest"),
                        ArticleChainLink("They asked who had done it", "He told them to ask the big one, if it could speak"),
                        ArticleChainLink("They knew it could not speak"),
                    ], caption: "The argument of Ibrahim against the idols (Quran 21:52-54; 21:66-67)")
                    #if os(iOS)
                    ArticleFigureCard("worthyAsk")
                    #endif
                }

                Section(header: ArticleHeader("2. THE CREATOR IS ONE, AND HAS NO IMAGE")) {
                    ScriptureQuote(quran: "21:22")

                    ScriptureQuote(quran: "22:73")

                    ScriptureQuote(quran: "16:20-21")

                    ArticleParagraph(verbatim: "A statue is made by a man from stone; the one who made it is greater than it. And Allah has no form to be carved:")
                    ScriptureQuote(quran: "42:11", words: 13...18)

                    ArticleParagraph(verbatim: "If the images are meant only as “aids” to reach the one Brahman behind them, that is the very excuse of the pagans of Makkah, and the Quran rejected it (Quran 39:3). Allah is reached directly, without images or intermediaries (Quran 2:186).")
                    ScriptureQuote(quran: "39:3", words: 4...15)

                    ScriptureQuote(quran: "2:186", words: 0...10)

                    ArticleVersus(ArticleVersus.Side("The excuse", caption: "The images are only “aids” to reach the one Brahman behind them."),
                                  ArticleVersus.Side("The Quran’s answer", caption: "The very excuse of the pagans of Makkah, which the Quran rejected (Quran 39:3). Allah is reached directly, without images or intermediaries."), quranic: false, correct: .right)
                }

                Section(header: ArticleHeader("3. RESURRECTION, NOT REBIRTH")) {
                    ArticleParagraph(verbatim: "There is no cycle of rebirth. Each soul lives once, dies once, and is raised once to be judged, with full justice and no forgetting:")
                    ScriptureQuote(quran: "23:99-100")

                    ScriptureQuote(quran: "75:3-4")

                    ScriptureQuote(quran: "99:7-8")

                    ArticleParagraph(verbatim: "The idea of karma reaches for justice, and Islam gives it in full: every deed is recorded and repaid, but by a Judge who knows, not by a blind law, and with a mercy that forgives the one who repents. Nobody is punished for a life he cannot remember.")

                    ArticleTimelineCard([
                        ArticleMoment("Life", "Each soul lives once"),
                        ArticleMoment("Death", "It dies once"),
                        ArticleMoment("Resurrection", "It is raised once to be judged", "With full justice and no forgetting, by a Judge who knows, and with a mercy that forgives the one who repents."),
                    ], title: "No cycle of rebirth")
                }

                Section(header: ArticleHeader("4. NO CASTE BEFORE ALLAH")) {
                    ScriptureQuote(quran: "49:13")

                    ScriptureQuote(quran: "17:70")

                    ArticleParagraph(verbatim: "In the Farewell Sermon the Prophet (peace be upon him) declared that no Arab has superiority over a non-Arab, nor a white man over a black man, nor a black man over a white man, except by piety (Musnad Ahmad 23489; graded Sahih by al-Albani). Bilal, an Abyssinian former slave, gave the call to prayer from the roof of the Ka‘bah. There is no priestly caste in Islam and no untouchable; all stand shoulder to shoulder in one row.")

                    ArticleChecklist([
                        "**The Farewell Sermon:** no Arab has superiority over a non-Arab",
                        "Nor a white man over a black man, nor a black man over a white man, except by piety",
                        "**Bilal**, an Abyssinian former slave, gave the call to prayer from the roof of the Ka‘bah",
                        "No priestly caste in Islam, and no untouchable",
                        "All stand shoulder to shoulder in one row",
                    ], title: "Equality before Allah")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Do Hindus and Muslims worship the same God?**")
                        ArticleParagraph(verbatim: "There is only one Creator, and whoever turns to the Maker of the heavens and the earth is turning to Him; the Quran told the Muslims to say to the People of the Scripture:")
                        ScriptureQuote(quran: "29:46", words: 20...25)
                        ArticleParagraph(verbatim: "But worship offered to murtis, to avatars, or to a pantheon of devas is not worship of that One; it is what Ibrahim (peace be upon him) rebuked in his father and his people (Quran 21:52-54). Allah accepts worship only when it is His alone:")
                        ScriptureQuote(quran: "4:48")

                        ArticleParagraph(articleMarkdown: "**Did Hindu scriptures mention Muhammad (peace be upon him)?**")
                        ArticleParagraph(verbatim: "Some Muslims point to passages in the Vedas and Puranas that they read as prophecies of a final messenger. These readings are disputed, and Islam does not rest on them; the Prophet’s truth is proved by the Quran itself. What is certain is that no people was left without a warner, so India too was reached by Allah’s message in its time, whether or not any record of it survives:")
                        ScriptureQuote(quran: "35:24", words: 5...11)
                        ScriptureQuote(quran: "16:36", words: 0...10)
                        ArticleParagraph(verbatim: "Every messenger spoke the language of his people (Quran 14:4), and Allah has told us the stories of some messengers and not of others (Quran 40:78). We do not put names to the ones He did not name.")
                        ScriptureQuote(quran: "14:4", words: 0...8)

                        ArticleParagraph(articleMarkdown: "**Were Rama or Krishna prophets?**")
                        ArticleParagraph(verbatim: "We do not know, and we neither affirm nor deny it, for Allah has told us of some messengers and not of others (Quran 4:164):")
                        ScriptureQuote(quran: "4:164", words: 0...9)
                        ScriptureQuote(quran: "40:78", words: 0...13)
                        ArticleParagraph(verbatim: "What we do know is what every true messenger taught, so if a prophet was sent to India, this was his message:")
                        ScriptureQuote(quran: "21:25")
                        ArticleParagraph(verbatim: "The stories that make Rama or Krishna an incarnation of God, and the worship offered to their images, cannot come from a prophet, because no prophet may be worshipped and no prophet ever asked to be:")
                        ScriptureQuote(quran: "3:79-80")
                        ArticleParagraph(verbatim: "This is the same answer Islam gives about Isa (peace be upon him): a true messenger, later raised by his followers to a rank he never claimed.")

                        ArticleParagraph(articleMarkdown: "**Is yoga allowed?**")
                        ArticleParagraph(verbatim: "Stretching, breathing exercises, and postures done purely for the health of the body are permitted, like any exercise, so long as nothing of Hindu belief or ritual is attached to them. What is not permitted is the religious core of yoga: the Sun Salutation (surya namaskar), which is by name and by form a sequence of bowing to the sun; chanting OM or mantras to deities; and the aim of “union” with Brahman or of awakening a divine energy within. Allah says:")
                        ScriptureQuote(quran: "41:37", words: 6...14)
                        ScriptureQuote(quran: "2:165", words: 0...15)
                        ArticleParagraph(verbatim: "The Muslim who wants stillness and discipline has the prayer, the night prayer, dhikr, and reflection on creation, none of which borrow the rites of another religion. The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "abudawud:4031", cite: "Sunan Abi Dawud 4031; graded hasan Sahih by al-Albani", arabic: 34...38, english: 4...12)
                        ArticleParagraph(verbatim: "The pagans of Makkah were told: “For you is your religion, and for me is my religion” (Quran 109:6). A Muslim keeps his worship unmixed.")
                        ScriptureQuote(quran: "109:6")

                        ArticleParagraph(articleMarkdown: "**Why do Muslims eat beef while Hindus revere the cow?**")
                        ArticleParagraph(verbatim: "Because Allah, who created the cattle, made them lawful and named them among His gifts:")
                        ScriptureQuote(quran: "5:1", words: 5...12)
                        ScriptureQuote(quran: "16:5")
                        ArticleParagraph(verbatim: "The pagan Arabs also set animals apart for their idols: beasts no one might eat but whom they chose, and camels whose backs they forbade, and the Quran rebuked them for it (Quran 6:138-139):")
                        ScriptureQuote(quran: "6:138-139", words: 0...25)
                        ScriptureQuote(quran: "5:103", words: 0...17)
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) himself sacrificed cows. A’ishah (may Allah be pleased with her) said of the Farewell Hajj:")
                        ScriptureQuote(hadith: "bukhari:1709", cite: "Sahih al-Bukhari 1709", arabic: 67...85, english: 64...95)
                        ArticleParagraph(verbatim: "The Quran also records two warnings about sanctifying an animal: the calf that Bani Isra’il worshipped in Musa’s absence, of which Allah said:")
                        ScriptureQuote(quran: "20:88-89")
                        ArticleParagraph(verbatim: "And the cow that Bani Isra’il were commanded to slaughter (Quran 2:67-71), from which the longest surah of the Quran takes its name, al-Baqarah. At the same time Islam commands kindness to every animal; the Prophet (peace be upon him) said that Allah has prescribed iHsaan in everything, even in slaughter (Sahih Muslim 1955). A Muslim eats beef with gratitude and never with mockery of his Hindu neighbour.")
                        ScriptureQuote(quran: "2:67", words: 4...9)
                        ScriptureQuote(hadith: "muslim:1955a", cite: "Sahih Muslim 1955", arabic: 36...50, english: 12...36)

                        ArticleParagraph(articleMarkdown: "**Reincarnation or resurrection?**")
                        ArticleParagraph(verbatim: "Resurrection. The soul does not pass from body to body; it is taken at death, held in the barzakh, and returned to its own body on the Day of Judgement (Quran 23:99-100; 39:42).")
                        ScriptureQuote(quran: "39:42", words: 0...4)
                        ArticleParagraph(verbatim: "The One who made the body the first time will remake it:")
                        ScriptureQuote(quran: "36:78-79")
                        ArticleParagraph(verbatim: "The same person who acted is the one who answers, and he remembers. Even the punishment of the Fire is described as happening to one continuing body:")
                        ScriptureQuote(quran: "4:56")
                        ArticleParagraph(verbatim: "And the people of Paradise die only once:")
                        ScriptureQuote(quran: "44:56")
                        ArticleParagraph(verbatim: "Reincarnation punishes a person for a life he cannot remember and rewards him for one he cannot recall; the resurrection judges a man for what he knows he did, with his own limbs as witnesses (Quran 36:65).")
                        ScriptureQuote(quran: "36:65")

                        ArticleParagraph(articleMarkdown: "**Caste or equality?**")
                        ArticleParagraph(verbatim: "Equality of origin and of worth, with rank only by piety (Quran 49:13). The Farewell Sermon abolished the superiority of Arab over non-Arab and of one colour over another (mentioned above). The Prophet (peace be upon him) also said:")
                        ScriptureQuote(hadith: "tirmidhi:3955", cite: "Jami‘ at-Tirmidhi 3955; graded hasan by al-Albani", arabic: 53...73, english: 40...80)
                        ArticleParagraph(verbatim: "When Abu Dharr (may Allah be pleased with him) insulted a man by his mother, the Prophet (peace be upon him) told him:")
                        ScriptureQuote(hadith: "bukhari:30", cite: "Sahih al-Bukhari 30", arabic: 40...54, english: 45...78)
                        ArticleParagraph(verbatim: "Bilal the Abyssinian, Salman the Persian, and Suhayb the Roman (may Allah be pleased with them) sat with the nobles of Quraysh as equals. Zayd ibn Haarithah, a freed slave, commanded the army at Mu’tah (Sahih al-Bukhari 4261), and when some criticised the command of his son Usaamah, the Prophet (peace be upon him) said that Zayd had deserved the leadership and was among the most beloved of people to him, and that Usaamah was so after him (Sahih al-Bukhari 4469). In every mosque the rich man and the poor man stand in one row and prostrate on one floor. No one is born a priest, and no one is born untouchable.")
                        ScriptureQuote(hadith: "bukhari:4261", cite: "Sahih al-Bukhari 4261", arabic: 28...60, english: 0...42)
                        ScriptureQuote(hadith: "bukhari:4469", cite: "Sahih al-Bukhari 4469", arabic: 46...76, english: 24...82)

                        ArticleParagraph(articleMarkdown: "**Is Islam a foreign Arab religion for India?**")
                        ArticleParagraph(verbatim: "Islam came to the Arabs first but was never for them alone:")
                        ScriptureQuote(quran: "34:28", words: 0...6)
                        ScriptureQuote(quran: "21:107")
                        ArticleParagraph(verbatim: "Among the Companions were an Abyssinian, a Persian, and a Roman. When Surat al-Jumu‘ah was revealed and Abu Hurayrah asked who the “others” not yet joined to the Arabs were, the Prophet (peace be upon him) put his hand on Salman al-Faarisi and said:")
                        ScriptureQuote(hadith: "bukhari:4897", cite: "Sahih al-Bukhari 4897", arabic: 68...80, english: 74...100)
                        ArticleParagraph(verbatim: "Muhammad ibn al-Qaasim entered Sindh in 92-93 AH (711-712 CE), within a century of the Hijrah (al-Balaadhuri, FutooH al-Buldaan), and today more Muslims live in South Asia than in all the Arab lands together. A religion is not judged by the land it started in but by whether it is true; Ibrahim, Musa, and Isa (peace be upon them) were none of them Indian, and the truth they brought was for every land.")

                        ArticleParagraph(articleMarkdown: "**What about karma and justice?**")
                        ArticleParagraph(verbatim: "Islam gives everything karma reaches for and more. Every deed is weighed (Quran 99:7-8), no one is wronged, and good is multiplied (Quran 4:40). No soul carries another’s burden:")
                        ScriptureQuote(quran: "6:164", words: 9...19)
                        ScriptureQuote(quran: "53:38-41")
                        ArticleParagraph(verbatim: "But the Judge is a Person who sees, not a mechanism that grinds. He can be asked, and He forgives:")
                        ScriptureQuote(quran: "39:53")
                        ArticleParagraph(verbatim: "Karma has no one to repent to, no one to pray to, and no mercy; it explains the suffering of a child by a crime the child cannot remember. Islam says the child is innocent, the trial has a purpose, and the account is settled once, in full, before a Lord who is both Just and Merciful.")

                        ArticleParagraph(articleMarkdown: "**Do Muslims believe in an impersonal absolute like Brahman?**")
                        ArticleParagraph(verbatim: "No. Allah is not a force, a principle, or a ground of being; He is a living Lord who describes Himself by name:")
                        ScriptureQuote(quran: "59:22-24")
                        ArticleParagraph(verbatim: "He is One, with no partner and no equal (Quran 112), nothing is like Him (Quran 42:11), and He is near to whoever calls Him (Quran 2:186). In a hadith qudsi He says:")
                        ScriptureQuote(hadith: "bukhari:7405", cite: "Sahih al-Bukhari 7405", arabic: 31...74, english: 6...120)
                        ArticleParagraph(verbatim: "An impersonal absolute cannot love you, hear you, or forgive you. Allah does all three.")

                        ArticleParagraph(articleMarkdown: "**Does Islam accept the Vedas or the Gita as revelation?**")
                        ArticleParagraph(verbatim: "We do not know their origin, and we neither declare them revealed nor declare that no revelation ever reached India (Quran 40:78). The rule the Prophet (peace be upon him) gave for the books of others is this:")
                        ScriptureQuote(hadith: "bukhari:4485", cite: "Sahih al-Bukhari 4485", arabic: 47...57, english: 30...52)
                        ArticleParagraph(verbatim: "The Quran is the guardian and judge over whatever came before:")
                        ScriptureQuote(quran: "5:48", words: 0...11)
                        ArticleParagraph(verbatim: "So the sentences in the Upanishads that say the One has no image and no second are true, and we say so gladly; the hymns to many gods, the caste of the Purusha Sukta, and the avatars are not from Allah, and we say that too.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Do Hindus and Muslims worship the same God?**")
                        ArticleParagraph(verbatim: "There is only one Creator, and whoever turns to the Maker of the heavens and the earth is turning to Him; the Quran told the Muslims to say to the People of the Scripture:")
                        ScriptureQuote(quran: "29:46", words: 20...25)
                        ArticleParagraph(verbatim: "But worship offered to murtis, to avatars, or to a pantheon of devas is not worship of that One; it is what Ibrahim (peace be upon him) rebuked in his father and his people (Quran 21:52-54). Allah accepts worship only when it is His alone:")
                        ScriptureQuote(quran: "4:48")

                        ArticleParagraph(articleMarkdown: "**Were Rama or Krishna prophets?**")
                        ArticleParagraph(verbatim: "We do not know, and we neither affirm nor deny it, for Allah has told us of some messengers and not of others (Quran 4:164):")
                        ScriptureQuote(quran: "4:164", words: 0...9)
                        ScriptureQuote(quran: "40:78", words: 0...13)
                        ArticleParagraph(verbatim: "What we do know is what every true messenger taught, so if a prophet was sent to India, this was his message:")
                        ScriptureQuote(quran: "21:25")
                        ArticleParagraph(verbatim: "The stories that make Rama or Krishna an incarnation of God, and the worship offered to their images, cannot come from a prophet, because no prophet may be worshipped and no prophet ever asked to be:")
                        ScriptureQuote(quran: "3:79-80")
                        ArticleParagraph(verbatim: "This is the same answer Islam gives about Isa (peace be upon him): a true messenger, later raised by his followers to a rank he never claimed.")
                    }
                }

                Section(header: ArticleHeader("THE INVITATION")) {
                    ArticleParagraph(verbatim: "Islam asks the Hindu to keep what the oldest of his scriptures said, that the One has no image and no second, and to leave the many gods for the One who made them all:")
                    ScriptureQuote(quran: "13:16", words: 0...27)

                    ScriptureQuote(quran: "16:125", words: 0...10)
                    #if os(iOS)
                    ArticleFigureCard("hinduShared")
                    #endif
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("One Creator without image, one life followed by judgement, and one humanity ranked only by piety: this is what Ibrahim taught in a land of idols, and what Islam offers in its place.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Hindu (هِندُوسِيّ)**: not a name from any scripture. It comes from Sindhu, the Sanskrit name of the Indus river; the Persians pronounced it “Hindu” and used it for the land and the peoples beyond that river, and the Arabs took it from them as al-Hind (الهِند). “Hinduism” as the name of one religion is a modern usage, gathering under one word many traditions and philosophies that never called themselves by it.")

                        ArticleParagraph(articleMarkdown: "**Sanatana Dharma**: “the eternal order” or “eternal law,” the name many Hindus prefer for their tradition. Islam agrees that the true religion is eternal and one, but says it is the religion Allah gave to every prophet, not a set of rites tied to one land:")
                        ScriptureQuote(quran: "42:13", words: 1...23)
                        ScriptureQuote(quran: "3:19", words: 0...4)

                        ArticleParagraph(articleMarkdown: "**Brahman** and **Ishvara**: Brahman is the impersonal absolute of the Upanishads, the one reality behind all things, of which the school of Advaita (“non-duality,” taught by Shankara around the eighth century CE) says that the soul and the world are ultimately not different from it. Ishvara is a personal Lord, worshipped under names such as Vishnu or Shiva. Islam rejects both the impersonal absolute and the many lords: Allah is one personal Lord who knows, hears, sees, speaks, loves, and is pleased and angered, and He is utterly distinct from His creation:")
                        ScriptureQuote(quran: "2:255", words: 0...11)
                        ScriptureQuote(quran: "19:93")

                        ArticleParagraph(articleMarkdown: "**Atman**: the self or soul, which Advaita holds to be identical with Brahman (“that thou art,” Chandogya Upanishad 6:8:7). Islam affirms that the soul (**rooH, الرُّوح**) is real, but it is a created thing whose nature Allah has kept mostly hidden (Quran 17:85). Allah breathed into Adam “of My [created] soul” (Quran 15:29); the soul is His creation and His servant, never a part of Him. Ibn Taymiyyah (may Allah have mercy on him) wrote at length against the Sufi doctrine of the “unity of existence” (waHdat al-wujood) precisely because it makes the creature one with the Creator, the same error in a Muslim dress (Majmoo‘ al-Fataawa, volume 2).")
                        ScriptureQuote(quran: "17:85")
                        ScriptureQuote(quran: "15:29")

                        ArticleParagraph(articleMarkdown: "**Samsara**: the cycle of birth, death, and rebirth in which the soul returns in new bodies. Islam knows one birth, one death, and one resurrection (Quran 23:99-100). The people of Paradise will say to one another:")
                        ScriptureQuote(quran: "37:58-59")

                        ArticleParagraph(articleMarkdown: "**Karma**: literally “action”; the law by which deeds bear fruit in this life or the next. Islam affirms that every deed is recorded and repaid in full (Quran 99:7-8), but by a Judge who knows and forgives, not by a blind mechanism:")
                        ScriptureQuote(quran: "4:40")

                        ArticleParagraph(articleMarkdown: "**Moksha**: “liberation” from samsara, understood as merging into Brahman or eternal union with the deity. Islam’s salvation is not dissolution but entry into Paradise as a living, conscious person:")
                        ScriptureQuote(quran: "3:185", words: 9...22)

                        ArticleParagraph(articleMarkdown: "**Dharma**: duty, right order, religion; each caste and stage of life has its own dharma. Islam’s **deen (الدِّين)** is one for all, revealed and complete:")
                        ScriptureQuote(quran: "5:3", words: 39...49)

                        ArticleParagraph(articleMarkdown: "**Avatar**: “descent,” a deity taking a body on earth. Vishnu is said to have ten avatars, among them Rama, the hero of the Ramayana, and Krishna, the speaker of the Bhagavad Gita. Islam denies that the Creator ever enters His creation or takes a body:")
                        ScriptureQuote(quran: "6:101")

                        ArticleParagraph(articleMarkdown: "**Murti** and **puja**: the murti is the image or statue in which the deity is held to be present; puja is the worship offered to it, with flowers, food, lamps, and prostration. This is exactly what Ibrahim (peace be upon him) confronted in his own people (Quran 21:52-54), and what the Quran describes as worshipping what cannot create a fly (Quran 22:73).")

                        ArticleParagraph(articleMarkdown: "**The Vedas, Upanishads, and Gita**: the four Vedas (Rig, Sama, Yajur, Atharva) are the oldest Hindu texts, the Rig Veda dating to roughly 1500-1200 BCE. The Upanishads are the later philosophical texts, and the Bhagavad Gita is Krishna’s discourse to the warrior Arjuna, a part of the epic Mahabharata. The Quran does not name them; the scriptures it names are the Tawrah, the Zabur, the Injil, the scrolls of Ibrahim and Musa (Quran 87:18-19), and itself, while it affirms that Allah sent messengers whose stories He did not relate (Quran 40:78). The Quran is the criterion over every earlier book (Quran 5:48): whatever agrees with it about the One God is truth, and whatever contradicts it is not from Allah.")
                        ScriptureQuote(quran: "87:18-19")

                        ArticleParagraph(articleMarkdown: "**Trimurti**: the “three forms,” Brahma the creator, Vishnu the preserver, and Shiva the destroyer. The Quran answers every division of the divine work, and names Allah alone as the Creator, the Inventor, and the Fashioner (Quran 59:24, quoted in the questions above):")
                        ScriptureQuote(quran: "23:91")

                        ArticleParagraph(articleMarkdown: "**Varna** and caste: the four hereditary classes, Brahmin (priests), Kshatriya (rulers and warriors), Vaishya (merchants and farmers), and Shudra (labourers), described in the Rig Veda (10:90) as born from the different limbs of the primal man, and codified in the Laws of Manu; and below them the Dalits, once called untouchables, outside the system altogether. Islam has no priestly class and no hereditary rank; nobility is by piety alone (Quran 49:13), and the Prophet (peace be upon him) said that people are all the children of Adam, and Adam was created from dust (Jami‘ at-Tirmidhi 3955; graded hasan by al-Albani).")

                        ArticleParagraph(articleMarkdown: "**Yoga**: “yoking” or “union”; in Hindu teaching a discipline of body, breath, and mind whose goal is union with Brahman or the deity. Its physical postures are one thing; its spiritual aim is another (see the questions above).")

                        ArticleParagraph(articleMarkdown: "**Guru**: the teacher, in many traditions treated as a channel of the divine and honoured with rites of devotion. Islam honours scholars but forbids making any human a lord:")
                        ScriptureQuote(quran: "9:31")

                        ArticleParagraph(articleMarkdown: "**OM** and **mantra**: OM is the sacred syllable held to be the sound of Brahman itself, chanted at the start of prayers and meditation; a mantra is a formula repeated for spiritual power. The Muslim’s remembrance is of Allah by His revealed names, in words He taught:")
                        ScriptureQuote(quran: "7:180", words: 0...4)

                        ArticleParagraph(articleMarkdown: "**Shirk (شِرك)**: from sharika, to share; giving any part of what belongs to Allah alone, whether worship, prayer, sacrifice, or lordship, to another. It is the one sin Allah has said He does not forgive for the one who dies upon it (Quran 4:48). Luqman told his son:")
                        ScriptureQuote(quran: "31:13", words: 6...13)

                        ArticleParagraph(articleMarkdown: "**TawHeed (تَوحِيد)**: from waHHada, to make one; affirming that Allah alone is the Lord, alone deserves worship, and is alone in His names and attributes. Its clearest statement is Surat al-Ikhlas:")
                        ScriptureQuote(quran: "112:1-4")

                        ArticleParagraph(articleMarkdown: "**FiTrah (فِطرَة)**: from faTara, to originate; the natural disposition on which Allah creates every human being, which knows its Maker and inclines to worship Him alone. The Hindu who looks past the images to a single supreme reality is feeling the pull of that fiTrah:")
                        ScriptureQuote(quran: "30:30")
                        ScriptureQuote(hadith: "bukhari:1385", cite: "Sahih al-Bukhari 1385", arabic: 31...41, english: 4...31)

                        ArticleParagraph(articleMarkdown: "**Ba‘th (بَعث)**: “raising”; the resurrection of the body from the grave for judgement, the Islamic answer to rebirth:")
                        ScriptureQuote(quran: "22:7")
                    }
                }

                ArticleSourcesSection(article: "HinduismAnswerView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Answering Hinduism")
        .englishArticle().selectableArticleList(article: "HinduismAnswerView")
    }
}

struct PaganismAnswerView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: paganism, old and new, worships created things: idols, spirits, ancestors, nature, and stars. The Quran shows where idol worship came from, why the pagans' own admission that Allah is the Creator refutes them, and why nothing created deserves worship.")
                    ArticleRootCard("shirk")
                    #if os(iOS)
                    ArticleFigureCard("idolSteps")
                    #endif
                }

                Section(header: ArticleHeader("WHAT IS PAGANISM?")) {
                    ArticleParagraph(articleMarkdown: "**Shirk (شِرك)** in its oldest form: the worship of many gods, idols carved from stone and wood, spirits of the dead, sacred trees and stones, the sun, moon, and stars, and the spirits of places. The Arabs of Makkah were pagans of this kind, with 360 idols around the Ka‘bah, and the Quran addressed them first. Modern paganism, whether tribal, “new age,” or a revival of old European and Near Eastern cults, is the same thing with new names.")

                    ArticleTreeCard("What paganism worships", note: "Shirk in its oldest form. Modern paganism is the same thing with new names.", branches: [
                        ArticleBranch("Many gods"),
                        ArticleBranch("Idols", "Carved from stone and wood."),
                        ArticleBranch("Spirits of the dead"),
                        ArticleBranch("Sacred trees and stones"),
                        ArticleBranch("The sun, moon, and stars", "Whatever sets and vanishes cannot be a lord, as Ibrahim saw."),
                        ArticleBranch("The spirits of places"),
                    ])

                    ArticleParagraph(verbatim: "Ibn Abbas (may Allah be pleased with him) explained how it began. The idols of the people of Nuh, Wadd, Suwaa‘, Yaghooth, Ya‘ooq, and NaSr, were the names of righteous men:")
                    ScriptureQuote(hadith: "bukhari:4920", cite: "Sahih al-Bukhari 4920", arabic: 66...91, english: 93...152)

                    ArticleParagraph(verbatim: "Every idol began as excess in honouring someone or something Allah created. That is why Islam guards so carefully against the veneration of graves and saints: it is the road paganism took.")

                    ArticleChainDiagram([
                        ArticleChainLink("Righteous men", "Wadd, Suwaa‘, Yaghooth, Ya‘ooq, and NaSr were their names"),
                        ArticleChainLink("Excess in honouring them", "Every idol began this way"),
                        ArticleChainLink("The idols of the people of Nuh", "Bearing the names of those men"),
                    ], caption: "How idol worship began, as Ibn Abbas explained (Sahih al-Bukhari 4920)")
                }

                Section(header: ArticleHeader("1. THE PAGANS ADMIT THE CREATOR")) {
                    ArticleParagraph(verbatim: "The pagans of Makkah did not deny Allah. They believed He created the heavens and the earth, and they turned to Him alone in the storm. Their shirk was to worship others alongside Him:")
                    ScriptureQuote(quran: "43:87")

                    ScriptureQuote(quran: "29:65")

                    ScriptureQuote(quran: "23:84-87")

                    ArticleParagraph(verbatim: "So the argument of the Quran is: the One you admit created you, provides for you, and saves you at sea is the only One who deserves your worship. Anything else is created like you.")

                    ArticleChainDiagram([
                        ArticleChainLink("You admit He created you", "The pagans of Makkah did not deny Allah"),
                        ArticleChainLink("You admit He provides for you"),
                        ArticleChainLink("You admit He saves you at sea", "They turned to Him alone in the storm"),
                        ArticleChainLink("He is the only One who deserves your worship", "Anything else is created like you"),
                    ], caption: "The argument of the Quran to the pagans")
                    #if os(iOS)
                    ArticleFigureCard("shipCycle")
                    #endif
                }

                Section(header: ArticleHeader("2. NOTHING CREATED DESERVES WORSHIP")) {
                    ScriptureQuote(quran: "7:191-192")

                    ScriptureQuote(quran: "7:194")

                    ScriptureQuote(quran: "25:3")

                    ScriptureQuote(quran: "34:22")

                    ArticleParagraph(verbatim: "Ibrahim (peace be upon him) reasoned through the star, the moon, and the sun, and saw that whatever sets and vanishes cannot be a lord:")
                    ScriptureQuote(quran: "6:79")
                    #if os(iOS)
                    ArticleFigureCard("worthyAsk")
                    #endif
                }

                Section(header: ArticleHeader("3. THE INTERCESSION EXCUSE")) {
                    ArticleParagraph(verbatim: "Pagans in every age say the idols are only a way to reach the High God, or that the spirits carry prayers to Him. The Quran quotes the excuse and rejects it:")
                    ScriptureQuote(quran: "10:18")

                    ScriptureQuote(quran: "12:40", words: 15...31)

                    ArticleVersus(ArticleVersus.Side("The excuse", caption: "The idols are only a way to reach the High God, or the spirits carry prayers to Him."),
                                  ArticleVersus.Side("The Quran", caption: "It quotes the excuse and rejects it (Quran 10:18). Allah hears without any intermediary."), quranic: false, correct: .right)
                }

                Section(header: ArticleHeader("4. THE END OF THE IDOLS")) {
                    ArticleParagraph(verbatim: "When the Prophet (peace be upon him) entered Makkah in 8 AH, he struck the 360 idols around the Ka‘bah with his stick, reciting:")
                    ScriptureQuote(quran: "17:81")

                    ArticleStatGrid([
                        ArticleStat("8 AH", "the Prophet ﷺ entered Makkah"),
                        ArticleStat("360", "idols struck around the Ka‘bah"),
                    ])

                    ArticleParagraph(verbatim: "The House built by Ibrahim for the worship of Allah alone was cleansed and has remained so (Sahih al-Bukhari 4287). And the Prophet (peace be upon him) sent Ali to leave no image without effacing it and no raised grave without levelling it (Sahih Muslim 969), closing the road by which idols return.")
                    ScriptureQuote(hadith: "bukhari:4287", cite: "Sahih al-Bukhari 4287", arabic: 25...57, english: 0...47)
                    ScriptureQuote(hadith: "muslim:969a", cite: "Sahih Muslim 969", arabic: 40...62, english: 0...29)
                    #if os(iOS)
                    ArticleFigureCard("idolsMap")
                    #endif
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Were the Arabs always idolaters?**")
                        ArticleParagraph(verbatim: "No. Makkah was founded on tawHeed. Ibrahim and Isma‘il (peace be upon them) raised the House for the worship of Allah alone and prayed that their descendants would be Muslims and would be sent a messenger from among themselves (Quran 2:127-129):")
                        ScriptureQuote(quran: "2:127")
                        ScriptureQuote(quran: "3:96")
                        ScriptureQuote(quran: "3:97", words: 9...17)
                        ScriptureQuote(quran: "14:35")
                        ArticleParagraph(verbatim: "The Arabs kept much of that religion for centuries: the Hajj, the Tawaaf (طَوَاف, from ط-و-ف, to go round: the circling of the Ka‘bah), the sanctity of the House and the sacred months. Idolatry came in later through Amr ibn LuHayy of Khuzaa‘ah, whom the Prophet (peace be upon him) saw dragging his intestines in the Fire (Sahih al-Bukhari 3521, quoted below), and who, as Ibn Ishaq relates, brought Hubal from Syria and set it up at the Ka‘bah. Some hanifs, seekers of the religion of Ibrahim, still refused the idols in the Prophet’s own generation. Zayd ibn Amr ibn Nufayl would not eat what was slaughtered for the idols (Sahih al-Bukhari 3826), and Asmaa’ bint Abi Bakr (may Allah be pleased with her) saw him standing with his back against the Ka‘bah, saying:")
                        ScriptureQuote(hadith: "bukhari:3828", cite: "Sahih al-Bukhari 3828", arabic: 30...39, english: 16...32)
                        ScriptureQuote(hadith: "bukhari:3826", cite: "Sahih al-Bukhari 3826", arabic: 60...77, english: 40...80)
                        ArticleParagraph(verbatim: "Islam did not bring a new god to the Arabs; it removed the intruders.")

                        ArticleParagraph(articleMarkdown: "**Is the Ka‘bah or the Black Stone idolatry?**")
                        ArticleParagraph(verbatim: "No. Muslims pray toward the Ka‘bah, not to it; it is a direction commanded by Allah, so that the whole Ummah faces one point:")
                        ScriptureQuote(quran: "2:144", words: 9...19)
                        ArticleParagraph(verbatim: "The House was built by Ibrahim on the condition “do not associate anything with Me” (Quran 22:26). As for the Black Stone, the Muslims kiss it only because the Prophet (peace be upon him) did, and the Companions said so plainly. Umar (may Allah be pleased with him) came to it, kissed it, and said:")
                        ScriptureQuote(hadith: "bukhari:1597", cite: "Sahih al-Bukhari 1597, Sahih Muslim 1270", arabic: 28...46, english: 11...42)
                        ArticleParagraph(verbatim: "No Muslim prays to the stone, asks it for anything, or believes it hears. Idolatry is directing worship to a created thing; following a command about where to face is obedience to the Creator.")

                        ArticleParagraph(articleMarkdown: "**Are shrines, relics, and saints’ tombs paganism?**")
                        ArticleParagraph(verbatim: "Praying to the dead, asking them for children or cures, vowing and sacrificing at their graves, and circling their shrines is the same shirk as the idols of Nuh’s people, which began as the honouring of righteous men (Quran 71:23).")
                        ScriptureQuote(quran: "71:23")
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) warned against the first step on that road even on his deathbed:")
                        ScriptureQuote(hadith: "bukhari:435", cite: "Sahih al-Bukhari 435, Sahih Muslim 531", arabic: 48...56, english: 37...56)
                        ScriptureQuote(hadith: "muslim:532", cite: "Sahih Muslim 532", arabic: 91...110, english: 65...100)
                        ArticleParagraph(verbatim: "He sent Ali to level every raised grave (Sahih Muslim 969), and he forbade plastering graves, sitting on them, and building over them (Sahih Muslim 970). Visiting graves to remember death and to pray for the dead is Sunnah; building shrines over them and praying to their occupants is the very thing the Prophet (peace be upon him) cursed. Ibn al-Qayyim (may Allah have mercy on him) devoted a long section of Ighaathat al-Lahfaan to showing how the veneration of graves turns into the worship of their occupants.")
                        ScriptureQuote(hadith: "muslim:970a", cite: "Sahih Muslim 970", arabic: 19...34, english: 0...27)

                        ArticleParagraph(articleMarkdown: "**Are astrology, fortune-telling, and magic shirk?**")
                        ArticleParagraph(verbatim: "Astrology is a branch of magic (Sunan Abi Dawud 3905) and attributing rain to a star is disbelief in Allah (Sahih al-Bukhari 846), both quoted below. Asking a fortune-teller voids the prayer of forty nights (Sahih Muslim 2230), and believing him is worse; the Prophet (peace be upon him) said that whoever goes to a kaahin (كَاهِن, a soothsayer who claims to know the unseen) and believes what he says has nothing to do with what was sent down to Muhammad (Sunan Abi Dawud 3904; graded Sahih by al-Albani).")
                        ScriptureQuote(hadith: "abudawud:3904", cite: "Sunan Abi Dawud 3904; graded Sahih by al-Albani", english: [4...15, 46...58], arabicText: "مَنْ أَتَى كَاهِنًا فَصَدَّقَهُ بِمَا يَقُولُ … فَقَدْ بَرِئَ مِمَّا أَنْزَلَ اللَّهُ عَلَى مُحَمَّدٍ")
                        ArticleParagraph(verbatim: "Where do the kaahins get the occasional truth that impresses their clients? A’ishah (may Allah be pleased with her) asked exactly that:")
                        ScriptureQuote(hadith: "muslim:2228a", cite: "Sahih Muslim 2228", arabic: 36...48, english: 23...51)
                        ScriptureQuote(hadith: "bukhari:3210", cite: "Sahih al-Bukhari 3210", arabic: 45...72, english: 6...48)
                        ArticleParagraph(verbatim: "Magic is the second of the seven destroyers (Sahih al-Bukhari 2766), and the Quran says of those who buy it that they have no share in the Hereafter (Quran 2:102). Its practice involves serving devils, and that is shirk.")
                        ScriptureQuote(quran: "2:102", words: 56...65)

                        ArticleParagraph(articleMarkdown: "**Are omens and superstitions shirk?**")
                        ArticleParagraph(articleMarkdown: "Omens (**Tiyarah (طِيَرَة)**, from ط-ي-ر, a bird, because the Arabs would startle a bird and take its direction of flight as a sign) are shirk by the Prophet’s own words (Sunan Abi Dawud 3910, quoted below), because they attach harm and benefit to something Allah gave no power. Black cats, broken mirrors, unlucky numbers and days, and “touch wood” all fall under it. Islam replaces the omen with the good word:")
                        ScriptureQuote(hadith: "bukhari:5776", cite: "Sahih al-Bukhari 5776", arabic: 29...42, english: 4...22)
                        ArticleParagraph(verbatim: "Even swearing by something other than Allah, as pagans swore by their idols and ancestors, was forbidden as a form of shirk:")
                        ScriptureQuote(hadith: "tirmidhi:1535", cite: "Jami‘ at-Tirmidhi 1535; graded Sahih by al-Albani", arabic: 41...48, english: 31...42)
                        ArticleParagraph(verbatim: "The cure the Prophet (peace be upon him) gave is tawakkul, reliance on Allah, which drives the omen out of the heart.")

                        ArticleParagraph(articleMarkdown: "**Is it shirk to seek blessing from a tree, a stone, or a place?**")
                        ArticleParagraph(verbatim: "Yes, if one believes the thing itself gives blessing. On a campaign the Prophet (peace be upon him) passed a tree of the pagans called Dhaat AnwaaT, on which they used to hang their weapons, and some of those with him asked for one like it:")
                        ScriptureQuote(hadith: "tirmidhi:2180", cite: "Jami‘ at-Tirmidhi 2180; graded Sahih by al-Albani", arabic: 40...82, english: 0...55)
                        ArticleParagraph(verbatim: "Blessing (barakah) belongs to Allah, who places it where He wills: in the Quran, in Zamzam, in the sacred places He named. It is not sought from a tree, a wall, a saint’s cloth, or a stone.")

                        ArticleParagraph(articleMarkdown: "**What of nature, “Mother Earth,” the sun and the moon?**")
                        ArticleParagraph(verbatim: "They are creatures and signs. The sun, moon, mountains, and trees prostrate to Allah (Quran 22:18, quoted below); to prostrate to them is to worship a fellow servant, and Allah forbade it in so many words:")
                        ScriptureQuote(quran: "41:37", words: 6...14)
                        ArticleParagraph(verbatim: "Ibrahim (peace be upon him) reasoned from the setting of the star, the moon, and the sun that what vanishes cannot be a lord (Quran 6:76-79). The Quran invites us to look at nature and see the One behind it:")
                        ScriptureQuote(quran: "2:164")
                        ScriptureQuote(quran: "10:31")
                        ArticleParagraph(verbatim: "Caring for the earth is a duty in Islam; the Prophet (peace be upon him) said that no Muslim plants a tree or sows a crop from which a bird, a person, or an animal eats but that it is counted as charity for him (Sahih al-Bukhari 2320, Sahih Muslim 1553). But the earth is Allah’s creation and our trust, not our mother or our goddess.")
                        ScriptureQuote(hadith: "bukhari:2320", cite: "Sahih al-Bukhari 2320, Sahih Muslim 1553", arabic: 35...54, english: 4...38)

                        ArticleParagraph(articleMarkdown: "**Did Islam keep pagan rites?**")
                        ArticleParagraph(verbatim: "No. Hajj, Tawaaf, the sacrifice, and the sanctity of the House are older than paganism in Arabia; they are the rites of Ibrahim, whom Allah commanded:")
                        ScriptureQuote(quran: "22:27")
                        ScriptureQuote(quran: "2:125", words: 11...21)
                        ArticleParagraph(verbatim: "The pagans had corrupted these rites with naked Tawaaf, whistling and clapping at the House, a partner in the talbiyah (see the key terms below), and tribal privileges. Quraysh, calling themselves al-Hums, would not stand at Arafaat with the other Arabs:")
                        ScriptureQuote(hadith: "bukhari:4520", cite: "Sahih al-Bukhari 4520", arabic: 20...53, english: 0...51)
                        ArticleParagraph(verbatim: "Islam stripped every one of these away and restored the rite of Ibrahim. In the year before the Farewell Hajj Abu Bakr had it proclaimed:")
                        ScriptureQuote(hadith: "bukhari:1622", cite: "Sahih al-Bukhari 1622", arabic: 53...62, english: 43...64)
                        ArticleParagraph(verbatim: "And in the Farewell Hajj itself, standing at Arafaat, the Prophet (peace be upon him) declared:")
                        ScriptureQuote(hadith: "muslim:1218a", cite: "Sahih Muslim 1218", arabic: 797...808, english: 1305...1328)
                        ArticleParagraph(verbatim: "A rite is pagan by what it is offered to, not by its age. Prostration, fasting, and pilgrimage existed among idolaters too; offered to Allah alone, on His command, they are worship.")

                        ArticleParagraph(articleMarkdown: "**What were al-Laat, al-Uzza, and Manaat, and what became of them?**")
                        ArticleParagraph(verbatim: "Al-Laat was a white stone at Ta’if, the idol of Thaqeef, with a house built over it; al-Uzza was a group of trees with a shrine at Nakhlah, the most venerated idol of Quraysh; Manaat was a stone at Qudayd on the coast road to Madinah, venerated by the Aws and Khazraj. The Quran named them and stripped them of everything but their names (Quran 53:19-23, quoted below). After the conquest of Makkah in 8 AH the Prophet (peace be upon him) sent Khalid ibn al-Walid to al-Uzza, and he destroyed it and its shrine, and he sent Sa‘d ibn Zayd al-Ashhali to Manaat; al-Laat was demolished when Thaqeef accepted Islam in 9 AH, by al-Mugheerah ibn Shu‘bah and Abu Sufyan (Ibn Hishaam, as-Seerah an-Nabawiyyah 2/436–437, 2/541–542; Ibn Sa‘d, aT-Tabaqaat al-Kubra 2/146–147; Ibn Kathir, al-Bidaayah wan-Nihaayah 6/607–608, 7/142, 7/214–215). He also sent Jareer ibn Abdullah to the idol-house of Khath‘am in the south:")
                        ScriptureQuote(hadith: "bukhari:3020", cite: "Sahih al-Bukhari 3020", arabic: 25...37, english: 6...27)
                        ArticleParagraph(verbatim: "Jareer went with a hundred and fifty horsemen, tore it down, and burned it. Within two years of the conquest not one of the great idols of Arabia was standing.")

                        ArticleParagraph(articleMarkdown: "**Is asking the jinn or spirits shirk?**")
                        ArticleParagraph(verbatim: "Yes. Seeking refuge with the jinn, asking them for knowledge or help, and making pacts with them was the paganism of the old Arabs (Quran 72:6, quoted below), and the jinn and the angels will disown their worshippers on the Day of Judgement (Quran 34:41). Allah describes the reckoning:")
                        ScriptureQuote(quran: "6:128", words: 3...16)
                        ScriptureQuote(quran: "6:100")
                        ArticleParagraph(verbatim: "Spirit-guides, séances, channelling, and “communicating with the departed” are the same thing in modern dress. The one who answers is a jinn, and the price is the servant’s religion. Refuge is sought from the jinn, in Allah, not with the jinn.")

                        ArticleParagraph(articleMarkdown: "**Are crystals, energy healing, and “manifesting” paganism?**")
                        ArticleParagraph(verbatim: "To believe that a stone heals by its own energy, that a ritual draws “abundance” from “the universe,” or that one’s intention bends the cosmos is to attribute Allah’s acts to His creation. It is the intercession excuse in new words (Quran 39:3) and the calling on what cannot answer (Quran 10:106; 7:194):")
                        ScriptureQuote(quran: "13:14")
                        ScriptureQuote(quran: "16:53")
                        ScriptureQuote(quran: "39:3", words: 4...15)
                        ArticleParagraph(verbatim: "Islam has its own healing: medicine, which the Prophet (peace be upon him) commanded, and ruqyah with the Quran and the supplications he taught. When the Companions asked him about the incantations they had used in Jaahiliyyah (جَاهِلِيَّة, from ج-ه-ل, ignorance: the age before Islam), he said:")
                        ScriptureQuote(hadith: "muslim:2200", cite: "Sahih Muslim 2200", arabic: 38...48, english: 10...32)
                        ArticleParagraph(verbatim: "And the one who wants provision is told where it comes from:")
                        ScriptureQuote(quran: "65:3", words: 5...10)
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Is the Ka‘bah or the Black Stone idolatry?**")
                        ArticleParagraph(verbatim: "No. Muslims pray toward the Ka‘bah, not to it; it is a direction commanded by Allah, so that the whole Ummah faces one point:")
                        ScriptureQuote(quran: "2:144", words: 9...19)
                        ArticleParagraph(verbatim: "The House was built by Ibrahim on the condition “do not associate anything with Me” (Quran 22:26):")
                        ScriptureQuote(quran: "22:26")
                        ArticleParagraph(verbatim: "As for the Black Stone, the Muslims kiss it only because the Prophet (peace be upon him) did, and the Companions said so plainly. Umar (may Allah be pleased with him) came to it, kissed it, and said:")
                        ScriptureQuote(hadith: "bukhari:1597", cite: "Sahih al-Bukhari 1597, Sahih Muslim 1270", arabic: 28...46, english: 11...42)
                        ArticleParagraph(verbatim: "No Muslim prays to the stone, asks it for anything, or believes it hears. Idolatry is directing worship to a created thing; following a command about where to face is obedience to the Creator.")

                        ArticleParagraph(articleMarkdown: "**Are shrines, relics, and saints’ tombs paganism?**")
                        ArticleParagraph(verbatim: "Praying to the dead, asking them for children or cures, vowing and sacrificing at their graves, and circling their shrines is the same shirk as the idols of Nuh’s people, which began as the honouring of righteous men (Quran 71:23).")
                        ScriptureQuote(quran: "71:23")
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) warned against the first step on that road even on his deathbed:")
                        ScriptureQuote(hadith: "bukhari:435", cite: "Sahih al-Bukhari 435, Sahih Muslim 531", arabic: 48...56, english: 37...56)
                        ScriptureQuote(hadith: "muslim:532", cite: "Sahih Muslim 532", arabic: 91...110, english: 65...100)
                        ArticleParagraph(verbatim: "He sent Ali to level every raised grave (Sahih Muslim 969), and he forbade plastering graves, sitting on them, and building over them (Sahih Muslim 970). Visiting graves to remember death and to pray for the dead is Sunnah; building shrines over them and praying to their occupants is the very thing the Prophet (peace be upon him) cursed. Ibn al-Qayyim (may Allah have mercy on him) devoted a long section of Ighaathat al-Lahfaan to showing how the veneration of graves turns into the worship of their occupants.")
                        ScriptureQuote(hadith: "muslim:970a", cite: "Sahih Muslim 970", arabic: 19...34, english: 0...27)

                        ArticleParagraph(articleMarkdown: "**Is it shirk to seek blessing from a tree, a stone, or a place?**")
                        ArticleParagraph(verbatim: "Yes, if one believes the thing itself gives blessing. On a campaign the Prophet (peace be upon him) passed a tree of the pagans called Dhaat AnwaaT, on which they used to hang their weapons, and some of those with him asked for one like it:")
                        ScriptureQuote(hadith: "tirmidhi:2180", cite: "Jami‘ at-Tirmidhi 2180; graded Sahih by al-Albani", arabic: 40...82, english: 0...55)
                        ArticleParagraph(verbatim: "Blessing (barakah) belongs to Allah, who places it where He wills: in the Quran, in Zamzam, in the sacred places He named. It is not sought from a tree, a wall, a saint’s cloth, or a stone.")
                    }
                }

                Section(header: ArticleHeader("THE INVITATION")) {
                    ScriptureQuote(quran: "43:26-27")

                    ScriptureQuote(quran: "109:1-6")

                    ArticleParagraph(verbatim: "Allah is nearer than any idol, hears without any intermediary, and forgives the one who turns to Him. The pagan is invited to worship the One he already knows made him.")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Paganism is the worship of created things, born of excess in honouring the dead and the beautiful. The pagans themselves admit that Allah created them, and that admission is the proof that He alone should be worshipped.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Paganism / wathaniyyah (الوَثَنِيَّة)**: from **wathan (وَثَن)**, an idol; the scholars of language say a wathan is anything set up to be worshipped, of stone or otherwise, while a **Sanam (صَنَم)** is an image carved in a form. The Quran uses both words for what Ibrahim (peace be upon him) rejected:")
                        ScriptureQuote(quran: "22:30", words: 17...23)
                        ScriptureQuote(quran: "29:17", words: 0...24)

                        ArticleParagraph(articleMarkdown: "**Shirk (شِرك)**: from sharika, to share; giving to another any of what belongs to Allah alone: worship, prayer, sacrifice, vows, fear, hope, or lordship. It is the essence of every paganism and the one sin not forgiven for the one who dies upon it (Quran 4:48):")
                        ScriptureQuote(quran: "4:48", words: 0...12)
                        ScriptureQuote(quran: "22:31", words: 5...20)

                        ArticleParagraph(articleMarkdown: "**Taaghoot (طَاغُوت)**: from Tagha, to exceed all bounds; Ibn al-Qayyim (may Allah have mercy on him) defined it as anything by which a servant exceeds his limit, whether something worshipped, followed, or obeyed in place of Allah (I‘laam al-Muwaqqi‘een 1/40). Every idol set up to be served in Allah’s place, and every devil who calls people to it, is a Taaghoot; the righteous man venerated without his consent is not one, and he will disown those who worshipped him on the Day of Judgement. Rejecting the Taaghoot is the first half of faith:")
                        ScriptureQuote(quran: "2:256", words: 9...20)
                        ScriptureQuote(quran: "39:17", words: 0...9)

                        ArticleParagraph(articleMarkdown: "**Jaahiliyyah (جَاهِلِيَّة)**: “the age of ignorance,” the state of the Arabs before revelation: idols, blood feuds, burying daughters, usury, boasting of lineage, and omens. The Quran uses the word for the traits themselves, in the zeal of the disbelievers and even in the thoughts and display it warns the believers against (Quran 48:26; 3:154; 33:33); the Prophet (peace be upon him) told Abu Dharr, when he insulted a man by his mother, that he was a man in whom there was still jaahiliyyah (Sahih al-Bukhari 30).")
                        ScriptureQuote(quran: "48:26", words: 6...8)
                        ScriptureQuote(quran: "3:154", words: 15...20)
                        ScriptureQuote(quran: "33:33", words: 3...7)
                        ScriptureQuote(hadith: "bukhari:30", cite: "Sahih al-Bukhari 30", arabic: 40...48, english: 45...65)
                        ArticleParagraph(verbatim: "Allah asks:")
                        ScriptureQuote(quran: "5:50")

                        ArticleParagraph(articleMarkdown: "**Hubal, al-Laat, al-Uzza, and Manaat**: the chief idols of the Arabs. Hubal stood at the Ka‘bah itself and was the idol of Quraysh; at UHud Abu Sufyan, still a pagan, cried out in its name, and the Prophet (peace be upon him) had the Muslims answer him:")
                        ScriptureQuote(hadith: "bukhari:4043", cite: "Sahih al-Bukhari 4043", arabic: 141...163, english: 248...281)
                        ArticleParagraph(verbatim: "Al-Laat was the idol of Thaqeef at Ta’if; al-Uzza, the most honoured by Quraysh, was at Nakhlah on the road to Ta’if; and Manaat stood at Qudayd by the sea, venerated by the Aws and Khazraj. The Quran named all three and mocked the claim that they were “daughters of Allah” while the pagans themselves wanted only sons:")
                        ScriptureQuote(quran: "53:19-23")
                        ArticleParagraph(verbatim: "All of them were destroyed in the eighth and ninth years after the Hijrah (see the questions above).")

                        ArticleParagraph(articleMarkdown: "**Amr ibn LuHayy**: the chief of Khuzaa‘ah who, generations before the Prophet (peace be upon him), brought idol worship into the pure religion of Ibrahim and Isma‘il at Makkah. Ibn Ishaq relates, in the Seerah of Ibn Hishaam, that he was the first to change the religion of Isma‘il: he brought the idol Hubal from Syria, set it up for the people to worship, and instituted the sacred animals that were dedicated to the gods. The Prophet (peace be upon him) saw his punishment:")
                        ScriptureQuote(hadith: "bukhari:3521", cite: "Sahih al-Bukhari 3521, Sahih Muslim 2856", arabic: 44...59, english: 57...90)

                        ArticleParagraph(articleMarkdown: "**The idols of the people of Nuh**: Wadd, Suwaa‘, Yaghooth, Ya‘ooq, and NaSr (Quran 71:23), which Ibn Abbas (may Allah be pleased with him) explained were the names of righteous men whose statues were later worshipped (Sahih al-Bukhari 4920, quoted above). Ibn Taymiyyah (may Allah have mercy on him) drew from this the rule that shirk first entered mankind through excessive veneration of the righteous and their graves (IqtiDaa’ aS-SiraaT al-Mustaqeem).")

                        ArticleParagraph(articleMarkdown: "**Tiyarah (طِيَرَة)**: from Tayr, a bird; taking omens, originally from the flight of birds, then from any sign, day, number, or event. The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "abudawud:3910", cite: "Sunan Abi Dawud 3910; graded Sahih by al-Albani", arabic: 32...35, english: 4...16)
                        ArticleParagraph(verbatim: "The narrator, Ibn Mas‘ud (may Allah be pleased with him), added that there is none of us but that something of it touches him, but Allah removes it by reliance on Him. The Prophet (peace be upon him) also said:")
                        ScriptureQuote(hadith: "bukhari:5757", cite: "Sahih al-Bukhari 5757", arabic: 31...38, english: 4...13)
                        ArticleParagraph(verbatim: "That is: no disease spreads by itself without Allah’s decree, no bird-omen, no owl of the dead calling from a grave, and no ill luck in the month of Safar.")

                        ArticleParagraph(articleMarkdown: "**Kaahin (كَاهِن)**: a fortune-teller or soothsayer who claims knowledge of the unseen, in the old Arabia by contact with a jinn. The Quran closes that door:")
                        ScriptureQuote(quran: "27:65", words: 0...9)
                        ScriptureQuote(hadith: "muslim:2230", cite: "Sahih Muslim 2230", arabic: 36...47, english: 0...20)

                        ArticleParagraph(articleMarkdown: "**SiHr (سِحر)**: magic; spells, knots, and the summoning of devils to harm, bind, or separate. The Quran traces it to the devils in the days of Sulayman, who taught people “that by which they cause separation between a man and his wife” (Quran 2:102), and Surat al-Falaq seeks refuge from “the blowers in knots” (Quran 113:4).")
                        ScriptureQuote(quran: "113:4")
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) counted it second only to shirk among the destroyers:")
                        ScriptureQuote(hadith: "bukhari:2766", cite: "Sahih al-Bukhari 2766", arabic: 35...68, english: 4...93)

                        ArticleParagraph(articleMarkdown: "**Tanjeem (تَنجِيم)**: from najm, a star; astrology, reading fates and fortunes in the heavens. Astronomy, the study of the stars for calendars, direction, and knowledge, is praised in the Quran; astrology is a branch of magic:")
                        ScriptureQuote(hadith: "abudawud:3905", cite: "Sunan Abi Dawud 3905; graded hasan by al-Albani", arabic: 40...51, english: 4...29)
                        ScriptureQuote(hadith: "bukhari:846", cite: "Sahih al-Bukhari 846", arabic: 82...92, english: 90...109)

                        ArticleParagraph(articleMarkdown: "**Nature worship and animism**: worship of the sun, moon, stars, rivers, mountains, trees, and the spirits held to live in them, from the Egyptians and Babylonians to modern “Mother Earth” cults. The Quran presents all of nature as itself a worshipper, never a god:")
                        ScriptureQuote(quran: "22:18", words: 0...20)

                        ArticleParagraph(articleMarkdown: "**Ancestor worship**: offerings, prayers, and vows to the spirits of the dead, found in the old Roman, Chinese, and African religions and in modern “veneration” of the departed. The Quran shows the dead, the angels, and the righteous disowning such worship on the Day of Judgement:")
                        ScriptureQuote(quran: "34:40-41")
                        ScriptureQuote(quran: "72:6")

                        ArticleParagraph(articleMarkdown: "**Hajj and Tawaaf**: the rites Allah gave to Ibrahim (peace be upon him) at the House he built for the worship of Allah alone:")
                        ScriptureQuote(quran: "22:26")
                        ArticleParagraph(verbatim: "Allah then commanded Ibrahim to proclaim the Hajj, and described its sacrifice, its feeding of the poor, and its Tawaaf around the ancient House (Quran 22:27-29). The pagans kept the rites but corrupted them: they filled the House with idols, performed Tawaaf naked, and added a partner to the talbiyah. Ibn Abbas (may Allah be pleased with him) reported:")
                        ScriptureQuote(hadith: "muslim:3028", cite: "Sahih Muslim 3028", arabic: 37...49, english: 0...31)
                        ScriptureQuote(hadith: "muslim:1185", cite: "Sahih Muslim 1185", arabic: 30...67, english: 0...52)
                        ScriptureQuote(quran: "8:35")

                        ArticleParagraph(articleMarkdown: "**Modern paganism**: neo-paganism and Wicca, which revive the old gods and goddesses and “the Goddess”; crystals and stones believed to carry healing energy; “manifesting,” in which one asks “the universe” for what one wants; and astrology, tarot, and spirit-guides. These are the old shirk in new words: calling on what cannot hear, and attributing giving and healing to what has no power:")
                        ScriptureQuote(quran: "10:106")
                        ScriptureQuote(quran: "46:5")
                    }
                }

                ArticleSourcesSection(article: "PaganismAnswerView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Answering Paganism")
        .englishArticle().selectableArticleList(article: "PaganismAnswerView")
    }
}

struct BuddhismAnswerView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Buddhism seeks escape from suffering through detachment and rebirth, without a Creator. The Quran answers that the world has a purpose and a Maker, that suffering is a test with meaning, that the self is real and accountable, and that salvation is by Allah's mercy, not by extinguishing desire.")
                    #if os(iOS)
                    ArticleFigureCard("oneLife")
                    #endif
                }

                Section(header: ArticleHeader("WHAT BUDDHISM TEACHES")) {
                    ArticleParagraph(articleMarkdown: "Buddhism follows Siddhartha Gautama, the Buddha (“the awakened one”), who lived in northern India around the fifth century BCE. Its core is the Four Noble Truths: there is suffering, and all conditioned existence is marked by it (**dukkha**), suffering comes from craving, it ends by ending craving, and the way is the Eightfold Path of ethics, meditation, and wisdom. It teaches **karma** and rebirth, denies a permanent self (**anatta**), and aims at **nirvana**, the extinction of craving and of rebirth. It has no Creator God; the Buddha did not teach one. In practice most Buddhists bow to and make offerings before images of the Buddha and of bodhisattvas, and some schools venerate many celestial beings.")

                    ArticleTreeCard("The Four Noble Truths", note: "The core of Buddhism", branches: [
                        ArticleBranch("Suffering", "There is suffering (**dukkha**), and all conditioned existence is marked by it."),
                        ArticleBranch("Its cause", "Suffering comes from craving."),
                        ArticleBranch("Its end", "It ends by ending craving."),
                        ArticleBranch("The way", "The Eightfold Path of ethics, meditation, and wisdom."),
                    ])
                }

                Section(header: ArticleHeader("1. THE WORLD HAS A MAKER AND A PURPOSE")) {
                    ArticleParagraph(verbatim: "A path that begins with suffering but never asks who made the sufferer has left out the first question. The Quran puts it directly:")
                    ScriptureQuote(quran: "52:35-36")

                    ScriptureQuote(quran: "44:38-39")

                    ScriptureQuote(quran: "23:115")

                    ArticleParagraph(verbatim: "Suffering is not the nature of existence; it is a test set by a Creator who made both death and life for a purpose:")
                    ScriptureQuote(quran: "67:2")
                }

                Section(header: ArticleHeader("2. SUFFERING HAS MEANING")) {
                    ArticleParagraph(verbatim: "Islam does not deny suffering; it gives it a reason and an end. It purifies, it is answered by patience, and it is followed by ease:")
                    ScriptureQuote(quran: "2:155-157")

                    ScriptureQuote(quran: "94:5-6")

                    ArticleParagraph(verbatim: "The Prophet (peace be upon him) said:")
                    ScriptureQuote(hadith: "bukhari:5641", cite: "Sahih al-Bukhari 5641", arabic: 40...63, english: 4...39)

                    ScriptureQuote(hadith: "muslim:2999", cite: "Sahih Muslim 2999", arabic: 39...64, english: 0...73)

                    ArticleChecklist([
                        "Islam does not deny it",
                        "It has a reason and an end",
                        "It purifies",
                        "It is answered by patience",
                        "It is followed by ease",
                    ], title: "What Islam says of suffering")

                    ArticleParagraph(verbatim: "The answer to craving is not to extinguish the self but to direct it: to want Allah and the Hereafter more than the world. The Buddha sought to escape the cycle; the believer is not in a cycle, but on a single road to his Lord.")
                }

                Section(header: ArticleHeader("3. THE SOUL IS REAL AND RETURNS ONCE")) {
                    ArticleParagraph(verbatim: "Buddhism denies a lasting self, yet speaks of rebirth; what, then, is reborn? The Quran affirms the soul as real, created, and known to its Maker, and affirms one death and one resurrection:")
                    ScriptureQuote(quran: "17:85")

                    ScriptureQuote(quran: "39:42")

                    ScriptureQuote(quran: "23:99-100")

                    ArticleParagraph(verbatim: "Justice is real too, and exact, but it is the justice of a Judge who knows every deed, not an impersonal karma that punishes a person for a past he cannot recall.")

                    ArticleTableCard("The self, rebirth, and justice", columns: ["", "Buddhism", "The Quran"], rows: [
                        ["The self", "Denies a lasting self", "The soul is real, created, and known to its Maker"],
                        ["After death", "Speaks of rebirth", "One death and one resurrection"],
                        ["Justice", "An impersonal karma", "The justice of a Judge who knows every deed"],
                    ])
                    #if os(iOS)
                    ArticleFigureCard("karmaJudge")
                    #endif
                }

                Section(header: ArticleHeader("4. THE MIDDLE WAY IS THE SUNNAH")) {
                    ArticleParagraph(verbatim: "The Buddha left extreme asceticism for a “middle way,” yet his path still turned monks from marriage, property, and the world. Islam’s middle way is fuller: enjoy what Allah made lawful, in moderation, and worship Him in the midst of life:")
                    ScriptureQuote(quran: "7:32", words: 0...10)

                    ScriptureQuote(quran: "25:67")

                    ScriptureQuote(hadith: "bukhari:5063", cite: "Sahih al-Bukhari 5063", arabic: 119...124, english: 143...161)

                    ArticleParagraph(verbatim: "And the goal is not the extinction of the self but its fulfilment: a soul at peace, returning to its Lord, in a Paradise where craving is satisfied, not destroyed.")

                    ArticleVersus(ArticleVersus.Side("The Buddha’s middle way", caption: "He left extreme asceticism, yet his path still turned monks from marriage, property, and the world."),
                                  ArticleVersus.Side("Islam’s middle way", caption: "Fuller: enjoy what Allah made lawful, in moderation, and worship Him in the midst of life."), quranic: false, correct: .right)
                    #if os(iOS)
                    ArticleFigureCard("sunnahMiddle")
                    #endif
                }

                Section(header: ArticleHeader("5. SALVATION IS BY MERCY, NOT BY SELF-EFFORT ALONE")) {
                    ArticleParagraph(verbatim: "Buddhism has no one to turn to; each person must work out his own release. Islam says the effort is required, but the end is a gift:")
                    ScriptureQuote(hadith: "bukhari:5673", cite: "Sahih al-Bukhari 5673, Sahih Muslim 2816", arabic: 29...51, english: 6...52)

                    ScriptureQuote(hadith: "muslim:2664", cite: "Sahih Muslim 2664", arabic: 39...58, english: 0...40)

                    ArticleParagraph(verbatim: "As for the statues and offerings, the Buddha himself, by the Buddhist account, said that he is truly honoured by following his teaching (Mahaparinibbana Sutta, DN 16); and the worship of images is the shirk every prophet forbade (Quran 21:52-54).")
                    ScriptureQuote(quran: "21:52-54")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Was the Buddha a prophet?**")
                        ArticleParagraph(verbatim: "We do not know. Allah sent messengers whose stories He did not tell us:")
                        ScriptureQuote(quran: "4:164", words: 0...9)
                        ScriptureQuote(quran: "16:36", words: 0...10)
                        ArticleParagraph(verbatim: "So a messenger may well have been sent to the people of the Ganges plain. But every messenger taught one thing above all:")
                        ScriptureQuote(quran: "21:25")
                        ArticleParagraph(verbatim: "The Buddhism that has come down to us teaches no Creator and directs no worship to Him. So either the Buddha’s teaching was changed after him, as the teaching of Isa (peace be upon him) was changed, or he was not a messenger of Allah. We do not affirm his prophethood, and we do not insult him; we say what we know and stop at what we do not (Quran 40:78).")
                        ScriptureQuote(quran: "40:78", words: 0...13)

                        ArticleParagraph(articleMarkdown: "**Does Buddhism have a God?**")
                        ArticleParagraph(verbatim: "Classical Buddhism has none; it speaks of gods (devas) as beings within the cycle, but of no Creator. The Quran’s answer is the question it puts to every denier: were you created by nothing, or did you create yourselves, or did you create the heavens and the earth? (Quran 52:35-36, quoted above.) The messengers put the same question to their peoples:")
                        ScriptureQuote(quran: "14:10", words: 1...17)
                        ArticleParagraph(verbatim: "Tellingly, Buddhists in practice do bow, make offerings, and ask for help, before the Buddha, before the bodhisattvas, and before local spirits. A religion without a God has not kept its followers from worshipping, because the fiTrah demands an object:")
                        ScriptureQuote(quran: "30:30")

                        ArticleParagraph(articleMarkdown: "**Is meditation allowed?**")
                        ArticleParagraph(verbatim: "Reflection and remembrance are commanded. The believers are those who “give thought to the creation of the heavens and the earth” (Quran 3:191, quoted below), and Allah asks:")
                        ScriptureQuote(quran: "30:8", words: 0...14)
                        ArticleParagraph(verbatim: "The heart finds its rest in dhikr (ذِكر, the remembrance of Allah) (Quran 13:28), and the Prophet (peace be upon him) himself withdrew to reflect and worship before revelation came. A’ishah (may Allah be pleased with her) said:")
                        ScriptureQuote(hadith: "bukhari:3", cite: "Sahih al-Bukhari 3", arabic: 47...68, english: 24...61)
                        ArticleParagraph(verbatim: "What is not allowed is Buddhist meditation as such: chanting mantras, visualising Buddhas, emptying the self to realise “no-self,” or sitting before a statue in a posture of devotion. Islamic reflection has an object, Allah and His signs; it fills the heart rather than emptying it. The prayer itself, with its stillness, its recitation, and its prostration, is the Muslim’s daily discipline of the mind, and the Sunnah retreat (i‘tikaaf) in the mosque is his seclusion.")

                        ArticleParagraph(articleMarkdown: "**Is Islam against desire and pleasure?**")
                        ArticleParagraph(verbatim: "No. Allah rebukes those who forbid His adornment and good provision (Quran 7:32, quoted above), and commands:")
                        ScriptureQuote(quran: "5:87-88")
                        ScriptureQuote(quran: "28:77", words: 0...15)
                        ArticleParagraph(verbatim: "The believer’s prayer asks for both worlds:")
                        ScriptureQuote(quran: "2:201", words: 3...13)
                        ArticleParagraph(verbatim: "When Abu ad-Dardaa’ fasted every day and prayed every night, his brother Salman (may Allah be pleased with them) made him eat and sleep and told him that his Lord, his own self, and his family each had a right over him; the Prophet (peace be upon him) said: “Salman has spoken the truth” (Sahih al-Bukhari 1968). He refused the three men who vowed perpetual fasting, all-night prayer, and celibacy: whoever turns away from my Sunnah is not of me (Sahih al-Bukhari 5063, quoted above). Desire is not the enemy; disobedience is. Pleasure within Allah’s limits is His gift, and gratitude for it is worship.")
                        ScriptureQuote(hadith: "bukhari:1968", cite: "Sahih al-Bukhari 1968", arabic: 96...130, english: 164...226)

                        ArticleParagraph(articleMarkdown: "**Karma or qadar?**")
                        ArticleParagraph(articleMarkdown: "**Qadar (قَدَر)**, from ق-د-ر, to measure out, is Allah’s decree: His knowledge, His writing, His will, and His creating of all that is. Both qadar and karma say deeds have consequences. The difference is who keeps the account. In Islam it is a Lord who sees:")
                        ScriptureQuote(quran: "99:7-8")
                        ScriptureQuote(quran: "4:40")
                        ScriptureQuote(quran: "6:164", words: 9...19)
                        ArticleParagraph(verbatim: "Karma has no mercy and no one to ask for it. Allah has both:")
                        ScriptureQuote(quran: "39:53")
                        ArticleParagraph(verbatim: "And in a hadith qudsi Allah says:")
                        ScriptureQuote(hadith: "muslim:2577a", cite: "Sahih Muslim 2577", arabic: 88...100, english: 94...118)
                        ArticleParagraph(verbatim: "Qadar also answers the child born blind or poor, for whom karma has only the verdict of a past life: he has done nothing wrong, his trial is measured with mercy, and his patience will be rewarded without account (Quran 39:10).")

                        ArticleParagraph(articleMarkdown: "**Rebirth or resurrection?**")
                        ArticleParagraph(verbatim: "Resurrection. There is no return to this world (Quran 23:99-100, quoted above). What returns is the same person, raised from the dead by the One who made him the first time:")
                        ScriptureQuote(quran: "21:104", words: 6...15)
                        ScriptureQuote(quran: "2:28")
                        ScriptureQuote(quran: "19:67")
                        ArticleParagraph(verbatim: "Buddhism itself struggles to say what is reborn if there is no self. Islam has no such puzzle: the soul is one, it lives once, and it will stand once before its Lord.")

                        ArticleParagraph(articleMarkdown: "**Is nirvana the same as Paradise?**")
                        ArticleParagraph(verbatim: "No. Nirvana is named after the going-out of a flame: the end of craving and of rebirth. Buddhists deny that it is simple annihilation and mostly decline to describe it at all; what is not claimed for it is a person living with his Lord, for there is no Lord in it. Paradise is a place, eternal, embodied, personal, and full of delight:")
                        ScriptureQuote(quran: "41:31", words: 7...15)
                        ScriptureQuote(quran: "50:35")
                        ScriptureQuote(quran: "32:17")
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) said that Allah says:")
                        ScriptureQuote(hadith: "bukhari:3244", cite: "Sahih al-Bukhari 3244, Sahih Muslim 2824", arabic: 28...42, english: 6...32)
                        ArticleParagraph(verbatim: "The greatest of its joys is the one Buddhism cannot offer at all: seeing the Face of the Lord (Quran 75:22-23). Islam does not ask a man to stop wanting; it promises him what he wants, and better.")
                        ScriptureQuote(quran: "75:22-23")

                        ArticleParagraph(articleMarkdown: "**Should Muslims be vegetarian?**")
                        ArticleParagraph(verbatim: "No, though a Muslim may eat little meat if he likes. Allah made animals lawful and said so (Quran 5:87-88, above):")
                        ScriptureQuote(quran: "16:5")
                        ScriptureQuote(quran: "22:36")
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) ate meat, sacrificed animals, and sacrificed cows on behalf of his wives at Hajj (Sahih al-Bukhari 1709). To forbid what Allah allowed is itself a sin.")
                        ScriptureQuote(hadith: "bukhari:1709", cite: "Sahih al-Bukhari 1709", arabic: 67...85, english: 64...95)
                        ArticleParagraph(verbatim: "But Islam commands mercy to animals more strictly than any vegetarian creed:")
                        ScriptureQuote(hadith: "bukhari:3318", cite: "Sahih al-Bukhari 3318", arabic: 31...44, english: 4...33)
                        ScriptureQuote(hadith: "muslim:1955a", cite: "Sahih Muslim 1955", arabic: 36...55, english: 12...52)
                        ArticleParagraph(verbatim: "And a man was forgiven his sins for giving water to a thirsty dog; when the Companions asked whether there was reward in serving animals, the Prophet (peace be upon him) said there is a reward for serving any living creature (Sahih al-Bukhari 2363, Sahih Muslim 2244). The animals are communities like us (Quran 6:38); we are permitted to eat them, and forbidden to torment them.")
                        ScriptureQuote(hadith: "bukhari:2363", cite: "Sahih al-Bukhari 2363, Sahih Muslim 2244", arabic: 29...87, english: 4...116)
                        ScriptureQuote(quran: "6:38", words: 0...11)

                        ArticleParagraph(articleMarkdown: "**Is Buddhist compassion the same as Islamic mercy?**")
                        ArticleParagraph(verbatim: "They meet in practice and differ in root. Buddhist compassion (karuna) is a cultivated state of mind; Islamic mercy (raHmah) begins with an attribute of Allah, ar-RaHmaan, which is His alone and like no creature’s; the mercy creatures show one another is a created share He sent down among them (Sahih Muslim 2752, quoted below), and He commands it from them. The Prophet (peace be upon him) was sent as “a mercy to the worlds” (Quran 21:107), and he said:")
                        ScriptureQuote(hadith: "muslim:2319a", cite: "Sahih Muslim 2319, Sahih al-Bukhari 7376", arabic: 69...77, english: 8...26)
                        ScriptureQuote(hadith: "abudawud:4941", cite: "Sunan Abi Dawud 4941; graded Sahih by al-Albani", arabic: 37...46, english: 4...35)
                        ScriptureQuote(hadith: "muslim:2752c", cite: "Sahih Muslim 2752", arabic: 26...57, english: 0...80)
                        ScriptureQuote(quran: "21:107")
                        ArticleParagraph(verbatim: "Islamic mercy is also joined to justice: it feeds the poor by law (zakaah), protects the weak by law, and punishes the oppressor. A mercy that has no Judge behind it is only a feeling; the mercy of Islam is a command, a promise, and a Name.")

                        ArticleParagraph(articleMarkdown: "**Is monasticism praiseworthy?**")
                        ArticleParagraph(verbatim: "No. Allah called it something people invented and then failed to keep (Quran 57:27, quoted below), and the Prophet (peace be upon him) said that whoever turns away from his Sunnah of marrying, sleeping, and eating is not of him (Sahih al-Bukhari 5063, quoted above). Sa‘d ibn Abi Waqqas (may Allah be pleased with him) said:")
                        ScriptureQuote(hadith: "bukhari:5073", cite: "Sahih al-Bukhari 5073", arabic: 22...37, english: 0...25)
                        ArticleParagraph(verbatim: "The Muslim’s asceticism (zuhd) is in the heart, not in the abandonment of duties: he marries, earns, raises children, serves his neighbours, and fights injustice, and in the midst of all that he keeps his heart for Allah and seeks the Hereafter without forgetting his share of the world (Quran 28:77, above). The Companions were traders, farmers, soldiers, and fathers, and they were the best of this Ummah.")

                        ArticleParagraph(articleMarkdown: "**Is the self (nafs) an illusion?**")
                        ArticleParagraph(verbatim: "No. The soul is real, though its nature is known only to its Maker (Quran 17:85, quoted above). Allah swears by it:")
                        ScriptureQuote(quran: "91:7-10")
                        ArticleParagraph(verbatim: "It is the self that will testify on the Day of Judgement:")
                        ScriptureQuote(quran: "75:14")
                        ArticleParagraph(verbatim: "And it is the self, purified, that is welcomed home:")
                        ScriptureQuote(quran: "89:27-28")
                        ArticleParagraph(verbatim: "If there were no self there would be no one to suffer, no one to be liberated, and no one to be reborn; Buddhists have long debated how to answer that, and the doctrine of no-self sits uneasily with the Four Noble Truths it was meant to serve. Islam says: you are real, your Lord is real, and the road between you is real. Purify the self; do not deny it.")

                        ArticleParagraph(articleMarkdown: "**Are the Buddhist precepts like Islamic law?**")
                        ArticleParagraph(verbatim: "The five precepts for laypeople, not to kill, steal, commit sexual misconduct, lie, or take intoxicants, are all commanded in Islam:")
                        ScriptureQuote(quran: "6:151")
                        ScriptureQuote(quran: "5:90")
                        ArticleParagraph(verbatim: "Notice that the Quran’s list begins with the one precept Buddhism lacks: do not associate anything with Allah. Right conduct is agreed; the question is whom one is right before. A law without a Lawgiver is advice, and Islam gives the moral sense that every sound heart shares its source and its Judge.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Was the Buddha a prophet?**")
                        ArticleParagraph(verbatim: "We do not know. Allah sent messengers whose stories He did not tell us:")
                        ScriptureQuote(quran: "4:164", words: 0...9)
                        ScriptureQuote(quran: "16:36", words: 0...10)
                        ArticleParagraph(verbatim: "So a messenger may well have been sent to the people of the Ganges plain. But every messenger taught one thing above all:")
                        ScriptureQuote(quran: "21:25")
                        ArticleParagraph(verbatim: "The Buddhism that has come down to us teaches no Creator and directs no worship to Him. So either the Buddha’s teaching was changed after him, as the teaching of Isa (peace be upon him) was changed, or he was not a messenger of Allah. We do not affirm his prophethood, and we do not insult him; we say what we know and stop at what we do not (Quran 40:78).")
                        ScriptureQuote(quran: "40:78", words: 0...13)

                        ArticleParagraph(articleMarkdown: "**Does Buddhism have a God?**")
                        ArticleParagraph(verbatim: "Classical Buddhism has none; it speaks of gods (devas) as beings within the cycle, but of no Creator. The Quran’s answer is the question it puts to every denier: were you created by nothing, or did you create yourselves, or did you create the heavens and the earth? (Quran 52:35-36, quoted above.) The messengers put the same question to their peoples:")
                        ScriptureQuote(quran: "14:10", words: 1...17)
                        ArticleParagraph(verbatim: "Tellingly, Buddhists in practice do bow, make offerings, and ask for help, before the Buddha, before the bodhisattvas, and before local spirits. A religion without a God has not kept its followers from worshipping, because the fiTrah demands an object:")
                        ScriptureQuote(quran: "30:30")
                    }
                }

                Section(header: ArticleHeader("THE INVITATION")) {
                    ArticleParagraph(verbatim: "Islam agrees with the Buddhist that craving for the world enslaves, that compassion is a duty, and that the mind must be disciplined. It adds what he lacks: the One who made him, the reason he suffers, the soul that will meet its Lord, and a mercy to hope in.")
                    ScriptureQuote(quran: "36:60-61")

                    ArticleVersus(ArticleVersus.Side("Islam agrees", caption: "With the Buddhist: craving for the world enslaves, compassion is a duty, and the mind must be disciplined."),
                                  ArticleVersus.Side("Islam adds", caption: "What he lacks: the One who made him, the reason he suffers, the soul that will meet its Lord, and a mercy to hope in."), quranic: false)
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Buddhism describes suffering and denies the Creator; Islam names the Creator and gives suffering its meaning. There is one life, one soul, one Judge, and one road: worship Allah, be patient, and hope for His mercy.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Buddha**: Sanskrit for “the awakened one,” a title, not a name. It was taken by Siddhartha Gautama, a prince of the Shakya clan born at Lumbini at the foot of the Himalayas, who lived in northern India around the fifth century BCE (the traditional and the modern datings differ by some decades), left his palace and family in search of the end of suffering, and taught for the rest of his life. Buddhists hold that there were Buddhas before him and will be after him. Islam does not know whether any messenger of Allah was sent to that land in that age (Quran 40:78; see the questions above).")

                        ArticleParagraph(articleMarkdown: "**Dharma (Pali: dhamma)**: “the teaching,” the Buddha’s doctrine, and also the law of things. With **sangha**, the community of monks and nuns, and the Buddha himself, it forms the “three jewels” in which a Buddhist “takes refuge.” The Muslim takes refuge in Allah alone, and his religion is what Allah revealed, not what a man discovered.")

                        ArticleParagraph(articleMarkdown: "**The Four Noble Truths**: that there is suffering (dukkha) in all conditioned existence; that suffering arises from craving (tanha); that it ceases when craving ceases; and that the way to that cessation is the Eightfold Path. **The Eightfold Path**: right view, right intention, right speech, right action, right livelihood, right effort, right mindfulness, and right concentration. Much of this is sound conduct that Islam also commands; what is missing is the One who commands it and the One to whom the path leads.")

                        ArticleParagraph(articleMarkdown: "**Dukkha**: suffering, unsatisfactoriness, the ache of existence. The Quran does not deny it:")
                        ScriptureQuote(quran: "90:4")
                        ScriptureQuote(quran: "84:6")
                        ArticleParagraph(verbatim: "But it names its Author and its purpose: a test set by a merciful Creator, ending in a meeting with Him (Quran 67:2, quoted above).")

                        ArticleParagraph(articleMarkdown: "**Tanha**: craving or thirst, the root of suffering in Buddhist teaching. Islam does not command the extinction of desire but its direction: the believer desires Allah, His pleasure, and Paradise more than the world, and enjoys the world within His limits (Quran 7:32, quoted above).")

                        ArticleParagraph(articleMarkdown: "**Anatta**: “no-self”; the teaching that there is no permanent soul, only a passing bundle of processes. **Anicca**: impermanence, the passing of all things. Islam affirms the second and denies the first: everything created passes, but the soul is real, created, accountable, and will return to its Lord (Quran 17:85; see the questions above).")

                        ArticleParagraph(articleMarkdown: "**Karma** and **rebirth**: deeds shaping the next existence, in an endless cycle across human, animal, and celestial births, until release. Islam teaches one life, one death, one resurrection, and one judgement by a Lord who knows, not by an impersonal law (Quran 23:99-100, quoted above).")

                        ArticleParagraph(articleMarkdown: "**Nirvana**: literally “blowing out,” as of a flame; the extinction of craving and of the cycle of rebirth, described in negatives and said to be beyond description. Islam’s goal is the opposite of extinction: a real Paradise for a real person, in the presence of the Lord who made him.")

                        ArticleParagraph(articleMarkdown: "**Theravada, Mahayana, Vajrayana**: the three great branches. Theravada (“the way of the elders”), in Sri Lanka and Southeast Asia, keeps to the Pali canon and the ideal of the monk. Mahayana (“the great vehicle”), in East Asia, added many scriptures, celestial Buddhas, and the bodhisattva ideal. Vajrayana (“the diamond vehicle”), in Tibet and Mongolia, added tantric rites, mantras, and lamas. In all three, bowing before images, offerings, and appeals to Buddhas or bodhisattvas are part of ordinary devotion, though Buddhists usually call this veneration rather than the worship of a god; and none of it is directed to a Creator.")

                        ArticleParagraph(articleMarkdown: "**Bodhisattva**: in Mahayana, a being who has reached the threshold of nirvana but stays to help others, and who is prayed to for aid, such as Avalokiteshvara, who is called Guanyin in East Asia. Prayer to any being other than Allah is shirk, however compassionate that being is held to be (Quran 10:18; 39:3).")
                        ScriptureQuote(quran: "10:18", words: 0...13)
                        ScriptureQuote(quran: "39:3", words: 4...15)

                        ArticleParagraph(articleMarkdown: "**Meditation**: in Buddhism, the disciplined stilling and observation of the mind, sometimes with mantras or visualisation, aimed at insight and release. Islam has its own disciplines of the heart, reflection and remembrance, with Allah as their object (see the questions above).")

                        ArticleParagraph(articleMarkdown: "**Monasticism**: the celibate, propertyless life of the monk, the highest calling in Buddhism. Islam says of the monasticism of the Christians:")
                        ScriptureQuote(quran: "57:27", words: 11...30)

                        ArticleParagraph(articleMarkdown: "**Khaaliq (الخَالِق)**: the Creator, from khalaqa, to bring into being by measure. This is the name Buddhism leaves out and the Quran begins with:")
                        ScriptureQuote(quran: "59:24")

                        ArticleParagraph(articleMarkdown: "**Qadar (قَدَر)**: from qaddara, to measure out; Allah’s decree of all things by His knowledge and will, the Islamic answer to karma. What befalls a person is measured by a Lord who knows him, not by a ledger of past lives:")
                        ScriptureQuote(quran: "54:49")

                        ArticleParagraph(articleMarkdown: "**RooH (رُوح)**: the soul, which Allah breathes into each person and takes at death; real, single, and known to its Maker, though its nature is hidden from us (Quran 17:85, quoted above).")

                        ArticleParagraph(articleMarkdown: "**Sabr (صَبر)**: patience, from Sabara, to hold firm; the believer’s response to dukkha, which Islam makes a source of reward rather than an occasion for escape:")
                        ScriptureQuote(quran: "2:153")
                        ScriptureQuote(quran: "39:10", words: 15...20)

                        ArticleParagraph(articleMarkdown: "**Tafakkur (تَفَكُّر)**: reflection, from fakkara, to think; the Muslim’s contemplation, whose object is not emptiness but the signs of the Creator:")
                        ScriptureQuote(quran: "3:191", words: 0...16)

                        ArticleParagraph(articleMarkdown: "**Dhikr (ذِكر)**: remembrance of Allah with the tongue and the heart, in the words He and His Messenger taught; it is what gives the heart the peace that meditation seeks:")
                        ScriptureQuote(quran: "13:28")
                        ScriptureQuote(quran: "33:41")

                        ArticleParagraph(articleMarkdown: "**Rahbaaniyyah (رَهبَانِيَّة)**: monasticism, from rahiba, to fear; the withdrawal from marriage and the world that the Quran describes as a human invention (Quran 57:27, above) and that the Prophet (peace be upon him) refused for his Ummah (Sahih al-Bukhari 5063, quoted above).")
                    }
                }

                ArticleSourcesSection(article: "BuddhismAnswerView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Answering Buddhism")
        .englishArticle().selectableArticleList(article: "BuddhismAnswerView")
    }
}

struct AtheismAnswerView: View {
    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: atheism says there is no God and the universe came from nothing or made itself. The Quran answers with the argument that made a Companion's heart nearly fly: nothing comes from nothing, order does not come from chaos, and the very fiTrah of man knows its Maker."),
            .root("ilhad"),
            .figure("beliefSigns"),
        ]),
        ArticleSection("WHAT ATHEISM CLAIMS", [
            .text("Atheism denies that there is a Creator. The universe, in this view, either has no cause, or caused itself, or has always existed, and life, consciousness, and moral law arose from matter without purpose. The Quran met this claim in the Arabs who said:"),
            .ayah("45:24"),
            .text("Notice the verdict: “they are only assuming.” Atheism is not the result of knowledge; it is a claim that cannot be proved, since to know there is no God one would have to know everything."),
            .versus(ArticleVersus.Side("What atheism claims", caption: "There is no Creator. The universe has no cause, or caused itself, or has always existed."),
                    ArticleVersus.Side("The Quran’s verdict", caption: "“They are only assuming” (Quran 45:24). The claim cannot be proved: to know there is no God, one would have to know everything."), quranic: false, correct: .right),
        ]),
        ArticleSection("1. THE ARGUMENT THAT SHOOK A HEART", [
            .text("Jubayr ibn MuT‘im, still a pagan, came to Madinah and heard the Prophet (peace be upon him) recite Surat at-Tur in the Maghrib prayer. He said that when the Prophet reached these verses, his heart nearly flew (Sahih al-Bukhari 4854):"),
            .ayah("52:35-36"),
            .hadith("bukhari:4854", cite: "Sahih al-Bukhari 4854", arabic: 22...63, english: [0...78]),
            .text("There are only three possibilities for anything that begins to exist: it came from nothing, it made itself, or something else made it. Nothing produces nothing. A thing cannot make itself before it exists. So the universe, which began, was made by something outside it, uncreated, without beginning, and powerful enough to bring everything into being. That is what Muslims call Allah:"),
            .ayah("57:3"),
            .chain([
                ArticleChainLink("It came from nothing", "Nothing produces nothing"),
                ArticleChainLink("It made itself", "A thing cannot make itself before it exists"),
                ArticleChainLink("Something else made it", "So the universe, which began, was made by something outside it"),
                ArticleChainLink("That is what Muslims call Allah", "Uncreated, without beginning, and powerful enough to bring everything into being"),
            ], caption: "Three possibilities for anything that begins to exist"),
            .text("The question “then who created God?” does not apply: the argument is that whatever begins needs a maker, and Allah did not begin. The Prophet (peace be upon him) taught that this question comes from ShayTaan and is to be cut off:"),
            .hadith("bukhari:3276", cite: "Sahih al-Bukhari 3276, Sahih Muslim 134", arabic: 31...50, english: [4...40]),
        ]),
        ArticleSection("2. ORDER POINTS TO A DESIGNER", [
            .ayah("67:3-4"),
            .ayah("88:17-20"),
            .ayah("3:190-191"),
            .text("The constants of physics are balanced so finely that a small change would leave no stars, no chemistry, and no life; a single cell carries a coded library that no chance process writes; and the human eye that reads these words is the product of the very order the atheist says has no author. Ibrahim’s argument, that what sets and vanishes cannot be the lord, is the same argument: the dependent points to the Independent."),
            .ayah("41:53"),
            .table("Order that points to a Designer", columns: ["Where", "The order in it"], rows: [
                ["Physics", "Its constants are balanced so finely that a small change would leave no stars, no chemistry, and no life"],
                ["The cell", "A single cell carries a coded library that no chance process writes"],
                ["The eye", "The human eye is the product of the very order the atheist says has no author"],
            ], note: "Ibrahim’s argument, that what sets and vanishes cannot be the lord, is the same argument: the dependent points to the Independent."),
            .figure("fineTuned"),
        ]),
        ArticleSection("3. THE FITRAH", [
            .root("fitrah"),
            .markdown("The **fiTrah (فِطرَة)**, from ف-ط-ر, to originate or split something open anew, is the disposition Allah created every human upon. Belief in a Creator is not taught; it is born in every human being, and atheism is what has to be taught over it:"),
            .ayah("30:30"),
            .hadith("bukhari:1385", cite: "Sahih al-Bukhari 1385", arabic: 31...41, english: [4...31]),
            .ayah("7:172", words: 0...16),
            .text("This is why the atheist in the crashing aircraft prays, and why every people in every age has worshipped something. The Quran describes it in the pagans:"),
            .ayah("29:65"),
            .checklist([
                "Belief in a Creator is born in every human being",
                "Atheism is what has to be taught over it",
                "The atheist in the crashing aircraft prays",
                "Every people in every age has worshipped something",
            ], title: "Belief is born, not taught"),
        ]),
        ArticleSection("4. THE RESURRECTION IS NOT HARDER THAN THE FIRST CREATION", [
            .text("The atheist says a dead body cannot live again. The Quran answers with the man’s own origin:"),
            .ayah("36:78-79"),
            .ayah("2:28"),
            .ayah("75:36-40"),
            .text("And a world without resurrection is a world without justice, where the murderer and the murdered end the same. The moral sense every human has, that this cannot be right, is itself a witness that there is a Day of reckoning."),
            .chain([
                ArticleChainLink("A world without resurrection is a world without justice", "The murderer and the murdered end the same"),
                ArticleChainLink("The moral sense every human has", "It says this cannot be right"),
                ArticleChainLink("A witness that there is a Day of reckoning"),
            ], caption: "The moral sense as a witness"),
        ]),
        ArticleSection("5. WHY THE QURAN?", [
            .text("To know that God exists is the first step; the second is to know what He wants. The Quran presents itself as His word and gives its proof: recited by an unlettered man fourteen centuries ago, preserved unchanged, and free of contradiction, as it challenges its readers to test:"),
            .ayah("21:30"),
            .ayah("23:14"),
            .ayah("4:82"),
            .tree("The Quran’s proof", note: "It presents itself as the word of God", branches: [
                ArticleBranch("An unlettered man", "Recited it fourteen centuries ago."),
                ArticleBranch("Preserved", "Unchanged."),
                ArticleBranch("No contradiction", "It challenges its readers to test this."),
            ]),
        ]),
        ArticleSection("COMMON QUESTIONS", [
            .markdown("**Who created God?**"),
            .longOnly(.text("No one, and the question misunderstands the argument. The claim is not that everything has a cause but that everything that begins has a cause. The universe began; Allah did not. He is the First, with nothing before Him (Quran 57:3, quoted above), and the Eternal Refuge on whom all depend while He depends on nothing (Quran 112:2). The Prophet (peace be upon him) taught his Companions to say before sleeping:")),
            .shortOnly(.text("No one, and the question misunderstands the argument. The claim is not that everything has a cause but that everything that begins has a cause. The universe began; Allah did not. He is the First, with nothing before Him (Quran 57:3, quoted above). The Prophet (peace be upon him) taught his Companions to say before sleeping:")),
            .hadith("muslim:2713a", cite: "Sahih Muslim 2713", arabic: 55...75, english: [98...139]),
            .text("A chain of caused causes must end in an uncaused Cause, or nothing would ever have started; if every cause needed a prior cause the series would never reach the present. The Prophet (peace be upon him) told us that this question is ShayTaan’s last move and is to be cut off with refuge in Allah (Sahih al-Bukhari 3276, Sahih Muslim 134, quoted above)."),
            .markdown("**Why is there evil and suffering?**"),
            .text("Because this life is a test, not the reward:"),
            .ayah("67:2"),
            .longOnly(.ayah("21:35")),
            .ayah("2:155"),
            .longOnly(.ayah("29:2-3")),
            .longOnly(.ayah("2:216", words: 6...24)),
            .text("Much of the suffering in the world is what human hands have earned (Quran 30:41), and for the believer no pain is wasted; the Prophet (peace be upon him) said:"),
            .hadith("bukhari:5641", cite: "Sahih al-Bukhari 5641", arabic: 40...63, english: [4...39]),
            .longOnly(.hadith("bukhari:5645", cite: "Sahih al-Bukhari 5645", arabic: 40...46, english: [4...16])),
            .hadith("muslim:2999", cite: "Sahih Muslim 2999", arabic: 39...64, english: [0...73]),
            .ayah("30:41"),
            .text("The Prophet (peace be upon him) himself was orphaned, buried six of his seven children, was driven from his city, and was wounded at UHud. The atheist’s complaint proves the opposite of what he intends: if there is no God, “evil” is only what one animal dislikes, and there is nothing to complain to. The very sense that suffering ought not to be is a sense of a standard beyond the world, and of a Day when it is set right."),
            .longOnly(.markdown("**Why can’t we see God?**")),
            .longOnly(.text("Because the creature cannot bear it in this life. When Musa (peace be upon him) asked to see Him, Allah revealed Himself to the mountain and it crumbled, and Musa fell unconscious (Quran 7:143):")),
            .longOnly(.ayah("7:143", words: 23...31)),
            .longOnly(.ayah("6:103")),
            .longOnly(.text("The Prophet (peace be upon him) said:")),
            .longOnly(.hadith("muslim:179a", cite: "Sahih Muslim 179", english: [69...109], arabicText: "حِجَابُهُ النُّورُ لَو كَشَفَهُ لأَحرَقَت سُبُحَاتُ وَجهِهِ مَا انتَهَى إِلَيهِ بَصَرُهُ مِن خَلقِهِ")),
            .longOnly(.text("Seeing is promised, in the Hereafter, to those who believed without it:")),
            .longOnly(.ayah("75:22-23")),
            .longOnly(.hadith("bukhari:7434", cite: "Sahih al-Bukhari 7434", arabic: 31...41, english: [21...41])),
            .longOnly(.text("Meanwhile no one has seen his own mind, gravity, or the past, and no one doubts them; we know them by their effects. The effects of the Creator are everything that exists.")),
            .longOnly(.markdown("**Doesn’t science explain everything?**")),
            .longOnly(.text("Science describes how things happen; it cannot say why there is anything at all, why the laws are what they are, or what anything is for. To explain the workings of a machine is not to show that it had no maker. The Quran commands observation, and its first revealed word was “Recite” (Quran 96:1-5); it points to the origin of the cosmos and of life (Quran 21:30) and promises that the signs in the horizons and in ourselves will confirm it (Quran 41:53, both quoted above). Reflection on creation is the mark of “those of understanding” (Quran 3:190-191).")),
            .longOnly(.ayah("96:1-5")),
            .longOnly(.text("Allah asks:")),
            .longOnly(.ayah("39:9", words: 12...19)),
            .longOnly(.ayah("35:28", words: 7...12)),
            .longOnly(.text("Al-Khwaarizmi in algebra, Ibn al-Haytham in optics, and az-Zahraawi in surgery were believers who studied creation as a book with an Author. Science answers the “how”; revelation answers the “who” and the “why.” A man who knows only the first has read the footnotes and skipped the title page.")),
            .longOnly(.markdown("**Isn’t religion the cause of wars?**")),
            .longOnly(.text("Wars are caused by greed, pride, land, and power, in believers and unbelievers alike; men without any religion have fought as fiercely as men with one. Islam’s law of war forbids what the pagans permitted:")),
            .longOnly(.ayah("2:190")),
            .longOnly(.ayah("5:32", words: 0...26)),
            .longOnly(.ayah("2:256", words: 0...8)),
            .longOnly(.ayah("60:8")),
            .longOnly(.ayah("5:8", words: 0...18)),
            .longOnly(.text("The Prophet (peace be upon him) forbade the killing of women and children (Sahih al-Bukhari 3015), forbade treachery and mutilation (Sahih Muslim 1731), and said:")),
            .longOnly(.hadith("bukhari:3166", cite: "Sahih al-Bukhari 3166", arabic: 32...45, english: [4...31])),
            .longOnly(.hadith("bukhari:3015", cite: "Sahih al-Bukhari 3015", arabic: 22...44, english: [0...24])),
            .longOnly(.hadith("muslim:1731a", cite: "Sahih Muslim 1731", arabic: 86...106, english: [0...44])),
            .longOnly(.text("Allah even names the protection of monasteries, churches, and synagogues among the reasons He permits the believers to fight (Quran 22:40). Men fight over everything; it was religion that first told them when they may not.")),
            .longOnly(.ayah("22:40", words: 11...26)),
            .longOnly(.markdown("**Can we be good without God?**")),
            .longOnly(.text("A person can do good deeds without believing, because the knowledge of good and evil is planted in every soul by its Maker:")),
            .longOnly(.ayah("91:7-8")),
            .longOnly(.hadith("muslim:2553a", cite: "Sahih Muslim 2553", arabic: 41...53, english: [11...35])),
            .longOnly(.text("But that is the point: the moral sense is itself evidence of the One who inspired it. Without a Lawgiver, “good” is a preference, binding on no one; without a Judge, no wrong is ever set right, and the tyrant who dies in his bed has won. Islam says neither:")),
            .longOnly(.ayah("95:8")),
            .longOnly(.ayah("21:47")),
            .longOnly(.text("And no good deed is lost with Him, even the smallest (Quran 4:40). The atheist who is kind is living on borrowed capital; he acts on a law he says has no Lawgiver.")),
            .longOnly(.ayah("4:40")),
            .longOnly(.markdown("**Aren’t all religions equally man-made?**")),
            .longOnly(.text("Islam does not say all religions are equal; it says one was sent by Allah to every prophet, and men altered it:")),
            .longOnly(.ayah("3:19", words: 0...17)),
            .longOnly(.ayah("3:85")),
            .longOnly(.text("The Quran is the criterion over what came before (Quran 5:48), and it stands apart from every other scripture in two ways that can be tested: it was preserved word for word, as Allah promised, and it has never been matched, as Allah challenged (Quran 2:23; 17:88, quoted below):")),
            .longOnly(.ayah("15:9")),
            .longOnly(.ayah("5:48", words: 0...11)),
            .longOnly(.text("The man-made is many and contradictory; the revealed is one, and the differences between religions are the measure of how far men have drifted from it.")),
            .longOnly(.markdown("**What about evolution?**")),
            .longOnly(.text("Muslims believe what Allah told us about our origin: Adam (peace be upon him) was created by Allah directly, from clay, shaped by His hands, and given the soul by His breath:")),
            .longOnly(.ayah("38:71-72")),
            .longOnly(.ayah("3:59")),
            .longOnly(.text("The Prophet (peace be upon him) said:")),
            .longOnly(.hadith("bukhari:3326", cite: "Sahih al-Bukhari 3326", arabic: 29...34, english: [4...11])),
            .longOnly(.hadith("tirmidhi:2955", cite: "Jami‘ at-Tirmidhi 2955; graded Sahih by al-Albani", arabic: 41...64, english: [7...56])),
            .longOnly(.text("That living things vary and adapt is observed, and Islam does not deny it; the colours and forms of the children of Adam are themselves an example, and the hadith just quoted says where they came from. What a Muslim cannot accept is that Adam (peace be upon him) had a human or an animal ancestor, or that man is here with no Creator, no purpose, and no soul. On the first, Allah has told us plainly how Adam was made, and revelation is knowledge; the descent of species is an inference about a past nobody witnessed, however carefully it is drawn from the evidence we do have, and inferences are revised while what Allah said is not. On the second, no fossil and no mechanism can show that nobody made it: to describe how a thing works has never answered who made it, or why. So the believer studies the workings of life closely, as Allah’s handiwork, and holds what Allah said about Adam as certain.")),
            .longOnly(.markdown("**Isn’t the Quran a man’s book?**")),
            .longOnly(.text("The man it came through could not read or write:")),
            .longOnly(.ayah("29:48")),
            .longOnly(.text("He had lived forty years among his people without a line of poetry or preaching:")),
            .longOnly(.ayah("10:16")),
            .longOnly(.text("The pagans said it was dictated by a foreigner, and the Quran answered that the man they meant did not even speak Arabic (Quran 16:103). The Book challenged them to produce one surah like it (Quran 2:23) and they never did, though they were the masters of the language and would have given anything to silence him. It contains no contradiction (Quran 4:82, quoted above), it corrects the Prophet himself in places, and it describes what no man of that age knew. No man writes a book that rebukes its author.")),
            .longOnly(.ayah("16:103")),
            .longOnly(.markdown("**What if I have doubts?**")),
            .longOnly(.text("A passing doubt is not disbelief, and hating it is faith. The Companions came to the Prophet (peace be upon him) troubled by thoughts they were ashamed to speak:")),
            .longOnly(.hadith("muslim:132a", cite: "Sahih Muslim 132", arabic: 24...48, english: [0...39])),
            .longOnly(.text("Ibrahim (peace be upon him) asked to be shown how the dead are raised, “only that my heart may be satisfied” (Quran 2:260), and the Prophet (peace be upon him) said:")),
            .longOnly(.hadith("bukhari:3372", cite: "Sahih al-Bukhari 3372", arabic: 40...58, english: [4...50])),
            .longOnly(.ayah("2:260", words: 0...15)),
            .longOnly(.text("The scholars explain that this negates doubt from Ibrahim: had doubt been possible for him, the Prophet (peace be upon him) would have been more liable to it, and he did not doubt; Ibrahim asked to add the certainty of seeing to the certainty he already had (an-Nawawi, SharH Sahih Muslim 2/183–184, the first from al-Muzani, the second from al-Azhari). Allah addressed His Prophet (peace be upon him) with a condition he never fell into, so that those after him would learn where to take a doubt:")),
            .longOnly(.ayah("10:94")),
            .longOnly(.text("Doubts are cured by knowledge, by asking those who know, by looking at the signs (Quran 41:53), and by supplication; the Prophet (peace be upon him) taught that when the whisper reaches “who created your Lord?” one seeks refuge in Allah and stops (Sahih al-Bukhari 3276, above). A doubt examined honestly leads to certainty; a doubt fed in secret leads to the dark.")),
            .longOnly(.markdown("**If God decreed everything, how am I responsible?**")),
            .longOnly(.text("Because the decree includes your own will and your own choosing. Allah knows and has written what you will do, and nothing at all happens outside His will; but the choice is really yours, and He does not force it upon you:")),
            .longOnly(.ayah("76:3")),
            .longOnly(.ayah("81:28-29")),
            .longOnly(.ayah("18:29", words: 0...9)),
            .longOnly(.text("When the Companions asked whether they should stop working and rely on what was written, the Prophet (peace be upon him) said:")),
            .longOnly(.hadith("bukhari:4949", cite: "Sahih al-Bukhari 4949", arabic: 67...72, english: [65...92])),
            .longOnly(.text("You experience your choices as your own, you are praised and blamed for them by everyone including the atheist, and Allah’s foreknowledge no more forces them than a historian’s knowledge forces the past. He inspired the soul with its wickedness and its righteousness and made the purifying or the corrupting of it a man’s own deed, for which he answers (Quran 91:7-10), and He does not burden a soul beyond its capacity (Quran 2:286).")),
            .longOnly(.ayah("2:286", words: 0...5)),
            .longOnly(.markdown("**Does God need our worship?**")),
            .longOnly(.text("No. Worship is for our benefit, not His:")),
            .longOnly(.ayah("51:56-57")),
            .longOnly(.ayah("14:8")),
            .longOnly(.ayah("39:7", words: 0...13)),
            .longOnly(.text("In a hadith qudsi He says:")),
            .longOnly(.hadith("muslim:2577a", cite: "Sahih Muslim 2577", arabic: 101...132, english: [119...188])),
            .longOnly(.text("We are the ones in need (Quran 35:15, below). Worship is the soul finding what it was made for, as the eye was made for light.")),
            .longOnly(.markdown("**Why would a loving God punish forever?**")),
            .longOnly(.text("Allah’s mercy comes first and reaches everything:")),
            .longOnly(.ayah("6:12", words: 8...11)),
            .longOnly(.ayah("7:156", words: 12...21)),
            .longOnly(.hadith("bukhari:3194", cite: "Sahih al-Bukhari 3194, Sahih Muslim 2751", arabic: 33...47, english: [4...25])),
            .longOnly(.text("He forgives all sins for whoever turns to Him (Quran 39:53), and He is more merciful to His servants than a mother to her child (Sahih al-Bukhari 5999, Sahih Muslim 2754).")),
            .longOnly(.ayah("39:53")),
            .longOnly(.hadith("bukhari:5999", cite: "Sahih al-Bukhari 5999, Sahih Muslim 2754", arabic: 23...78, english: [0...105])),
            .longOnly(.text("No one is punished who was not reached by the truth:")),
            .longOnly(.ayah("4:165", words: 0...10)),
            .longOnly(.ayah("17:15", words: 15...20)),
            .longOnly(.text("The Fire is for the one who knew and refused, who was called for a lifetime and turned his back until death closed the door; and its people will themselves confess that a warner came to them and that they denied him (Quran 67:8-11).")),
            .longOnly(.ayah("67:8-11")),
            .longOnly(.text("Rejecting the Creator knowingly is not a small sin against a small being; it is the rejection of the Infinite, and its refusal does not expire because the one who made it dies. Even so, the Prophet (peace be upon him) said:")),
            .longOnly(.hadith("muslim:2755", cite: "Sahih Muslim 2755", arabic: 34...58, english: [0...52])),
            .longOnly(.text("The door is open until the last breath. Love that never judged would leave every oppressor unpunished and every victim unavenged; that is not love but indifference.")),
            .longOnly(.markdown("**Is agnosticism (“we cannot know”) reasonable?**")),
            .longOnly(.text("It is not the neutral ground it looks like, because it claims to have no knowledge while setting aside the knowledge every soul was given. Allah created mankind on the fiTrah (Quran 30:30) and took their testimony “Am I not your Lord?” (Quran 7:172), and the signs are in the horizons and in ourselves (Quran 41:53), all quoted above. Denial that outruns the heart is described in the Quran:")),
            .longOnly(.ayah("27:14", words: 0...5)),
            .longOnly(.text("And the messengers’ own question stands:")),
            .longOnly(.ayah("14:10", words: 3...8)),
            .longOnly(.text("Not knowing which religion is true is a reason to search, not to stop; not knowing whether there is a Maker, while standing in His creation, is not humility but refusal. The agnostic who prays in the crashing plane knows more than he admits.")),
            .figure("whoMadeAsk"),
        ]),
        ArticleSection("THE INVITATION", [
            .ayah("51:20-21"),
            .text("The atheist is asked only to be consistent: to follow the evidence for a cause to its Cause, and to listen to the voice in himself that already knows. Allah does not compel belief (Quran 10:99); He invites to it with reason, and He forgives whoever turns to Him."),
            .ayah("10:99"),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("Nothing comes from nothing, order does not write itself, and the fiTrah knows its Maker. The universe that began was begun by the One who did not, and He sent a Book to say who He is and what He asks."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .markdown("**Atheism / ilHaad (إِلحَاد)**: from laHada, to deviate or lean away; the laHd is the niche in a grave that is cut sideways, away from the straight shaft. IlHaad is thus any leaning away from the truth, and the **mulHid (مُلحِد)** in later usage is the one who denies the Creator altogether. The Quran uses the root for those who twist Allah’s names and His verses:"),
            .ayah("7:180"),
            .ayah("41:40", words: 0...7),
            .markdown("**Dahriyyah (الدَّهرِيَّة)**: from dahr, time; the ancient materialists who held that the world has no beginning and no Judge, only time that wears everything away. The Quran quoted them (Quran 45:24, above), and Ibn Hazm (may Allah have mercy on him) refuted those who say the world is eternal in the opening chapters of al-FiSal fi al-Milal. Since the pagan Arabs blamed “time” for every loss, the Prophet (peace be upon him) taught:"),
            .hadith("muslim:2246e", cite: "Sahih Muslim 2246", arabic: 23...29, english: [0...10]),
            .text("That is, what they call time is Allah’s disposal of affairs: “in My Hands are all things, and I cause the revolution of day and night” (Sahih al-Bukhari 4826)."),
            .hadith("bukhari:4826", cite: "Sahih al-Bukhari 4826", arabic: 28...43, english: [4...34]),
            .markdown("**Agnosticism**: from the Greek for “not knowing”; the claim that whether God exists cannot be known. The messengers answered it with a question of their own, “Can there be doubt about Allah, Creator of the heavens and earth?” (Quran 14:10, quoted in the questions above)."),
            .markdown("**Naturalism / materialism**: the belief that matter and its laws are all there is, that the universe caused itself or has no cause, and that mind, purpose, and morality are by-products of matter. The Quran’s three-fold question (Quran 52:35-36, quoted above) is aimed exactly here: created by nothing, self-created, or created by another?"),
            .markdown("**Scientism**: the belief that the methods of natural science are the only road to knowledge, so that whatever they cannot measure does not exist. The Quran honours knowledge and observation, and describes the limit of a knowledge that stops at the surface:"),
            .ayah("30:7"),
            .ayah("53:28"),
            .markdown("**Secularism**: the confining of religion to private belief, with life, law, and learning conducted as if there were no God. Islam knows no such division; the whole of a life is offered to its Maker:"),
            .ayah("6:162"),
            .markdown("**Humanism**: the creed that makes man the measure of all things and the source of his own values. The Quran’s diagnosis of it is a single sentence:"),
            .ayah("96:6-7"),
            .ayah("35:15"),
            .markdown("**Nihilism**: from the Latin nihil, nothing; the conclusion, drawn honestly by some atheists and resisted by others, that life has no meaning, value, or purpose. The Quran names the alternative:"),
            .ayah("23:115"),
            .markdown("**Deism**: belief in a Creator who made the world and then left it to run by itself, sending no revelation and hearing no prayer. The Quran describes a Lord who is never absent from His creation:"),
            .ayah("55:29"),
            .ayah("35:41", words: 1...15),
            .markdown("**The fiTrah (الفِطرَة)**: the innate disposition on which every human is born, which knows its Maker before any teaching (Quran 30:30; Sahih al-Bukhari 1385, both quoted above). Ibn Taymiyyah (may Allah have mercy on him) held that the affirmation of the Creator is settled in the fiTrah of every person whose nature is sound, and that proofs are needed only to remove what has been laid over it (Dar’ Ta‘aaruD al-Aql wan-Naql 8/449–450; Majmoo‘ al-Fataawa 6/73)."),
            .markdown("**The argument from creation**: whatever begins to exist has a cause other than itself; the universe began; therefore it has a Cause that did not begin. This is the argument of Surat at-Tur (Quran 52:35-36, quoted above), and Ibn Kathir (may Allah have mercy on him) notes in his tafsir that the verse is a step-by-step proof: they were not brought into being without a maker, and they did not bring themselves into being, so it is Allah who created them."),
            .markdown("**The argument from design**: order, fine-tuning, and law point to a Designer; a text points to an author, and the universe is a text without a misprint (Quran 67:3-4 and 88:17-20, both quoted above). Ibn al-Qayyim (may Allah have mercy on him) filled much of MiftaaH Daar as-Sa‘aadah with the signs of wisdom in the creatures, from the human body to the birds and the bees, as proofs of their Maker."),
            .markdown("**The argument from the fiTrah**: belief in a Creator is universal, spontaneous, and returns under pressure (Quran 29:65, quoted above); it is the atheism that must be learned and maintained."),
            .markdown("**Contingency**: everything we observe depends on something else for its existence and could have been otherwise; a chain of dependent things cannot hold itself up, and must rest on One who is independent, necessary, and self-sufficient. That is the meaning of aS-Samad in Surat al-Ikhlas, which Ibn Abbas (may Allah be pleased with him) explained as the Master to whom all creation turns in its needs (Tafsir Ibn Kathir, at Quran 112:2):"),
            .ayah("112:2"),
            .markdown("**The Quranic challenge (التَّحَدِّي)**: the Quran’s standing proof of its origin, an open challenge to produce anything like it, never met in fourteen centuries:"),
            .ayah("2:23"),
            .ayah("17:88"),
        ]),
    ]

    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                // Where the same question is argued at length (Proving Islam, 2026-09-29).
                Section(header: ArticleHeader("GO DEEPER")) {
                    ArticleDoorRow(door: .article("ProvingGodView"))
                    ArticleDoorRow(door: .provingIslam)
                }

                ArticleSourcesSection(article: "AtheismAnswerView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Answering Atheism")
        .englishArticle().selectableArticleList(article: "AtheismAnswerView")
    }
}
