import SwiftUI

/// How the riwayat differ ON THE PAGE (Abu, 2026-09-29: "mention which riwayahs have hamzas, which
/// don't, which have Madani hamzat al-wasl and which have dots as it, and other differences in
/// qiraat").
///
/// The Qiraat Explorer covers how the readings differ in WORDS. This page covers what a reader sees
/// the moment they switch the Quran tab to another riwayah: the hamzah kept, eased or dropped, the dot
/// that stands for an eased hamzah, the small ṣād against the Madani dot for hamzat al-wasl, the filled and hollow
/// dots of imalah and taqlil, the small waw of silah, and the madd sign. Every spelling below was
/// copied out of the app's own riwayah texts by a script (never retyped), and every count was taken
/// from them: the eight verified texts in Quran-Tajweed-Engine/sources/Qiraat (with Hafs from
/// Quran.json) and the twelve beta texts' v2 candidates, which is why the page says the beta counts
/// are close rather than exact.
///
/// The second half of the page (2026-11-01, Abu: "use tajweed legend and the sorting of them in
/// explaining differences for each riwayah ... put a lot more") goes through each print's COLOR CODE,
/// rule by rule in the Legend's order (`QiraahTajweedStore.ruleOrder`): the prose names the rule and
/// shows a spelling or two, again copied out of the texts by a script (the pack says which word a
/// print colors, the text says how it is written), and a `RiwayahRuleCard` under it lists every print
/// that marks the rule with its color and word count and one live example (RiwayatColorCode.swift).
struct RiwayatDifferencesView: View {
    #if os(iOS)
    /// The color-code cards' data: every print's legend, read once off the main thread. iPhone only;
    /// the packs are the Quran tab's.
    @StateObject private var colorCode = RiwayahColorCodeModel()
    #endif

    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: under the marks all twenty riwāyāt have the letters of ʿUthmān’s copies, which differ among themselves in 44 places by a letter or a small word. What changes everywhere else on the page is the marks around it: the hamzah kept, eased or dropped, a dot on the joining alif where Ḥafṣ writes a small ṣād, and dots under the letters where a vowel tilts.")
                    ArticleRootCard("riwayah")
                }

                Section(header: ArticleHeader("ONE TEXT, DIFFERENT MARKS")) {
                    ArticleParagraph(verbatim: "The Companions wrote the muṣḥaf without dots or vowel signs, and that bare skeleton, the rasm (رَسم), carries the canonical readings. In 44 places one of ʿUthmān’s copies has a letter or a small word that another does not, and each reading there follows one of them. The marks came after them: the vowel dots attributed to Abū al-Aswad ad-Duʾalī (d. 69 AH), the dots that tell one letter from another, and later the signs of al-Khalīl ibn Aḥmad (d. 170 AH) that became today’s ḥarakāt. A muṣḥaf printed for a riwāyah adds the marks its pronunciation needs, in the conventions of the lands that recite it, which is why two correct muṣḥafs can look different on the same line.")

                    ArticleStatGrid([
                        ArticleStat("20", "riwāyāt, each with its own printed muṣḥaf"),
                        ArticleStat("10", "qirāʾāt, two riwāyāt each"),
                        ArticleStat("44", "places where ʿUthmān’s copies differ by a letter or a small word"),
                    ])

                    ArticleParagraph(verbatim: "Below are the differences you will actually see when you switch the Quran tab to another riwāyah: the hamzah, the dot that stands in for it, hamzat al-waṣl, the dots under letters, the small wāw after a mīm, and the madd sign. Where the readings differ in a word or a vowel, the Qirāʾāt Explorer in The 10 Qirāʾāt walks through every place, āyah by āyah.")

                    ArticleParagraph(verbatim: "Each print also carries a color code, the legend box at the foot of its pages, and the second half of this page goes through it rule by rule, in the order the app’s Legend lists them.")

                    #if os(iOS)
                    ArticleFigureCard("pageLayers")
                    #endif
                    ArticleDoorRow(door: .article("QiraatView"))
                    #if os(iOS) && HAS_QURAN
                    QiraatBareLettersDoorRow()
                    #endif
                }

                Section(header: ArticleHeader("THE HAMZAH: PRONOUNCED, EASED, OR DROPPED")) {
                    ArticleParagraph(verbatim: "The hamzah, the catch in the throat written ء, is where the readings differ most often. Arabic itself was divided on it: the people of the Ḥijāz tended to soften it and the tribes of Najd to pronounce it fully. The canonical readings preserve both, each applying its own rule every time it meets one.")

                    RiwayahSpellingCard(title: "Quran 2:3 (2:2 outside the Kufan count): “they believe”", [
                        RiwayahSpelling("Ḥafṣ, Shuʿbah, Qālūn, ad-Dūrī, al-Bazzī, Qunbul", arabic: "يُؤۡمِنُونَ", note: "The hamzah pronounced: yuʾminūn"),
                        RiwayahSpelling("Warsh, as-Sūsī, Ibn Wardān, Ibn Jammāz", arabic: "يُومِنُونَ", note: "The quiet hamzah becomes the long vowel before it: yūminūn"),
                    ])

                    ArticleCallout("**Ḥafṣ, Shuʿbah, Ibn Dhakwān, Rawḥ, Isḥāq, Idrīs, Abū al-Ḥārith, and ad-Dūrī from al-Kisāʾī.** Ḥamzah’s two narrators, **Khalaf and Khallād**, belong here too while they read on, but they ease the hamzah when they stop on a word that has one, a chapter of the science in itself.",
                                   title: "Pronounce it almost everywhere", systemImage: "circle.fill")
                    ArticleParagraph(verbatim: "That is why a recording of Khalaf from Ḥamzah can sound as if it had no hamzahs. A reciter stops at the end of every āyah, and there Ḥamzah eases the hamzah of the last word: you hear al-mūminūn. The page writes how he reads on, al-muʾminūn (ash-Shāṭibiyyah, line 235; an-Nashr 1/352). Hishām does the same with a hamzah at the very end of a word, and it is transmitted from him in full as well.")
                    #if os(iOS) && HAS_QURAN
                    HamzahStopFigure()
                        .padding(.vertical, 4)
                    QiraatHamzahDoorRow()
                    #endif

                    ArticleCallout("**Qālūn, ad-Dūrī, as-Sūsī, al-Bazzī, Qunbul, Ruways, Ibn Wardān and Ibn Jammāz**, and **Hishām** in one of his two ways, soften the second of two hamzahs that meet in one word (tas-hīl); **Warsh** softens it or turns it into a long vowel. Qālūn, ad-Dūrī, as-Sūsī, Ibn Wardān, Ibn Jammāz and Hishām also put a short alif between the two (idkhāl).",
                                   title: "Ease the second of two", systemImage: "circle.lefthalf.filled")

                    ArticleCallout("**Warsh, as-Sūsī, Ibn Wardān and Ibn Jammāz** turn a hamzah that carries a sukūn into the long vowel before it (ibdāl), in most words, so يُؤۡمِنُونَ is read yūminūn. Warsh goes furthest: he also moves a hamzah’s vowel onto a quiet letter before it and drops the hamzah (naql).",
                                   title: "Soften the quiet hamzah", systemImage: "circle")

                    RiwayahSpellingCard(title: "Quran 2:6 (2:5 outside the Kufan count): “whether you warn them”", [
                        RiwayahSpelling("Ḥafṣ, Shuʿbah", arabic: "ءَأَنذَرۡتَهُمۡ", note: "Both hamzahs pronounced"),
                        RiwayahSpelling("Qālūn, ad-Dūrī, as-Sūsī", arabic: "ءَٰا۬نذَرۡتَهُمۡ", note: "The second eased, with a short alif between the two; the dot on the second alif is the eased hamzah"),
                        RiwayahSpelling("al-Bazzī, Qunbul", arabic: "ءَا۬نذَرۡتَهُمُۥ", note: "The second eased, with no alif between; the small wāw is Ibn Kathīr’s ṣilah"),
                        RiwayahSpelling("Warsh", arabic: "ءَآنذَرۡتَهُمُۥٓ", note: "The second made a long vowel; the mīm is joined to the hamzah that follows it"),
                    ])

                    RiwayahSpellingCard(title: "Quran 23:1: “successful indeed”", [
                        RiwayahSpelling("Ḥafṣ and most readings", arabic: "قَدۡ أَفۡلَحَ", note: "qad aflaḥa"),
                        RiwayahSpelling("Warsh", arabic: "قَدَ اَفۡلَحَ", note: "The hamzah’s vowel moves onto the dāl and the hamzah drops (naql): qadaflaḥa"),
                    ])

                    ArticleParagraph(verbatim: "How many hamzah signs each text carries (every ء, أ, إ, ؤ, ئ and seated hamzah):")

                    ArticleStatGrid([
                        ArticleStat("19,170", "Ḥafṣ"),
                        ArticleStat("19,043", "Qālūn"),
                        ArticleStat("17,869", "as-Sūsī"),
                        ArticleStat("14,546", "Warsh"),
                    ])

                    ArticleParagraph(verbatim: "Qālūn sits within 127 of Ḥafṣ. As-Sūsī writes about 1,300 fewer, Ibn Wardān and Ibn Jammāz, who share Abū Jaʿfar’s rule, about 1,500 fewer, and Warsh about 4,600 fewer, the most of any riwāyah.")
                    #if os(iOS)
                    ArticleFigureCard("hamzahFour")
                    #endif
                }

                Section(header: ArticleHeader("WHERE A DOT STANDS FOR THE HAMZAH")) {
                    ArticleParagraph(verbatim: "An eased hamzah is pronounced between a hamzah and the long vowel it leans towards, and the muṣḥafs of the readings that ease it do not draw a hamzah there at all: a small dot takes its place. That is the dot on the second alif in Qālūn’s, ad-Dūrī’s and as-Sūsī’s spelling of 2:6 above, and in al-Bazzī’s.")

                    ArticleParagraph(verbatim: "Ḥafṣ eases a hamzah only once in the whole Quran, and his muṣḥaf marks it the same way:")

                    RiwayahSpellingCard(title: "Quran 41:44: “a foreign one?”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "ءَا۬عۡجَمِيّٞ", note: "The second hamzah eased, drawn as a dot"),
                    ])
                }

                Section(header: ArticleHeader("HAMZAT AL-WAṢL: THE ṢĀD OR THE DOT")) {
                    ArticleParagraph(verbatim: "Hamzat al-waṣl is the alif that is sounded only when you begin with it and passes silently when you join, like the “al-” of ٱلۡحَمۡدُ. The muṣḥafs write it in two ways.")

                    RiwayahSpellingCard(title: "Quran 1:2 (1:1 in the Madinan and Basran counts): “all praise”", [
                        RiwayahSpelling("Ḥafṣ, Shuʿbah, al-Bazzī, Qunbul, Hishām, Ibn Dhakwān, Ḥamzah, al-Kisāʾī, Khalaf al-ʿĀshir", arabic: "ٱلۡحَمۡدُ", note: "The sign of joining: a small head of the letter ṣād over the alif"),
                        RiwayahSpelling("Qālūn, Warsh, Ibn Wardān, Ibn Jammāz, ad-Dūrī, as-Sūsī, Ruways, Rawḥ", arabic: "اِ۬لۡحَمۡدُ", note: "A dot on the alif, set where the vowel of the join falls: the Madanī hamzat al-waṣl"),
                    ])

                    ArticleParagraph(verbatim: "In the second way the dot’s position carries the vowel that the joining takes from the word before: over the alif after a fatḥah, under it after a kasrah, and beside it after a ḍammah. Each Madanī and Baṣrī text in this app carries about ten thousand of these dots; Ḥafṣ’s carries 13,483 alifs with the small ṣād.")

                    RiwayahSpellingCard(title: "The dot follows the vowel before it (Qālūn)", [
                        RiwayahSpelling("After a fatḥah, 1:7", arabic: "صِرَٰطَ اَ۬لذِينَ", note: "The dot over the alif"),
                        RiwayahSpelling("After a kasrah, 1:7", arabic: "غَيۡرِ اِ۬لۡمَغۡضُوبِ", note: "The dot under the alif"),
                        RiwayahSpelling("After a ḍammah, 2:5", arabic: "هُمُ اُ۬لۡمُفۡلِحُونَ", note: "The dot beside the alif"),
                    ])

                    ArticleParagraph(verbatim: "The small ṣād is the sign of the eastern system of marks that most printed muṣḥafs follow today. The dot belongs to the dot-based way of marking kept for centuries in the muṣḥafs of North and West Africa and of the Sudan, the lands where Warsh, Qālūn and ad-Dūrī are recited.")
                }

                Section(header: ArticleHeader("DOTS UNDER THE LETTERS: IMĀLAH AND TAQLĪL")) {
                    ArticleParagraph(verbatim: "Imālah tilts a fatḥah towards a kasrah, so that the long a of مُوسَىٰ leans towards an e. The muṣḥafs show it with a mark under the letter where the fatḥah would be: a filled dot for the full tilt (imālah kubrā, the great tilt) and a hollow ring for the half tilt between the two (taqlīl, also called bayna bayn).")

                    RiwayahSpellingCard(title: "Quran 2:7 (2:6 outside the Kufan count): “their sight”", [
                        RiwayahSpelling("Ḥafṣ and most readings", arabic: "أَبۡصَٰرِهِمۡ", note: "No tilt: abṣārihim"),
                        RiwayahSpelling("Warsh", arabic: "أَبۡصٰ۪رِهِمۡ", note: "A hollow ring under the ṣād: the half tilt"),
                        RiwayahSpelling("ad-Dūrī, as-Sūsī", arabic: "أَبۡصٰٜرِهِمۡ", note: "A filled dot: the full tilt, abṣērihim"),
                    ])

                    RiwayahSpellingCard(title: "Quran 20:9: “has there come to you the story of Mūsā?”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "أَتَىٰكَ حَدِيثُ مُوسَىٰٓ", note: "atāka … mūsā"),
                        RiwayahSpelling("Khalaf from Ḥamzah", arabic: "أَتٜىٰكَ حَدِيثُ مُوسٜىٰٓ", note: "Both tilted fully: atēka … mūsē"),
                    ])

                    RiwayahSpellingCard(title: "Quran 8:17: “Allah threw”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "رَمَىٰ", note: "ramā"),
                        RiwayahSpelling("Shuʿbah", arabic: "رَمٜىٰ", note: "A filled dot: one of Shuʿbah’s 79 imālahs"),
                        RiwayahSpelling("Warsh", arabic: "رَم۪ىٰ", note: "A hollow ring: taqlīl"),
                    ])

                    ArticleParagraph(verbatim: "The readings of Kūfah tilt the most. Ḥamzah, al-Kisāʾī and Khalaf al-ʿĀshir tilt nearly every word that ends in ى, and Ḥamzah and Ibn Dhakwān the alif of جَاءَ, شَاءَ and زَادَ; Shuʿbah, Hishām and Rawḥ tilt a handful of words, among them letters at the head of a sūrah; Ruways tilts one word wherever it comes.")

                    RiwayahSpellingCard(title: "Quran 2:10 (2:9 outside the Kufan count): “so Allah increased them”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "فَزَادَهُمُ", note: "zādahum"),
                        RiwayahSpelling("Ibn Dhakwān, Khalaf, Khallād", arabic: "فَزٜادَهُمُ", note: "The alif after the zāy tilted: zēdahum"),
                    ])

                    RiwayahSpellingCard(title: "Quran 10:1: “Alif, Lām, Rā”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "الٓرۚ", note: "alif lām rā"),
                        RiwayahSpelling("Shuʿbah, Hishām", arabic: "الٓرٜۚ", note: "The rā tilted, alif lām rē, at the head of every sūrah that opens with these letters"),
                    ])

                    RiwayahSpellingCard(title: "Quran 36:1: “Yā Sīn”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "يسٓ", note: "yā sīn"),
                        RiwayahSpelling("Rawḥ", arabic: "يٜسٓ", note: "The yā tilted, yē sīn: one of the three tilts in Rawḥ’s text"),
                    ])

                    RiwayahSpellingCard(title: "Quran 2:98 (2:97 outside the Kufan count): “to the disbelievers”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "لِّلۡكَٰفِرِينَ", note: "li-l-kāfirīn"),
                        RiwayahSpelling("Ruways, ad-Dūrī, as-Sūsī, ad-Dūrī from al-Kisāʾī", arabic: "لِّلۡكٰٜفِرِينَ", note: "The alif of kāfirīn tilted, kēfirīn, wherever the word comes in the plural"),
                    ])

                    ArticleParagraph(verbatim: "Ḥafṣ tilts a vowel once in the whole Quran, in مَجۡر۪ىٰهَا (11:41). The other readings run from a handful of tilts to nearly two thousand:")

                    RiwayahBarChart(title: "Imālah and taqlīl marks in each text", [
                        RiwayahBar("ad-Dūrī (al-Kisāʾī)", filled: 1956, hollow: 0, beta: true),
                        RiwayahBar("Khalaf", filled: 1922, hollow: 0, beta: true),
                        RiwayahBar("Khallād", filled: 1911, hollow: 0, beta: true),
                        RiwayahBar("Warsh", filled: 0, hollow: 1877),
                        RiwayahBar("Idrīs", filled: 1871, hollow: 0, beta: true),
                        RiwayahBar("Isḥāq", filled: 1871, hollow: 0, beta: true),
                        RiwayahBar("Abū al-Ḥārith", filled: 1608, hollow: 0, beta: true),
                        RiwayahBar("ad-Dūrī (Abū ʿAmr)", filled: 748, hollow: 626),
                        RiwayahBar("as-Sūsī", filled: 620, hollow: 593),
                        RiwayahBar("Ibn Dhakwān", filled: 374, hollow: 0, beta: true),
                        RiwayahBar("Ruways", filled: 92, hollow: 0, beta: true),
                        RiwayahBar("Shuʿbah", filled: 79, hollow: 0),
                        RiwayahBar("Qunbul", filled: 0, hollow: 15),
                        RiwayahBar("al-Bazzī", filled: 0, hollow: 15),
                        RiwayahBar("Hishām", filled: 13, hollow: 0, beta: true),
                        RiwayahBar("Ibn Jammāz", filled: 4, hollow: 0, beta: true),
                        RiwayahBar("Ibn Wardān", filled: 4, hollow: 0, beta: true),
                        RiwayahBar("Qālūn", filled: 1, hollow: 3),
                        RiwayahBar("Rawḥ", filled: 3, hollow: 0, beta: true),
                        RiwayahBar("Ḥafṣ", filled: 1, hollow: 0),
                    ])

                    ArticleParagraph(verbatim: "The prints color the tilt too. Every print but Warsh’s captions it “imālah” and colors the full tilt; Warsh’s, whose tilt is the half tilt, captions its color “taqlīl”. The two cards below list each.")
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "imalah")
                    RiwayahRuleCard(model: colorCode, key: "taqlil")
                    #endif
                }

                Section(header: ArticleHeader("THE SMALL WĀW AFTER A MĪM: ṢILAH")) {
                    ArticleParagraph(verbatim: "Ibn Kathīr’s and Abū Jaʿfar’s readings join the mīm of the plural (-hum, -kum) to a long ū whenever a letter follows it, and their muṣḥafs write that with a small wāw:")

                    RiwayahSpellingCard(title: "Quran 1:7: “on them”", [
                        RiwayahSpelling("Ḥafṣ and most readings", arabic: "عَلَيۡهِمۡ", note: "ʿalayhim"),
                        RiwayahSpelling("al-Bazzī, Qunbul, Ibn Wardān, Ibn Jammāz", arabic: "عَلَيۡهِمُۥ", note: "ʿalayhimū: the mīm joined to a long ū"),
                        RiwayahSpelling("Ḥamzah, Yaʿqūb", arabic: "عَلَيۡهُمۡ", note: "ʿalayhum: the hāʾ read with a ḍammah"),
                    ])

                    ArticleParagraph(verbatim: "Warsh joins the mīm only when a hamzah follows, as in his spelling of 2:6 above. Qālūn may join it or not, both being transmitted from him, and his printed muṣḥaf writes it without the wāw. In the app’s texts the small wāw appears 8,037 times in al-Bazzī’s, 7,493 in Ibn Wardān’s, 2,142 in Warsh’s, and about 1,250 times in every other, where it marks mostly the joined pronoun of بِهِۦ that all the readings share.")

                    ArticleParagraph(verbatim: "The five prints that join the mīm color it as well, under the caption ṣilat mīm al-jamʿ:")
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "silah_meem")
                    #endif
                }

                Section(header: ArticleHeader("THE MADD SIGN")) {
                    ArticleParagraph(verbatim: "A long vowel before a hamzah is stretched. When the long vowel ends one word and the hamzah begins the next (al-madd al-munfaṣil), the readings divide: some stretch it and some keep it short (qaṣr), and the printed muṣḥafs show which by drawing the madd sign, the wavy line over the long vowel of بِمَآ, or leaving it out.")

                    RiwayahSpellingCard(title: "Quran 2:4 (2:3 outside the Kufan count): “in what was revealed”", [
                        RiwayahSpelling("Ḥafṣ, Warsh", arabic: "بِمَآ أُنزِلَ", note: "Stretched, with the madd sign"),
                        RiwayahSpelling("Qālūn, al-Bazzī, as-Sūsī", arabic: "بِمَا أُنزِلَ", note: "Kept short: no madd sign"),
                    ])

                    ArticleStatGrid([
                        ArticleStat("5,652", "madd signs in Ḥafṣ’s text"),
                        ArticleStat("6,335", "in Warsh’s, who stretches more"),
                        ArticleStat("2,424", "in Qālūn’s"),
                        ArticleStat("2,340", "in as-Sūsī’s"),
                    ])

                    ArticleCallout("**Stretch it:** Ḥafṣ, Shuʿbah, Warsh, Hishām, Ibn Dhakwān, the narrators of Ḥamzah and al-Kisāʾī, Isḥāq and Idrīs, and ad-Dūrī as his muṣḥaf prints it. **Keep it short:** Qālūn as his muṣḥaf prints it, al-Bazzī, Qunbul, as-Sūsī, Ibn Wardān, Ibn Jammāz, Ruways and Rawḥ. Qālūn and ad-Dūrī each have both lengths transmitted from them.",
                                   title: "Long or short", systemImage: "arrow.left.and.right")
                }

                Section(header: ArticleHeader("OTHER THINGS YOU WILL NOTICE")) {
                    RiwayahSpellingCard(title: "Quran 1:4 (1:3 in the Madinan and Basran counts): “Master of the Day of Judgment”", [
                        RiwayahSpelling("Ḥafṣ, al-Kisāʾī, Yaʿqūb, Khalaf al-ʿĀshir", arabic: "مَٰلِكِ", note: "Māliki: the Owner"),
                        RiwayahSpelling("Qālūn, Warsh and the others", arabic: "مَلِكِ", note: "Mālikī: the King"),
                    ])

                    ArticleParagraph(verbatim: "Āyah numbers shift too, because each riwāyah’s muṣḥaf follows one of the schools of counting āyahs. The words are the same; only where an āyah ends differs. Ḥafṣ’s muṣḥaf follows the Kufan count of 6,236 āyahs, Warsh’s and Qālūn’s the later Madinan count of 6,214, al-Bazzī’s and Qunbul’s the Makkan count of 6,220, and Hishām’s and Ibn Dhakwān’s the Syrian count of 6,226. The names follow ad-Dānī, for whom the later Madinan count is 6,214 and the earlier 6,217; some books give the two names the other way round.")
                    ArticleTableCard("The count each muṣḥaf follows", columns: ["The muṣḥaf of", "Count", "Āyahs"], rows: [
                        ["Ḥafṣ", "Kufan", "6,236"],
                        ["Warsh, Qālūn", "Later Madinan", "6,214"],
                        ["al-Bazzī, Qunbul", "Makkan", "6,220"],
                        ["Hishām, Ibn Dhakwān", "Syrian", "6,226"],
                    ], note: "The words are the same; only where an āyah ends differs.")
                }

                Section(header: ArticleHeader("THE COLORS OF A RIWĀYAH’S MUṢḤAF")) {
                    ArticleParagraph(verbatim: "Open the Quran tab in any riwāyah but Ḥafṣ with tajwīd colors on, and the page is colored the way that riwāyah’s printed muṣḥaf colors it. Each of the nineteen prints carries a legend box at the foot of its pages: a color for the word or letter that differs from Ḥafṣ, one for a letter merged into the next, one for a tilted vowel, and so on, up to the eight colors of Warsh’s. The Legend button in the reader reproduces each print’s box, and the sections below take the rules in the Legend’s order, grouped by what the ear hears: what differs from Ḥafṣ; the tilted vowel (imālah and taqlīl, above); the lengthenings, Warsh’s two madds; the joins, where a pronoun takes a long vowel (the small wāw after a mīm, above, and the pronoun hā); the letters sounded differently, merged, doubled, hummed or blended; Warsh’s thin rā and thick lām; and last the pauses and the beginnings.")

                    ArticleParagraph(verbatim: "Under each rule is every print that marks it, with its own color and the number of words it colors, and an example from the print that colors the most: one āyah of that riwāyah’s text with the rule alone lit. Ḥafṣ’s muṣḥaf is the exception. It prints no khilāf, since Ḥafṣ is the reading the others are measured against, and the app colors it by the ordinary tajwīd code on the Legend’s first page.")
                    ArticleVersus(ArticleVersus.Side("Ḥafṣ’s muṣḥaf", caption: "Prints **no khilāf**, since Ḥafṣ is the reading the others are measured against. The app colors it by the ordinary tajwīd code."),
                                  ArticleVersus.Side("The nineteen prints", caption: "Each carries its **own legend box**, up to the eight colors of Warsh’s, and the page is colored the way that print colors it."), quranic: false)
                }

                Section(header: ArticleHeader("WHAT DIFFERS FROM ḤAFṢ: THE MAGENTA")) {
                    ArticleParagraph(verbatim: "Every print begins its legend with the same color, a magenta for what is read differently from Ḥafṣ. Sixteen prints caption it “the letter differing from Ḥafṣ” and color only the letters that change; ad-Dūrī’s, Khalaf’s and Khallād’s caption it “the word differing from Ḥafṣ” and wash the whole word. It is one color marking one thing, and the Legend’s comparison folds the two captions into one rule.")

                    ArticleParagraph(verbatim: "What it marks is everything the Qirāʾāt Explorer walks through: another word form, a letter added or dropped, a different vowel, a hamzah kept, eased or moved. The count under each riwāyah is the number of words its print colors this way, a fair measure of how far a riwāyah’s page stands from Ḥafṣ’s: Warsh’s print colors over seven thousand words, Shuʿbah’s a few hundred.")

                    RiwayahSpellingCard(title: "Quran 2:45 (2:44 outside the Kufan count): “it is hard, except”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "لَكَبِيرَةٌ إِلَّا", note: "lakabīratun illā: the hamzah of illā pronounced"),
                        RiwayahSpelling("Warsh", arabic: "لَكَبِيرَةٌ اِلَّا", note: "Naql: the hamzah drops and its kasrah moves onto the nūn of the tanwīn, lakabīratun-illā; the print colors the alif that is left"),
                    ])

                    RiwayahSpellingCard(title: "Quran 6:85 (6:86 in the Basran count): “and Zakariyyā”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "وَزَكَرِيَّا", note: "Zakariyyā"),
                        RiwayahSpelling("ad-Dūrī", arabic: "وَزَكَرِيَّآءَ", note: "Zakariyyāʾ, with a hamzah at the end, as most of the readings have the name; the whole word is colored"),
                    ])

                    RiwayahSpellingCard(title: "Quran 3:150: “and He is the best of helpers”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "وَهُوَ", note: "wa-huwa"),
                        RiwayahSpelling("ad-Dūrī", arabic: "وَهۡوَ", note: "wa-hwa: the hā rests after the wāw, as Qālūn, Abū ʿAmr and al-Kisāʾī read it"),
                    ])
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "khilaf_harf")
                    #endif
                }

                Section(header: ArticleHeader("WARSH’S TWO MADDS")) {
                    ArticleParagraph(verbatim: "Warsh’s print is the most colored of the twenty, and four of its eight colors are his alone: the two lengthenings here, and the thin rā and thick lām further down. Madd al-badal is the long vowel after a hamzah, ءَامَنُواْ, ءَالَ, بِـَٔايَٰتِنَآ: every reading gives it two counts, and Warsh has three lengths transmitted from him, two, four and six. Madd al-līn is the soft wāw or yā before a hamzah in the same word, بِشَيۡءٖ, شَيۡءٞ: Warsh stretches it to four or six counts where the others read it short. Neither changes a letter on the page, so the color is the only sign of them, as the examples show.")
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "madd_badal")
                    RiwayahRuleCard(model: colorCode, key: "madd_leen")
                    #endif
                    #if os(iOS)
                    ArticleFigureCard("warshLengths")
                    #endif
                }

                Section(header: ArticleHeader("THE PRONOUN HĀʾ")) {
                    ArticleParagraph(verbatim: "The pronoun hā, the -hu or -hi of “him” and “his” at the end of a word, is joined to a long vowel by every reading when it stands between two vowels: بِهِۦ is bihī, لَهُۥ is lahū. Ibn Kathīr’s reading, through al-Bazzī and Qunbul, joins it after a resting letter as well: عَلَيۡهِۦ is ʿalayhī, فِيهِۦ is fīhī. Ḥafṣ does this once, in fīhī muhānā (25:69); Ibn Kathīr does it throughout, and his two prints color the hā with the small letter that lengthens it.")

                    RiwayahSpellingCard(title: "Quran 2:46 (2:45 in the Makkan count): “to Him they will return”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "إِلَيۡهِ رَٰجِعُونَ", note: "ilayhi rājiʿūn"),
                        RiwayahSpelling("al-Bazzī, Qunbul", arabic: "إِلَيۡهِۦ رَٰجِعُونَ", note: "The hā joined to a long ī, written with a small yā: ilayhī rājiʿūn"),
                    ])
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "ha_dhamir")
                    #endif
                }

                Section(header: ArticleHeader("IDGHĀM: ONE LETTER MERGED INTO THE NEXT")) {
                    ArticleParagraph(verbatim: "Idghām (إِدغَام) is the merging of one letter into the letter after it, so that the two are pronounced as a single doubled letter. Every reading merges a resting nūn or a tanwīn into the letters that take it, and the dhāl of إِذۡ, the dāl of قَدۡ, the tā of a feminine verb and the lām of هَلۡ and بَلۡ into certain letters after them; what differs is the list. Abū ʿAmr, Hishām, Ḥamzah, al-Kisāʾī and Khalaf al-ʿĀshir each carry more of these small mergings (al-idghām aṣ-ṣaghīr) than Ḥafṣ, and the prints differ in how much of the ordinary merging they color at all, which is why the counts below range from a few dozen words to thousands.")

                    ArticleParagraph(verbatim: "The merging that marks a riwāyah on sight is the great merging (al-idghām al-kabīr) of Abū ʿAmr’s reading, carried furthest by as-Sūsī: a letter with a vowel at the end of one word is merged into the same or a close letter beginning the next. His print writes the first letter bare and the second with a shaddah, and colors both.")

                    RiwayahSpellingCard(title: "Quran 2:2 (2:1 outside the Kufan count): “in it is guidance”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "فِيهِ هُدٗى", note: "fīhi hudā"),
                        RiwayahSpelling("as-Sūsī", arabic: "فِيه هُّدٗى", note: "The hā merged into the hā after it: fīh-hudā"),
                    ])

                    RiwayahSpellingCard(title: "Quran 2:11 (2:10 outside the Kufan count): “when it is said to them”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "قِيلَ لَهُمۡ", note: "qīla lahum: two words, each lām its own"),
                        RiwayahSpelling("as-Sūsī", arabic: "قِيل لَّهُمۡ", note: "The lām of qīla merged into the lām of lahum: qīl-lahum"),
                    ])

                    RiwayahSpellingCard(title: "Quran 2:21 (2:20 outside the Kufan count): “who created you”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "خَلَقَكُمۡ", note: "khalaqakum"),
                        RiwayahSpelling("as-Sūsī", arabic: "خَلَقكُّمۡ", note: "The qāf merged into the kāf: khalak-kum"),
                    ])
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "idgham")
                    #endif
                }

                Section(header: ArticleHeader("AL-BAZZĪ’S DOUBLED TĀʾ")) {
                    ArticleParagraph(verbatim: "Al-Bazzī, from Ibn Kathīr, doubles the tā that begins a present-tense verb in thirty-one places when the word before it is joined to it: وَلَآ تَّيَمَّمُواْ, وَلَآ تَّفَرَّقُواْ, فَإِذَا هِيَ تَّلَقَّفُ. The doubling only happens in joining, so his print colors the particle before the verb together with it; a reciter who stops before the tā reads it single. Where a long vowel comes before the doubled tā, as in وَلَآ, the print adds the madd sign, because the vowel is now stretched before a doubled letter.")

                    RiwayahSpellingCard(title: "Quran 2:267 (2:266 in the Makkan count): “do not aim at the bad”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "وَلَا تَيَمَّمُواْ", note: "wa-lā tayammamū"),
                        RiwayahSpelling("al-Bazzī", arabic: "وَلَآ تَّيَمَّمُواْ", note: "The tā doubled onto the word before, wa-lāt-tayammamū, with the madd sign over لَآ"),
                    ])

                    RiwayahSpellingCard(title: "Quran 3:103: “and do not become divided”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "وَلَا تَفَرَّقُواْۚ", note: "wa-lā tafarraqū"),
                        RiwayahSpelling("al-Bazzī", arabic: "وَلَآ تَّفَرَّقُواْۚ", note: "wa-lāt-tafarraqū"),
                    ])
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "tashdid_ta")
                    #endif
                }

                Section(header: ArticleHeader("ABŪ JAʿFAR’S GHUNNAH")) {
                    ArticleParagraph(verbatim: "Two colors belong to Abū Jaʿfar’s prints alone, and this is the first. A nūn or a tanwīn before خ or غ is pronounced clearly (iẓhār) by every other reading; Abū Jaʿfar hides it in a nasal hum (ikhfāʾ with ghunnah), as every reading does before ت or ك. His prints leave the sukūn off the nūn and color the two words.")

                    RiwayahSpellingCard(title: "Quran 3:115: “of good”", [
                        RiwayahSpelling("Ḥafṣ", arabic: "مِنۡ خَيۡرٖ", note: "A sukūn on the nūn: pronounced clearly, min khayr"),
                        RiwayahSpelling("Ibn Wardān, Ibn Jammāz", arabic: "مِن خَيۡرٖ", note: "No sukūn: the nūn hums into the khā"),
                    ])
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "ghunnah_kha_ghayn")
                    #endif
                }

                Section(header: ArticleHeader("ISHMĀM: A ṢĀD WITH A SHADE OF ZĀY")) {
                    ArticleParagraph(verbatim: "Ishmām (إِشمَام) here is a ṣād pronounced with a trace of the sound of zāy in it. Where a resting ṣād comes before a dāl, in أَصۡدَقُ, يَصۡدِفُونَ, وَتَصۡدِيَةٗ, تَصۡدِيقَ, فَٱصۡدَعۡ, قَصۡدُ, يُصۡدِرَ and يَصۡدُرُ, Ḥamzah, al-Kisāʾī, Khalaf al-ʿĀshir and Ruways give the ṣād that shade, and their prints color it: twelve words in each. Khalaf from Ḥamzah does the same to the ṣād of ٱلصِّرَٰطَ wherever it comes, in al-Fātiḥah and beyond, which lifts his count to fifty-nine; Khallād does so in al-Fātiḥah, in one of two ways transmitted from him.")

                    ArticleParagraph(verbatim: "The same word shows the other way a ṣād can go. Qunbul, from Ibn Kathīr, reads it with a plain sīn, and his print writes a small sīn over the letter to say so:")

                    RiwayahSpellingCard(title: "Quran 1:6: “the path”", [
                        RiwayahSpelling("Ḥafṣ and most readings", arabic: "ٱلصِّرَٰطَ", note: "ṣirāṭ, with a ṣād"),
                        RiwayahSpelling("Qunbul", arabic: "ٱلصِّۜرَٰطَ", note: "A small sīn over the ṣād: Qunbul reads it sirāṭ, with an s"),
                        RiwayahSpelling("Khalaf from Ḥamzah", arabic: "ٱلصِّرَٰطَ", note: "Written as Ḥafṣ writes it; the print colors the ṣād for its shade of zāy"),
                    ])
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "ishmam_sad")
                    #endif
                    #if os(iOS)
                    ArticleFigureCard("pathThreeWays")
                    #endif
                }

                Section(header: ArticleHeader("WARSH’S THIN RĀʾ AND THICK LĀM")) {
                    ArticleParagraph(verbatim: "The other two colors of Warsh’s own change how a letter is weighed. A rā with a fatḥah or a ḍammah after a kasrah, or after a resting yā, is read thin (tarqīq) by Warsh where Ḥafṣ reads it full: لَكَبِيرَةٌ, بَشِيرٗا وَنَذِيرٗا, خَيۡرُ. A lām with a fatḥah after ص, ط or ظ is read thick (taghlīẓ): اَ۬لصَّلَوٰةَ, صَلَوَٰتٞ, with the weight the lām of Allāh has. Neither changes a letter on the page either, so here too the color is the only sign.")
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "raa_muraqqaqah")
                    RiwayahRuleCard(model: colorCode, key: "lam_mughallazah")
                    #endif
                }

                Section(header: ArticleHeader("SAKT: THE BREATHLESS PAUSE")) {
                    ArticleParagraph(verbatim: "Sakt (سَكت) is a short pause on a resting letter without taking a breath, and then reading on. Ḥafṣ has it in four places, each marked in his muṣḥaf with a small sīn over the word:")

                    RiwayahSpellingCard(title: "Ḥafṣ’s four pauses", [
                        RiwayahSpelling("Quran 18:1", arabic: "عِوَجَاۜ", note: "ʿiwajā, a pause, then qayyiman at the head of 18:2"),
                        RiwayahSpelling("Quran 36:52", arabic: "مَّرۡقَدِنَاۜۗ", note: "marqadinā, a pause, then hādhā"),
                        RiwayahSpelling("Quran 75:27", arabic: "مَنۡۜ رَاقٖ", note: "man, a pause, then rāq: without it the nūn would merge into the rā"),
                        RiwayahSpelling("Quran 83:14", arabic: "بَلۡۜ رَانَ", note: "bal, a pause, then rāna"),
                    ])

                    ArticleParagraph(verbatim: "Ḥamzah’s reading makes a rule of it. Khalaf pauses on the lām of the article before a hamzah (ٱلۡأَرۡضِ), on شَيۡء, and on any resting letter that ends a word before a hamzah beginning the next, وَإِنَّهَا لَكَبِيرَةٌ إِلَّا; Khallād pauses on the article and on شَيۡء. Their prints color every such place, which is why Khalaf’s count runs into the thousands and Khallād’s is a third of it.")

                    ArticleParagraph(verbatim: "Abū Jaʿfar’s reading pauses between the opening letters of a sūrah: الٓمٓ is alif, a stop, lām, a stop, mīm, and the prints of Ibn Wardān and Ibn Jammāz color those letters at the head of every sūrah that opens with them. None of these pauses is written into the text as Ḥafṣ’s four are; the color is the only mark.")
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "sakt")
                    #endif
                }

                Section(header: ArticleHeader("BEGINNING ON A WAṢL HAMZAH")) {
                    ArticleParagraph(verbatim: "The second of Abū Jaʿfar’s two colors is for the reciter who begins at a word that opens with a waṣl hamzah followed by a resting hamzah, ٱئۡتِنَا, ٱؤۡتُمِنَ. Joined to the word before, the waṣl hamzah is silent and the second hamzah is pronounced. Begun on, the waṣl hamzah takes a vowel and, in every reading, the hamzah after it softens into the long vowel of that vowel: ٱئۡتِنَا is begun ītinā. Abū Jaʿfar’s prints are the ones that write this down, with a dot on the alif at the height of the vowel and the second hamzah drawn as the letter it becomes, in the sixteen places where it happens.")
                    #if os(iOS)
                    RiwayahRuleCard(model: colorCode, key: "ibtida_wasl")
                    #endif
                }

                Section(header: ArticleHeader("EVERY RIWĀYAH AT A GLANCE")) {
                    ArticleParagraph(verbatim: "The twenty, in the classical order of their imāms, each with six words as its own text spells them: the hamzah in يُؤۡمِنُونَ at 2:3, two hamzahs together in ءَأَنذَرۡتَهُمۡ at 2:6, hamzat al-waṣl in ٱلۡحَمۡدُ at 1:2, the tilt in مُوسَىٰ at 2:54, ṣilah in عَلَيۡهِمۡ at 1:7, and the madd in بِمَآ أُنزِلَ at 2:4, numbered as Ḥafṣ counts them. A word in color is written differently from Ḥafṣ. Tap a riwāyah to read about its narrator.")

                    RiwayahTraitsTable()
                }

                Section(header: ArticleHeader("EACH MUṢḤAF’S COLOR CODE")) {
                    ArticleParagraph(verbatim: "The nineteen prints, in the classical order of their imāms, each with the rules its legend box carries, in the app’s order, and the number of words it colors with each. A print marks only the rules its reading has: Qālūn’s box has two colors, Warsh’s eight. Tap a riwāyah to read about its narrator; the Legend button in the reader shows the same box, with the colors live on the page, whenever that riwāyah is open.")
                    #if os(iOS) && HAS_QURAN
                    QiraatWindowsBlock()
                    #endif
                    #if os(iOS)
                    RiwayahColorCodeCards(model: colorCode)
                    #else
                    ArticleParagraph(verbatim: "Open this page on the iPhone to see every print’s color code.")
                    #endif
                }

                Section(header: ArticleHeader("COMMON QUESTIONS")) {
                    ArticleParagraph(articleMarkdown: "**Is a muṣḥaf without the hamzah missing something?**")
                    ArticleParagraph(verbatim: "No. The rasm of the word is the same. A riwāyah that eases or drops a hamzah is pronouncing the word as it was taught from the Prophet (peace and blessings be upon him), and its muṣḥaf writes down what is pronounced. Each of the twenty is the complete Quran.")

                    ArticleParagraph(articleMarkdown: "**Why does Ḥafṣ’s muṣḥaf look like the “normal” one?**")
                    ArticleParagraph(verbatim: "Because most printed muṣḥafs today are Ḥafṣ, set in the eastern system of marks. The Madanī dot for hamzat al-waṣl is not a modern invention: it belongs to the dot-based way of marking that the muṣḥafs of North and West Africa have kept for centuries.")

                    ArticleParagraph(articleMarkdown: "**Can I recite Ḥafṣ from a Warsh muṣḥaf?**")
                    ArticleParagraph(verbatim: "Not reliably. The marks tell the reader what to pronounce, and a Warsh muṣḥaf marks Warsh’s pronunciation: its hamzahs, its tilts, its madd. Recite each riwāyah from its own muṣḥaf, or with a teacher who has an ijāzah in it.")

                    ArticleParagraph(articleMarkdown: "**What do the colors mean when I read another riwāyah?**")
                    ArticleParagraph(verbatim: "They are that riwāyah’s own printed legend. Each word or letter is colored exactly where its muṣḥaf colors it, and the Legend button in the reader opens the box with the same rules, in the same order as on this page, each with an example and a switch to show or hide it. The colors can be changed there too, and a color picked for a rule follows that rule into every riwāyah that marks it.")

                    ArticleParagraph(articleMarkdown: "**Are the counts on this page exact?**")
                    ArticleParagraph(verbatim: "They are exact counts of the app’s own texts. Eight of the twenty (Ḥafṣ, Shuʿbah, Warsh, Qālūn, al-Bazzī, Qunbul, ad-Dūrī and as-Sūsī) are verified digital texts; the other twelve are beta texts read by machine from their printed muṣḥafs, so their counts are close but not guaranteed to the last mark.")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("The twenty riwāyāt are one Quran, on the letters of the copies ʿUthmān sent out. What their muṣḥafs add, the hamzah or the dot that stands for it, a small ṣād or a dot on the joining alif, a filled dot or a hollow ring for a tilted vowel, a small wāw, a madd sign, is each reading’s pronunciation written down faithfully, so that it can be recited exactly as it was taught. The colors of each print are that pronunciation written down a second time, as a legend any reader can follow.")
                }

                Section(header: ArticleHeader("KEY TERMS")) {
                    ArticleTermCard("Rasm", arabic: "رَسم", meaning: "The skeleton of the muṣḥaf as the Companions wrote it, without dots or vowels. It is the same in every riwāyah, apart from the spelling of some long vowels and 44 places where the copies ʿUthmān sent to the cities differ by a letter or a word, each reading agreeing with one of those copies.")
                    ArticleTermCard("Ḍabṭ", arabic: "ضَبط", meaning: "From **ض-ب-ط**, to make exact: the marks added to the rasm (vowels, sukūn, shaddah, madd and the signs for hamzah and waṣl), which differ from one riwāyah’s muṣḥaf to another.")
                    ArticleTermCard("Tas-hīl", arabic: "تَسهِيل", meaning: "From **س-ه-ل**, to make easy: pronouncing a hamzah between itself and the long vowel it leans towards. Its muṣḥafs draw a dot in its place.")
                    ArticleTermCard("Ibdāl", arabic: "إِبدَال", meaning: "From **ب-د-ل**, to exchange: turning a hamzah into a long vowel, as in يُومِنُونَ.")
                    ArticleTermCard("Naql", arabic: "نَقل", meaning: "From **ن-ق-ل**, to move: moving a hamzah’s vowel onto the quiet letter before it and dropping the hamzah, Warsh’s way.")
                    ArticleTermCard("Idkhāl", arabic: "إِدخَال", meaning: "From **د-خ-ل**, to put in: a short alif inserted between two hamzahs.")
                    ArticleTermCard("Hamzat al-waṣl", arabic: "هَمزَة الوَصل", meaning: "The joining alif, sounded only when a word begins with it; written with a small ṣād over the alif in Ḥafṣ (ٱلۡحَمۡدُ) and with a dot in the Madanī muṣḥafs (اِ۬لۡحَمۡدُ).")
                    ArticleTermCard("Imālah", arabic: "إِمَالَة", meaning: "From **م-ي-ل**, to lean: tilting a fatḥah towards a kasrah, marked with a filled dot.")
                    ArticleTermCard("Taqlīl", arabic: "تَقلِيل", meaning: "From **ق-ل-ل**, to lessen: the half tilt between a fatḥah and an imālah, marked with a hollow ring.")
                    ArticleTermCard("ṣilah", arabic: "صِلَة", meaning: "From **و-ص-ل**, to join: joining a pronoun’s vowel to a long vowel, written with a small wāw.")
                    ArticleTermCard("Al-madd al-munfaṣil", arabic: "المَدّ المُنفَصِل", meaning: "The separated madd: a long vowel ending one word before a hamzah beginning the next.")
                    ArticleTermCard("Al-idghām al-kabīr", arabic: "الإِدغَام الكَبِير", meaning: "The great merging: a voweled letter merged into the same or a close letter after it, a mark of as-Sūsī’s reading.")
                    ArticleTermCard("Khilāf", arabic: "خِلَاف", meaning: "From **خ-ل-ف**, to differ: the word or letter a riwāyah reads differently from Ḥafṣ, the first color in every print’s legend.")
                    ArticleTermCard("Madd al-badal", arabic: "مَدّ البَدَل", meaning: "The madd of exchange: the long vowel after a hamzah, ءَامَنُواْ, which Warsh may stretch to four or six counts.")
                    ArticleTermCard("Madd al-līn", arabic: "مَدّ اللِّين", meaning: "The soft madd: a wāw or yā resting after a fatḥah, as in شَيۡءٞ, which Warsh stretches before a hamzah.")
                    ArticleTermCard("Hāʾ aḍ-ḍamīr", arabic: "هَاء الضَّمِير", meaning: "The pronoun hā, -hu and -hi; Ibn Kathīr joins it to a long vowel after a resting letter too, عَلَيۡهِۦ.")
                    ArticleTermCard("Al-idghām aṣ-ṣaghīr", arabic: "الإِدغَام الصَّغِير", meaning: "The small merging: a resting letter merged into the letter after it, the dhāl of إِذۡ, the dāl of قَدۡ, a nūn or a tanwīn, in the lists each reading carries.")
                    ArticleTermCard("Ghunnah", arabic: "غُنَّة", meaning: "The nasal hum of nūn and mīm; Abū Jaʿfar keeps it on a nūn before خ and غ, where the other readings pronounce the nūn clearly.")
                    ArticleTermCard("Ishmām", arabic: "إِشمَام", meaning: "From **ش-م-م**, to give a scent of: here, a ṣād pronounced with a trace of zāy, in أَصۡدَقُ and its like, and in ٱلصِّرَٰطَ for Khalaf.")
                    ArticleTermCard("Tarqīq and taghlīẓ", arabic: "تَرقِيق وَتَغلِيظ", meaning: "Thinning and thickening: Warsh’s thin rā after a kasrah or a yā, and his thick lām after ص, ط and ظ.")
                    ArticleTermCard("Sakt", arabic: "سَكت", meaning: "From **س-ك-ت**, to fall silent: a short pause on a resting letter without taking a breath; Ḥafṣ’s four places, Ḥamzah’s rule, Abū Jaʿfar’s opening letters.")
                }

                ArticleSourcesSection(article: "RiwayatDifferencesView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Riwaayaat on the Page")
        .englishArticle().selectableArticleList(article: "RiwayatDifferencesView")
        .keepsTashkeel()
    }
}

// MARK: - Spellings

/// One spelling of a word in one or more riwayat, copied from the app's own text of each.
struct RiwayahSpelling: Hashable {
    let riwayat: String
    let arabic: String
    let note: String

    init(_ riwayat: String, arabic: String, note: String) {
        self.riwayat = riwayat
        self.arabic = arabic
        self.note = note
    }

    #if os(iOS) && HAS_QURAN
    /// The readers `riwayat` names, for their pills, and what else it says ("and most readings", "After a
    /// kasrah, 1:7"). An imam's name is both his narrators; ad-Dūrī alone is Abū ʿAmr's.
    var readers: (tags: [String], rest: String?) {
        var tags: [String] = [], rest: [String] = []
        for piece in riwayat.components(separatedBy: ", ") {
            let parts = piece.components(separatedBy: " and ")
            if let named = Self.names[parts[0]] {
                tags += named
                if parts.count > 1 { rest.append("and " + parts.dropFirst().joined(separator: " and ")) }
            } else {
                rest.append(piece)
            }
        }
        return (tags, rest.isEmpty ? nil : rest.joined(separator: ", "))
    }

    private static let names: [String: [String]] = {
        let R = Settings.Riwayah.self
        return [
            "Ḥafṣ": [R.hafsTag], "Shuʿbah": [R.shubah], "Qālūn": [R.qaloon], "Warsh": [R.warsh], "al-Bazzī": [R.buzzi], "Qunbul": [R.qunbul],
            "ad-Dūrī": [R.duri], "as-Sūsī": [R.susi], "Hishām": [R.hisham], "Ibn Dhakwān": [R.ibnDhakwan],
            "Khalaf from Ḥamzah": [R.khalaf], "Khalaf": [R.khalaf], "Khallād": [R.khallad],
            "Abū al-Ḥārith": [R.abuHarith], "ad-Dūrī from al-Kisāʾī": [R.duriKisai], "Ibn Wardān": [R.ibnWardan], "Ibn Jammāz": [R.ibnJammaz],
            "Ruways": [R.ruways], "Rawḥ": [R.rawh], "Isḥāq": [R.ishaq], "Idrīs": [R.idris],
            "Ḥamzah": [R.khalaf, R.khallad], "al-Kisāʾī": [R.abuHarith, R.duriKisai], "Yaʿqūb": [R.ruways, R.rawh],
            "Khalaf al-ʿĀshir": [R.ishaq, R.idris],
        ]
    }()
    #endif
}

/// A word as each group of riwayat writes it, one row per spelling, the Arabic set in the Hafs Uthmani
/// face: that face carries both wasl notations and the filled and hollow dots (see the imaalah marks
/// work in Uthmani.ttf), where the reader's own Quran font may not.
struct RiwayahSpellingCard: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let spellings: [RiwayahSpelling]

    init(title: String, _ spellings: [RiwayahSpelling]) {
        self.title = title
        self.spellings = spellings
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundColor(accent)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(Array(spellings.enumerated()), id: \.offset) { index, spelling in
                VStack(alignment: .leading, spacing: 4) {
                    // No single-line shrink: it halved Hafs's ٱلۡحَمۡدُ beside the dot spelling under it, and
                    // every spelling here fits a line at this size anyway.
                    Text(spelling.arabic)
                        .font(Font.arabic(Settings.hafsUthmaniFontName, size: 30, relativeTo: .title))
                        .foregroundColor(index == 0 ? .primary : accent)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // The Arabic word sits on the right in both interfaces (`.trailing` alone is the
                        // left edge in a right-to-left layout).
                        .environment(\.layoutDirection, .leftToRight)

                    who(spelling, accent: accent)

                    Text(quranicInline: spelling.note, size: 12, relativeTo: .caption)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .contain)

                if index < spellings.count - 1 {
                    Divider()
                }
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(LinearGradient(colors: [accent.opacity(0.12), accent.opacity(0.03)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(accent.opacity(0.2), lineWidth: 1))
        )
        .padding(.vertical, 3)
    }

    /// Who writes it so: their pills on the phone, as on every qiraat page, and their names where there are none.
    @ViewBuilder
    private func who(_ spelling: RiwayahSpelling, accent: Color) -> some View {
        #if os(iOS) && HAS_QURAN
        let readers = spelling.readers
        if !readers.tags.isEmpty {
            QiraatReadersFlow(tags: readers.tags, accent: accent, compact: true, showsBeta: false)
        }
        if let rest = readers.rest { name(rest) }
        #else
        name(spelling.riwayat)
        #endif
    }

    private func name(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - The tilt chart

/// One riwayah's imalah (filled) and taqlil (hollow) marks, counted in its text.
struct RiwayahBar: Hashable {
    let name: String
    let filled: Int
    let hollow: Int
    /// One of the twelve machine-read texts: its bar carries the BETA badge (2026-12-05).
    let beta: Bool

    init(_ name: String, filled: Int, hollow: Int, beta: Bool = false) {
        self.name = name
        self.filled = filled
        self.hollow = hollow
        self.beta = beta
    }
}

/// A bar per riwayah: the filled dots in the accent, the hollow rings in an outline of it, on one
/// scale, so the full-tilt readings of Kufa and the half-tilt reading of Warsh sit side by side.
struct RiwayahBarChart: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let bars: [RiwayahBar]

    init(title: String, _ bars: [RiwayahBar]) {
        self.title = title
        self.bars = bars
    }

    private var maximum: Int { max(1, bars.map { $0.filled + $0.hollow }.max() ?? 1) }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundColor(accent)

            HStack(spacing: 14) {
                legend(filled: true, "Filled dot: imālah")
                legend(filled: false, "Hollow ring: taqlīl or an eased hamzah")
            }
            .padding(.bottom, 4)

            VStack(alignment: .leading, spacing: 7) {
                ForEach(bars, id: \.self) { bar in
                    HStack(spacing: 8) {
                        Text(bar.name)
                            .font(.caption)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(width: 98, alignment: .leading)

                        GeometryReader { proxy in
                            let width = proxy.size.width
                            HStack(spacing: 0) {
                                Rectangle()
                                    .fill(accent)
                                    .frame(width: width * CGFloat(bar.filled) / CGFloat(maximum))
                                Rectangle()
                                    .fill(accent.opacity(0.18))
                                    .overlay(Rectangle().strokeBorder(accent, lineWidth: 1))
                                    .frame(width: width * CGFloat(bar.hollow) / CGFloat(maximum))
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                        }
                        .frame(height: 12)

                        Text((bar.filled + bar.hollow).formatted())
                            .font(.caption2.monospacedDigit())
                            .foregroundColor(.secondary)
                            .frame(width: 40, alignment: .trailing)

                        // Its own column, so every bar keeps one length scale.
                        ZStack(alignment: .trailing) {
                            if bar.beta { BetaBadge() }
                        }
                        .frame(width: 42, alignment: .trailing)
                    }
                    .accessibilityElement(children: .ignore)
                    // A String, not a Text of a literal: the article builder reads the chart's one Text of a
                    // literal as its footnote (Scripts/build_islam_corpus.py, `bar_chart_notes`).
                    .accessibilityLabel(spoken(bar))
                }
            }
            #if os(iOS)
            // The two counts the bar shows only as lengths.
            .dataSlotScrub(.vertical, count: bars.count, spacing: 7) { index in
                DataCallout(nil, value: spoken(bars[index]))
            }
            #endif

            Text("Counted in the app’s texts; the twelve beta texts are machine-read, so their counts are close rather than exact.")
                .font(.caption2)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(accent.opacity(0.06))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(accent.opacity(0.18), lineWidth: 1))
        )
        .padding(.vertical, 3)
    }

    private func spoken(_ bar: RiwayahBar) -> String {
        String(localized: "\(bar.name): \(bar.filled) filled dots, \(bar.hollow) hollow rings")
            + (bar.beta ? JoinSeparator.dot + String(localized: "Beta") : "")
    }

    private func legend(filled: Bool, _ label: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(filled ? appearance.accent : appearance.accent.opacity(0.18))
                .overlay(RoundedRectangle(cornerRadius: 2, style: .continuous).strokeBorder(appearance.accent, lineWidth: filled ? 0 : 1))
                .frame(width: 12, height: 8)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - At a glance

/// What one riwayah's mushaf shows, in five short answers. The corpus builder reads these literals
/// (Scripts/build_islam_corpus.py) where `RiwayahTraitsTable()` sits in the page.
struct RiwayahTraits: Identifiable {
    let name: String
    let from: String
    let tag: String
    let hamzah: String
    let wasl: String
    let dots: String
    let silah: String
    let madd: String

    var id: String { name + from }

    static let all: [RiwayahTraits] = [
        RiwayahTraits(name: "Qālūn", from: "from Nāfiʿ", tag: Settings.Riwayah.qaloon, hamzah: "Eases the second of two", wasl: "Dot", dots: "Almost none", silah: "Optional; printed without", madd: "Short as printed"),
        RiwayahTraits(name: "Warsh", from: "from Nāfiʿ", tag: Settings.Riwayah.warsh, hamzah: "Softens the quiet hamzah; naql", wasl: "Dot", dots: "1,877 hollow", silah: "Before a hamzah", madd: "Long"),
        RiwayahTraits(name: "al-Bazzī", from: "from Ibn Kathīr", tag: Settings.Riwayah.buzzi, hamzah: "Eases the second of two", wasl: "Small ṣād", dots: "Almost none", silah: "Always", madd: "Short"),
        RiwayahTraits(name: "Qunbul", from: "from Ibn Kathīr", tag: Settings.Riwayah.qunbul, hamzah: "Eases the second of two", wasl: "Small ṣād", dots: "Almost none", silah: "Always", madd: "Short"),
        RiwayahTraits(name: "ad-Dūrī", from: "from Abū ʿAmr", tag: Settings.Riwayah.duri, hamzah: "Eases the second of two", wasl: "Dot", dots: "748 filled, 626 hollow", silah: "No", madd: "Long as printed"),
        RiwayahTraits(name: "as-Sūsī", from: "from Abū ʿAmr", tag: Settings.Riwayah.susi, hamzah: "Softens the quiet hamzah", wasl: "Dot", dots: "620 filled, 593 hollow", silah: "No", madd: "Short"),
        RiwayahTraits(name: "Hishām", from: "from Ibn ʿĀmir", tag: Settings.Riwayah.hisham, hamzah: "Pronounced; eased in one of two ways", wasl: "Small ṣād", dots: "Almost none", silah: "No", madd: "Long"),
        RiwayahTraits(name: "Ibn Dhakwān", from: "from Ibn ʿĀmir", tag: Settings.Riwayah.ibnDhakwan, hamzah: "Pronounced", wasl: "Small ṣād", dots: "374 filled", silah: "No", madd: "Long"),
        RiwayahTraits(name: "Shuʿbah", from: "from ʿĀṣim", tag: Settings.Riwayah.shubah, hamzah: "Pronounced", wasl: "Small ṣād", dots: "79 filled", silah: "No", madd: "Long"),
        RiwayahTraits(name: "Ḥafṣ", from: "from ʿĀṣim", tag: Settings.Riwayah.hafsTag, hamzah: "Pronounced", wasl: "Small ṣād", dots: "One, in 11:41", silah: "No", madd: "Long"),
        RiwayahTraits(name: "Khalaf", from: "from Ḥamzah", tag: Settings.Riwayah.khalaf, hamzah: "Pronounced; eased at a stop", wasl: "Small ṣād", dots: "1,922 filled", silah: "No", madd: "Long"),
        RiwayahTraits(name: "Khallād", from: "from Ḥamzah", tag: Settings.Riwayah.khallad, hamzah: "Pronounced; eased at a stop", wasl: "Small ṣād", dots: "1,911 filled", silah: "No", madd: "Long"),
        RiwayahTraits(name: "Abū al-Ḥārith", from: "from al-Kisāʾī", tag: Settings.Riwayah.abuHarith, hamzah: "Pronounced", wasl: "Small ṣād", dots: "1,608 filled", silah: "No", madd: "Long"),
        RiwayahTraits(name: "ad-Dūrī", from: "from al-Kisāʾī", tag: Settings.Riwayah.duriKisai, hamzah: "Pronounced", wasl: "Small ṣād", dots: "1,956 filled", silah: "No", madd: "Long"),
        RiwayahTraits(name: "Ibn Wardān", from: "from Abū Jaʿfar", tag: Settings.Riwayah.ibnWardan, hamzah: "Softens the quiet hamzah", wasl: "Dot", dots: "Almost none", silah: "Always", madd: "Short"),
        RiwayahTraits(name: "Ibn Jammāz", from: "from Abū Jaʿfar", tag: Settings.Riwayah.ibnJammaz, hamzah: "Softens the quiet hamzah", wasl: "Dot", dots: "Almost none", silah: "Always", madd: "Short"),
        RiwayahTraits(name: "Ruways", from: "from Yaʿqūb", tag: Settings.Riwayah.ruways, hamzah: "Eases the second of two", wasl: "Dot", dots: "92 filled", silah: "No", madd: "Short"),
        RiwayahTraits(name: "Rawḥ", from: "from Yaʿqūb", tag: Settings.Riwayah.rawh, hamzah: "Pronounced", wasl: "Dot", dots: "Almost none", silah: "No", madd: "Short"),
        RiwayahTraits(name: "Isḥāq", from: "from Khalaf", tag: Settings.Riwayah.ishaq, hamzah: "Pronounced", wasl: "Small ṣād", dots: "1,871 filled", silah: "No", madd: "Long"),
        RiwayahTraits(name: "Idrīs", from: "from Khalaf", tag: Settings.Riwayah.idris, hamzah: "Pronounced", wasl: "Small ṣād", dots: "1,871 filled", silah: "No", madd: "Long"),
    ]
}

/// The six words of the at-a-glance table, each as every riwayah's own text writes it (Abu, 2026-10-27:
/// "how the riwayah differ on the page ... why not use Arabic text?"). Copied out of the app's twenty
/// texts by a script, never retyped: the seven KFGQPC sources behind qiraat.qpk, the twelve beta texts
/// behind qiraah.solidpack, and Hafs from Quran.json. Each word was found by its skeleton in its surah,
/// so a text's own ayah numbering did not matter.
enum RiwayahGlance {
    struct Word {
        let label: String
        let reference: String
    }

    /// The order of every list in `spellings`; the references are Hafs's count.
    static let words: [Word] = [
        Word(label: "Hamzah", reference: "2:3"),
        Word(label: "Two hamzahs", reference: "2:6"),
        Word(label: "Waṣl", reference: "1:2"),
        Word(label: "Tilt", reference: "2:54"),
        Word(label: "ṣilah", reference: "1:7"),
        Word(label: "Madd", reference: "2:4"),
    ]

    static let spellings: [String: [String]] = [
        Settings.Riwayah.qaloon: ["يُؤۡمِنُونَ", "ءَٰا۬نذَرۡتَهُمۡ", "اِ۬لۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهِمۡ", "بِمَا أُنزِلَ"],
        Settings.Riwayah.warsh: ["يُومِنُونَ", "ءَآنذَرۡتَهُمُۥٓ", "اِ۬لۡحَمۡدُ", "مُوس۪ىٰ", "عَلَيۡهِمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.buzzi: ["يُؤۡمِنُونَ", "ءَا۬نذَرۡتَهُمُۥ", "ٱلۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهِمُۥ", "بِمَا أُنزِلَ"],
        Settings.Riwayah.qunbul: ["يُؤۡمِنُونَ", "ءَا۬نذَرۡتَهُمُۥ", "ٱلۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهِمُۥ", "بِمَا أُنزِلَ"],
        Settings.Riwayah.duri: ["يُؤۡمِنُونَ", "ءَٰا۬نذَرۡتَهُمۡ", "اِ۬لۡحَمۡدُ", "مُوس۪يٰ", "عَلَيۡهِمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.susi: ["يُومِنُونَ", "ءَٰا۬نذَرۡتَهُمۡ", "اِ۬لۡحَمۡدُ", "مُوس۪يٰ", "عَلَيۡهِمۡ", "بِمَا أُنزِلَ"],
        Settings.Riwayah.hisham: ["يُؤۡمِنُونَ", "ءَٰا۬نذَرۡتَهُمۡ", "ٱلۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهِمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.ibnDhakwan: ["يُؤۡمِنُونَ", "ءَأَنذَرۡتَهُمۡ", "ٱلۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهِمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.shubah: ["يُؤۡمِنُونَ", "ءَأَنذَرۡتَهُمۡ", "ٱلۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهِمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.hafsTag: ["يُؤۡمِنُونَ", "ءَأَنذَرۡتَهُمۡ", "ٱلۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهِمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.khalaf: ["يُؤۡمِنُونَ", "ءَأَنذَرۡتَهُمۡ", "ٱلۡحَمۡدُ", "مُوسٜىٰ", "عَلَيۡهُمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.khallad: ["يُؤۡمِنُونَ", "ءَأَنذَرۡتَهُمۡ", "ٱلۡحَمۡدُ", "مُوسٜىٰ", "عَلَيۡهُمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.abuHarith: ["يُؤۡمِنُونَ", "ءَأَنذَرۡتَهُمۡ", "ٱلۡحَمۡدُ", "مُوسٜىٰ", "عَلَيۡهِمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.duriKisai: ["يُؤۡمِنُونَ", "ءَأَنذَرۡتَهُمۡ", "ٱلۡحَمۡدُ", "مُوسٜىٰ", "عَلَيۡهِمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.ibnWardan: ["يُومِنُونَ", "ءَٰا۬نذَرۡتَهُمُۥ", "اِ۬لۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهِمُۥ", "بِمَا أُنزِلَ"],
        Settings.Riwayah.ibnJammaz: ["يُومِنُونَ", "ءَٰا۬نذَرۡتَهُمُۥ", "اِ۬لۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهِمُۥ", "بِمَا أُنزِلَ"],
        Settings.Riwayah.ruways: ["يُؤۡمِنُونَ", "ءَا۬نذَرۡتَهُمۡ", "اِ۬لۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهُمۡ", "بِمَا أُنزِلَ"],
        Settings.Riwayah.rawh: ["يُؤۡمِنُونَ", "ءَأَنذَرۡتَهُمۡ", "اِ۬لۡحَمۡدُ", "مُوسَىٰ", "عَلَيۡهُمۡ", "بِمَا أُنزِلَ"],
        Settings.Riwayah.ishaq: ["يُؤۡمِنُونَ", "ءَأَنذَرۡتَهُمۡ", "ٱلۡحَمۡدُ", "مُوسٜىٰ", "عَلَيۡهِمۡ", "بِمَآ أُنزِلَ"],
        Settings.Riwayah.idris: ["يُؤۡمِنُونَ", "ءَأَنذَرۡتَهُمۡ", "ٱلۡحَمۡدُ", "مُوسٜىٰ", "عَلَيۡهِمۡ", "بِمَآ أُنزِلَ"],
    ]
}

/// The twenty riwayat, one row each: the name, the imam, and the six words of `RiwayahGlance` as the
/// riwayah writes them, in a fixed grid so a column compares one word down all twenty. A word written
/// differently from Hafs takes the accent. VoiceOver reads the five traits in words. A row opens the
/// narrator's profile.
struct RiwayahTraitsTable: View {
    @Environment(\.appearance) private var appearance

    init() {}

    var body: some View {
        ForEach(RiwayahTraits.all) { traits in
            // One view by its type (see `OneRow`): a link where the narrator has a page.
            OneRow {
                if let profile = QiraatProfiles.narrator(tag: traits.tag) {
                    NavigationLink(destination: LazyDestination { RiwayahNarratorDetailView(profile: profile) }) {
                        row(traits)
                    }
                } else {
                    row(traits)
                }
            }
        }
    }

    private func row(_ traits: RiwayahTraits) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(traits.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                Text(traits.from)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            words(traits)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(traits.name), \(traits.from). Hamzah: \(traits.hamzah). Hamzat al-waṣl: \(traits.wasl). Tilt: \(traits.dots). Ṣilah: \(traits.silah). Madd: \(traits.madd)."))
    }

    /// Three words a line on a phone, two on the watch, the same cells in every row.
    #if os(watchOS)
    private static let columns = 2
    #else
    private static let columns = 3
    #endif

    private func words(_ traits: RiwayahTraits) -> some View {
        let spellings = RiwayahGlance.spellings[traits.tag] ?? []
        let hafs = RiwayahGlance.spellings[Settings.Riwayah.hafsTag] ?? []
        let lines = (RiwayahGlance.words.count + Self.columns - 1) / Self.columns
        return VStack(spacing: 5) {
            ForEach(0..<lines, id: \.self) { line in
                HStack(spacing: 5) {
                    ForEach(0..<Self.columns, id: \.self) { column in
                        let index = line * Self.columns + column
                        if index < spellings.count, index < hafs.count {
                            cell(RiwayahGlance.words[index].label, spellings[index], differs: spellings[index] != hafs[index])
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func cell(_ label: String, _ arabic: String, differs: Bool) -> some View {
        let accent = appearance.accent
        // Room under the label: this face stacks a small waw over the damma (عَلَيۡهِمُۥ), above the line.
        return VStack(spacing: 6) {
            Text(verbatim: label.uppercased())
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(differs ? accent : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            // The Hafs Uthmani face, like the spelling cards: it carries both wasl notations and the
            // filled and hollow dots. One line, shrinking only if a narrow column cannot hold it.
            Text(verbatim: arabic)
                .font(Font.arabic(Settings.hafsUthmaniFontName, size: 19, relativeTo: .body))
                .foregroundColor(differs ? accent : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 4)
        // One height along the row, though a long word shrinks to fit.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(differs ? accent.opacity(0.12) : Color.secondary.opacity(0.07))
        )
    }
}
