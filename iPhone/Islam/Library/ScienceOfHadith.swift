import SwiftUI

// Science of Hadith: how every narration is checked, graded and preserved.
// Written 2026-11-24 (Abu: "Add these new Islamic resources"), Sunni upon the way of the Salaf, and held
// to the app's rules: every ayah a `.ayah(` reference into the bundled Quran, every hadith a `.hadith(`
// reference into the bundled shelf graded sahih or hasan, scholars' words quoted only with their source.
// The chapters are catalog articles (`IslamArticleCatalog`, home `.hadithScience`), drawn by
// IslamLibraryView, so search, the Ask AI corpus and each page's own search reach them.

// MARK: - hadith-1

struct HadithScienceTermsView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "HadithScienceTermsView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("The Terms of Hadith")
        .englishArticle().selectableArticleList(article: "HadithScienceTermsView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: the hadith scholars describe every report with a small, exact vocabulary, and once a reader knows it, a grading note such as “mawqūf with a Ṣaḥīḥ chain” or “ḥasan gharīb” stops being code. This glossary sets the terms out in families: who is speaking at the end of a report, the shape of its chain, how many carried it, the grades, how a lone report is checked for support, the defects that hide in chains and texts, and the words narrators used to pass a report on. Each term is shown at work in a real narration, so that the word and the thing it names can be seen together."),
            .root("hadith"),
            .figure("hadithParts"),
        ]),
        ArticleSection("WHO IS SPEAKING", [
            .text("The first question asked of any report is whose words it ends with. A chain can be flawless and the report still not be a hadith of the Prophet Muḥammad (peace and blessings be upon him), because the last man in it was a Companion speaking for himself, or a Successor giving his own view."),
            .term("Marfūʿ", arabic: "مَرفُوع", meaning: "**Raised** to the Prophet ﷺ: his saying, his action, his approval, or a description of him. The word names the speaker, not the strength: a marfūʿ report can be Ṣaḥīḥ or fabricated."),
            .term("Mawqūf", arabic: "مَوقُوف", meaning: "**Stopped** at a Companion: his own saying or deed. A mawqūf report can have a flawless chain; it is then a Ṣaḥīḥ report of a Companion’s words, not of the Prophet’s."),
            .term("Maqṭūʿ", arabic: "مَقطُوع", meaning: "**Cut off** at a Successor (tābiʿī) or someone after him. It says where the report ends, not that its chain has a gap."),
            .term("Hadith Qudsī", arabic: "حَدِيث قُدسِي", meaning: "A marfūʿ hadith in which the Prophet ﷺ relates from his Lord. It is graded like any other hadith, and it is not Quran."),
            .door(.article("HadithScienceQudsiView")),
            .longOnly(.text("A mawqūf report is not worthless for being a Companion’s. Al-Bukhārī heads a chapter of his Book of Knowledge with the words of ʿAlī ibn Abī Ṭālib (may Allah be pleased with him), “Speak to people with what they know: do you want Allah and His Messenger to be denied?”, and then gives their chain, so that the saying stands as a connected mawqūf report (Ṣaḥīḥ al-Bukhārī 127).")),
            .longOnly(.hadith("bukhari:127", cite: "Ṣaḥīḥ al-Bukhārī 127", text: "“Speak to people with what they know: do you want Allah and His Messenger to be denied?”", arabicText: "حَدِّثُوا النَّاسَ بِمَا يَعْرِفُونَ، أَتُحِبُّونَ أَنْ يُكَذَّبَ اللَّهُ وَرَسُولُهُ")),
            .longOnly(.markdown("**Raised in ruling (marfūʿ Ḥukman).** Some reports are worded as a Companion’s and still count as the Prophet’s, because a Companion could only have meant him. When a Companion says “we were commanded” or “we were forbidden”, the one who commanded is the Messenger of Allah (peace be upon him). Umm ʿAṭiyyah (may Allah be pleased with her) said:")),
            .longOnly(.hadith("bukhari:1278", cite: "Ṣaḥīḥ al-Bukhārī 1278", arabic: 21...27, english: [0...9])),
            .longOnly(.text("The same holds when a Companion says “we used to do this in the time of the Prophet”. He is reporting something done under the Prophet’s eyes, and the Prophet’s silence then counts as his approval. Jābir ibn ʿAbdullāh (may Allah be pleased with him) said it twice, the second time naming the Prophet’s lifetime outright:")),
            .longOnly(.hadith("bukhari:5208", cite: "Ṣaḥīḥ al-Bukhārī 5208", arabic: 28...38, english: [13...34])),
            .longOnly(.text("A Companion’s ruling about obedience works the same way. Abū Hurayrah (may Allah be pleased with him) said that whoever refuses a wedding invitation “has disobeyed Allah and His Messenger” (Ṣaḥīḥ al-Bukhārī 5177), and no Companion would call something disobedience to the Messenger unless he had received it from him.")),
            .longOnly(.hadith("bukhari:5177", cite: "Ṣaḥīḥ al-Bukhārī 5177, Ṣaḥīḥ Muslim 1432", arabic: 21...36, english: [0...35])),
            .longOnly(.checklist([
                "**“We were commanded”** or **“we were forbidden”**: the one who commanded is the Messenger of Allah",
                "**“We used to do this in the time of the Prophet”**: his silence then counts as his approval",
                "**“Has disobeyed Allah and His Messenger”**: no Companion would say so unless he had received it from him",
            ], title: "A Companion’s wording, raised in ruling (marfūʿ Ḥukman)")),
        ]),
        ArticleSection("THE SHAPE OF THE CHAIN", [
            .root("isnad"),
            .text("A second family of terms describes the chain itself: whether it is whole, how long it is, and whether its narrators share something along the way."),
            .term("Muttaṣil", arabic: "مُتَّصِل", meaning: "**Connected**: every narrator heard from the one above him. It says nothing yet about where the chain ends; a connected chain can stop at a Companion as well as reach the Prophet ﷺ."),
            .term("Musnad", arabic: "مُسنَد", meaning: "A report whose chain is **connected and raised** to the Prophet ﷺ, in the definition Ibn Ḥajar preferred. Also a book arranged Companion by Companion, like the Musnad of Aḥmad."),
            .term("Al-ʿĀlī", arabic: "العَالِي", meaning: "A **high** chain: few links between the collector and the Prophet ﷺ, or between him and a great imām. Fewer links leave fewer places for an error to enter."),
            .term("An-Nāzil", arabic: "النَّازِل", meaning: "A **descending** chain: more links for the same report. Not weaker in itself, but every extra man is one more to be checked."),
            .term("Musalsal", arabic: "مُسَلسَل", meaning: "A **linked** chain whose narrators all repeat the same words, gesture or circumstance as they hand the report on."),
            .longOnly(.text("The highest chains in al-Bukhārī’s book have only three men between him and the Prophet (peace be upon him). The scholars counted twenty-two of them and called them the thulāthiyyāt, the “threes”. The first in the book is a warning about this very subject: al-Bukhārī heard it from Makkī ibn Ibrāhīm, who heard it from Yazīd ibn Abī ʿUbayd, who heard Salamah ibn al-Akwaʿ (may Allah be pleased with him) say:")),
            .longOnly(.hadith("bukhari:109", cite: "Ṣaḥīḥ al-Bukhārī 109", arabic: 22...31, english: [6...24])),
            .longOnly(.text("Muslim has no chain that short. At-Tirmidhī has a single one, the hadith of the man who holds to his religion like one holding a burning coal (Jāmiʿ at-Tirmidhī 2260). This is why students travelled: to hear a report from a teacher’s teacher while he still lived removed a link, and with it a possible error. But height is a merit, not a grade. A short chain with a weak man in it loses to a long chain of trustworthy men.")),
            .longOnly(.hadith("tirmidhi:2260", cite: "Jāmiʿ at-Tirmidhī 2260; graded Ṣaḥīḥ by al-Albānī", arabic: 27...37, english: [0...27])),
            .longOnly(.stats([
                ArticleStat("3", "men in al-Bukhārī’s highest chains"),
                ArticleStat("22", "chains that short in his book"),
                ArticleStat("1", "that short in at-Tirmidhī"),
            ])),
            .longOnly(.text("A musalsal chain keeps a gesture along with the words. When the Prophet (peace be upon him) taught Muʿādh ibn Jabal (may Allah be pleased with him) a supplication, he began by telling him that he loved him, and Abū Dāwūd’s chain records that Muʿādh passed the advice to his student, and his student to the next:")),
            .longOnly(.hadith("abudawud:1522", cite: "Sunan Abī Dāwūd 1522; graded Ṣaḥīḥ by al-Albānī", arabic: 45...85, english: [0...50])),
            .longOnly(.text("In the books devoted to musalsal reports, each narrator in turn tells the one below him that he loves him before passing the supplication on, and teachers still hand this hadith on in that form.")),
            .longOnly(.markdown("Two signs in the chains are worth knowing. The letter **ح** (for taḥwīl, “turning”) marks the point where a collector leaves one chain and begins another for the same text. And **“with this chain”** (bi-hādhā al-isnād) means he is repeating a chain already given, so that only the new names need to be written out.")),
            .figure("hadithSpread"),
        ]),
        ArticleSection("HOW MANY CARRIED IT", [
            .text("The third family counts. The count is taken at the narrowest point of the chain, the generation where the fewest people carried the report. It measures how widely a report travelled, not how true it is."),
            .countLadder,
            .longOnly(.text("Ibn Hājar (may Allah have mercy on him) chose as his example of the ʿazīz the hadith of loving the Prophet (peace be upon him) more than anyone else. Two Companions narrate it, Anas and Abū Hurayrah (may Allah be pleased with them both). From Anas it comes through two students, ʿAbd al-ʿAzīz ibn Ṣuhayb and Qatādah, and al-Bukhārī gives both routes in one entry, joining them with the letter ح:")),
            .longOnly(.hadith("bukhari:15", cite: "Ṣaḥīḥ al-Bukhārī 15", arabic: 8...51, english: [4...22])),
            .longOnly(.markdown("Abū Hurayrah’s version is the entry before it (Ṣaḥīḥ al-Bukhārī 14). Ibn Ḥajar traced the routes further: from Qatādah to Shuʿbah and Saʿīd, from ʿAbd al-ʿAzīz to Ismāʿīl ibn ʿUlayyah and ʿAbd al-Wārith, and from each of them to many. The name shares its root with the verse about the messengers sent to the town, where Allah says He **strengthened** the two with a third (36:14): an ʿazīz report is one strengthened by a second route.")),
            .longOnly(.hadith("bukhari:14", cite: "Ṣaḥīḥ al-Bukhārī 14", arabic: 30...42, english: [4...28])),
            .longOnly(.ayah("36:14", words: 5...6)),
            .term("Mutawātir lafẓī and maʿnawī", arabic: "مُتَوَاتِر لَفظِيّ وَمَعنَوِيّ", meaning: "Mass transmission of **the same words**, like “whoever lies about me deliberately”, or of **the same meaning** told in many separate incidents, like his raising his hands in supplication."),
            .term("Gharīb muṭlaq and nisbī", arabic: "غَرِيب مُطلَق وَنِسبِيّ", meaning: "**Absolutely** single, when one Companion or one Successor alone carries it, like the hadith of intentions; or single **relative** to a teacher, when only one student carries it from him though others carry it from elsewhere. At-Tirmidhī’s “gharīb from this route” is usually the second kind."),
            .markdown("**Mashhūr** in this technical sense is not the same as famous. Many sayings that are famous on people’s tongues have no chain at all, and the scholars wrote whole books to sort them out; fame of that kind proves nothing."),
            .figure("ahadLadder"),
            .door(.article("HadithScienceFabricationView")),
        ]),
        ArticleSection("THE GRADES", [
            .text("The grades are the verdicts. Each is a judgement on the chain and the text together, and each has a precise meaning that the everyday word does not carry."),
            .term("Ṣaḥīḥ li-dhātihi", arabic: "صَحِيح لِذَاتِهِ", meaning: "**Sound in itself**: a connected chain of upright, fully precise narrators, with no irregularity and no hidden defect."),
            .term("Ḥasan li-dhātihi", arabic: "حَسَن لِذَاتِهِ", meaning: "**Good in itself**: the same conditions, except that a narrator’s precision is a little lighter, though still sound. Accepted and acted upon like the Ṣaḥīḥ."),
            .term("Ṣaḥīḥ li-ghayrihi", arabic: "صَحِيح لِغَيرِهِ", meaning: "**Sound through another**: a ḥasan chain lifted to Ṣaḥīḥ by a second route of the same standing or better."),
            .term("Ḥasan li-ghayrihi", arabic: "حَسَن لِغَيرِهِ", meaning: "**Good through another**: a chain with a mild weakness, such as a narrator of poor memory or a small gap, lifted to ḥasan because routes of the same kind support it."),
            .term("Ḍaʿīf", arabic: "ضَعِيف", meaning: "**Weak**: a condition of the ḥasan is missing. Not established as the Prophet’s words, though not thereby declared a lie."),
            .term("Shādh", arabic: "شَاذّ", meaning: "**Irregular**: a reliable narrator contradicts one more reliable, or several. The preferred version is called **maḥfūẓ**, “preserved”."),
            .term("Munkar", arabic: "مُنكَر", meaning: "**Denounced**: a weak narrator contradicts reliable ones. Its opposite is **maʿrūf**, “known”. Earlier critics such as Aḥmad also called a report munkar when a narrator carried it alone and could not bear that alone."),
            .term("Matrūk", arabic: "مَترُوك", meaning: "**Abandoned**: in Ibn Ḥajar’s usage, a report carried by a narrator accused of lying. It is set aside, and no number of such routes lifts it."),
            .term("Mawḍūʿ", arabic: "مَوضُوع", meaning: "**Fabricated**: invented and attributed to the Prophet ﷺ. It may not be narrated except to expose it."),
            .longOnly(.text("The pairs are the key to this vocabulary. Shādh and maḥfūẓ describe a disagreement between reliable men; munkar and maʿrūf describe a weak man disagreeing with reliable ones. In both cases the critic does not reject a version because its content surprises him. He rejects it because it has been weighed against the better attested version and found wanting. And “through another” is never a loophole: Ibn aṣ-Ṣalāh and those after him agree that support can cure a slip of memory or a small gap, but not the report of a man suspected of lying.")),
            .shortOnly(.text("The pairs are the key to this vocabulary. Shādh and maḥfūẓ describe a disagreement between reliable men; munkar and maʿrūf describe a weak man disagreeing with reliable ones. And “through another” is never a loophole: support can cure a slip of memory or a small gap, but not the report of a man suspected of lying.")),
            .door(.article("HadithScienceGradesView")),
        ]),
        ArticleSection("LOOKING FOR SUPPORT", [
            .text("Before a lone report is judged, the critic searches the books for anyone else who carried it. The search has a name, and so do the two kinds of thing it can find."),
            .term("Iʿtibār", arabic: "اعتِبَار", meaning: "**The search** through the collections and their chains for other routes of a report, to see whether its narrator stands alone."),
            .term("Mutābaʿah", arabic: "مُتَابَعَة", meaning: "**Following**: another narrator carries the report from the same Companion. **Full** (tāmmah) when he shares the narrator’s own teacher; **partial** (qāṣirah) when the routes meet higher up."),
            .term("Shāhid", arabic: "شَاهِد", meaning: "**A witness**: the same meaning narrated from a different Companion."),
            .longOnly(.text("Ibn Ḥajar gives the clearest example in Nuzhat an-Naẓar. Ash-Shāfiʿī narrated from Mālik, from ʿAbdullāh ibn Dīnār, from Ibn ʿUmar (may Allah be pleased with them both), that if the new moon is hidden by cloud the Muslims should complete the count, thirty days. Some thought ash-Shāfiʿī alone had those words from Mālik, because Mālik’s other students reported “estimate it”, as Yaḥyā ibn Yaḥyā did when he read the hadith to Mālik:")),
            .longOnly(.hadith("muslim:1080a", cite: "Ṣaḥīḥ Muslim 1080", arabic: 30...43, english: [0...26])),
            .longOnly(.text("The search then found the same words as ash-Shāfiʿī’s from another of Mālik’s students, ʿAbdullāh ibn Maslamah al-Qaʿnabī, in al-Bukhārī’s book. That is a full mutābaʿah, because it shares ash-Shāfiʿī’s own teacher:")),
            .longOnly(.hadith("bukhari:1907", cite: "Ṣaḥīḥ al-Bukhārī 1907", arabic: 32...45, english: [4...32])),
            .longOnly(.text("It found partial ones too, where the routes meet above Mālik, such as ʿUbaydullāh ibn ʿUmar from Nāfiʿ from Ibn ʿUmar, with “estimate thirty” (Ṣaḥīḥ Muslim 1080). And it found a witness from another Companion altogether, Abū Hurayrah (may Allah be pleased with him):")),
            .longOnly(.hadith("bukhari:1909", cite: "Ṣaḥīḥ al-Bukhārī 1909", arabic: 35...45, english: [6...39])),
            .longOnly(.text("Ash-Shāfiʿī was not alone after all, and a wording that looked like a lone report turned out to be well supported. The same search, run the other way, is how a narrator’s error is caught: when every other route says one thing and his says another, his is the shādh or the munkar.")),
            .longOnly(.table("The search for ash-Shāfiʿī’s wording", columns: ["Support found", "From whom", "Why it is that kind"], rows: [
                ["Full mutābaʿah", "Al-Qaʿnabī, another student of Mālik", "It shares ash-Shāfiʿī’s own teacher"],
                ["Partial mutābaʿah", "ʿUbaydullāh ibn ʿUmar, from Nāfiʿ", "The routes meet above Mālik"],
                ["A witness (shāhid)", "Abū Hurayrah", "Another Companion altogether"],
            ], note: "Ibn Ḥajar’s example in Nuzhat an-Naẓar: some thought ash-Shāfiʿī alone narrated from Mālik that when the new moon is hidden by cloud, the count is completed, thirty days.")),
            .shortOnly(.text("When other routes agree with a narrator, a wording that looked like a lone report turns out to be well supported. When every other route says one thing and his says another, the same search shows his to be the shādh or the munkar.")),
            .figure("supportTree"),
        ]),
        ArticleSection("DEFECTS IN THE CHAIN AND THE TEXT", [
            .text("The last grading terms name the ways a report goes wrong without anyone lying. Each kind of defect was found the same way, by laying the routes of a report side by side."),
            .term("Muʿallal", arabic: "مُعَلَّل", meaning: "A report with a **hidden defect** (ʿillah) under a chain that looks sound, found only by comparing its routes."),
            .term("Muḍṭarib", arabic: "مُضطَرِب", meaning: "**Shaken**: told in conflicting ways of equal strength, so that none can be preferred and they cannot be reconciled. If one version is stronger, it is taken and the report is not muḍṭarib."),
            .term("Maqlūb", arabic: "مَقلُوب", meaning: "**Reversed**: a narrator swaps two things, words in the text or names in the chain."),
            .term("Mudraj", arabic: "مُدرَج", meaning: "**Inserted**: a narrator’s own words joined to the hadith so that they seem part of it."),
            .term("Muṣaḥḥaf", arabic: "مُصَحَّف", meaning: "**Misread**: a word changed through misreading the letters or dots of a written copy."),
            .longOnly(.text("Ibn aṣ-Ṣalāh’s example of the muḍṭarib is the report that a man praying with nothing set in front of him should draw a line on the ground. Its chain is named in so many conflicting ways that none can be preferred, and so the report is weak.")),
            .longOnly(.markdown("**A reversed text.** The hadith of the seven whom Allah shades on the Day of Resurrection describes a man who gives charity so secretly that his left hand does not know what his right hand spends (Ṣaḥīḥ al-Bukhārī 660).")),
            .longOnly(.hadith("bukhari:660", cite: "Ṣaḥīḥ al-Bukhārī 660", arabic: 72...81, english: [110...130])),
            .longOnly(.text("In one chain in Ṣaḥīḥ Muslim, a narrator turned the hands around:")),
            .longOnly(.hadith("muslim:1031a", cite: "Ṣaḥīḥ Muslim 1031", arabic: 83...93, english: [98...121])),
            .longOnly(.text("Charity is given with the right hand, so the reversed wording is the slip, and Ibn Ḥajar discusses it in Fatḥ al-Bārī as a clear case of a reversed text. Nothing is lost, because the routes that keep the right order show which wording is correct.")),
            .longOnly(.markdown("**An inserted explanation.** In the account of ʿĀʾishah (may Allah be pleased with her) of how revelation began, the Prophet (peace be upon him) used to go to the cave of Ḥirāʾ and **yataḥannath** there. The words that follow, “and that is worship”, explain an unusual verb, and Ibn Ḥajar notes that they are az-Zuhrī’s explanation set into her narration:")),
            .longOnly(.hadith("bukhari:3", cite: "Ṣaḥīḥ al-Bukhārī 3", arabic: 51...63, english: [33...54])),
            .longOnly(.text("The same can happen at the start of a report. Abū Hurayrah (may Allah be pleased with him) once called out to people making wuḍūʾ, “Complete the wuḍūʾ, for Abul-Qāsim said: Woe to the heels from the Fire.” Al-Bukhārī’s chain keeps the two sentences apart (Ṣaḥīḥ al-Bukhārī 165), but some narrators ran them together as though both were the Prophet’s, and al-Khaṭīb al-Baghdādī used the case in his book on inserted words.")),
            .longOnly(.hadith("bukhari:165", cite: "Ṣaḥīḥ al-Bukhārī 165", arabic: 14...42, english: [0...36])),
            .longOnly(.text("Sometimes the text gives the insertion away by itself:")),
            .longOnly(.hadith("bukhari:2548", cite: "Ṣaḥīḥ al-Bukhārī 2548", arabic: 33...52, english: [4...44])),
            .longOnly(.text("The Prophet’s mother died when he was a small child, so the duty to serve “my mother” cannot be in his words. Muslim’s wording settles it, because the oath in it is Abū Hurayrah’s own: by Him in Whose hand is the soul of Abū Hurayrah (Ṣaḥīḥ Muslim 1665).")),
            .longOnly(.hadith("muslim:1665a", cite: "Ṣaḥīḥ Muslim 1665", arabic: 32...55, english: [0...42])),
            .longOnly(.markdown("**A misread word.** Zayd ibn Thābit (may Allah be pleased with him) reported that the Prophet **iḥtajara**, made himself a small room of matting in the mosque to pray in at night (Ṣaḥīḥ Muslim 781). Muslim pointed out in his book at-Tamyīz, and Ibn aṣ-Ṣalāh repeats, that Ibn Lahīʿah, narrating from a written copy he had not heard, misread it as **iḥtajama**, “he was cupped”: a single letter, and an entirely different event. The other routes, with their room of matting, show the right reading.")),
            .longOnly(.hadith("muslim:781a", cite: "Ṣaḥīḥ Muslim 781", arabic: 31...50, english: [0...30])),
        ]),
        ArticleSection("THE WORDS OF TRANSMISSION", [
            .longOnly(.text("Every link in a chain is joined by a word, and the word tells how the report was received. The scholars listed eight ways a student could receive a hadith, from the strongest down: hearing the teacher’s own words (samāʿ); reading to the teacher while he listens (qirāʾah, also called ʿarḍ); a licence to narrate (ijāzah); a book handed over by the teacher (munāwalah); a teacher’s letter (mukātabah); the teacher’s statement that this is his material (iʿlām); a bequest of his books (waṣiyyah); and finding a teacher’s writing (wijādah).")),
            .shortOnly(.text("Every link in a chain is joined by a word, and the word tells how the report was received. The scholars listed eight ways a student could receive a hadith, the strongest being hearing the teacher’s own words (samāʿ) and reading to the teacher while he listens (qirāʾah), and the weakest finding a teacher’s writing (wijādah).")),
            .longOnly(.table("Eight ways of receiving a hadith", columns: ["Way", "What it is"], rows: [
                ["Samāʿ", "Hearing the teacher’s own words"],
                ["Qirāʾah (ʿarḍ)", "Reading to the teacher while he listens"],
                ["Ijāzah", "A licence to narrate"],
                ["Munāwalah", "A book handed over by the teacher"],
                ["Mukātabah", "A teacher’s letter"],
                ["Iʿlām", "The teacher’s statement that this is his material"],
                ["Waṣiyyah", "A bequest of his books"],
                ["Wijādah", "Finding a teacher’s writing"],
            ], note: "The scholars listed them from the strongest down.")),
            .term("Samiʿtu, Ḥaddathanī, Ḥaddathanā", arabic: "سَمِعتُ، حَدَّثَنِي، حَدَّثَنَا", meaning: "**I heard; he narrated to me; he narrated to us**: the teacher spoke and the student listened, alone (“me”) or with others (“us”). The clearest words of hearing."),
            .term("Akhbaranī, akhbaranā", arabic: "أَخبَرَنِي، أَخبَرَنَا", meaning: "**He informed me, he informed us**: in the settled usage, the student read the text to the teacher, who confirmed it."),
            .term("Anbaʾanā", arabic: "أَنبَأَنَا", meaning: "**He told us**: the same as akhbaranā for the early scholars; later used for a licence to narrate."),
            .term("ʿAn and anna", arabic: "عَن، أَنَّ", meaning: "**From** and **that**: words that name the source without saying how the report was received. Read as hearing from a narrator who met his source and is not known for concealing his teachers."),
            .longOnly(.markdown("Muslim kept these words with great care, even where his own teachers differed. In one chain of the hadith of the new moon, four teachers gave him the same report, and he records exactly who said what: **قَالَ يَحيَى بنُ يَحيَى: أَخبَرَنَا، وَقَالَ الآخَرُونَ: حَدَّثَنَا**, “Yaḥyā ibn Yaḥyā said ‘informed us’, and the others said ‘narrated to us’” (Ṣaḥīḥ Muslim 1080). In Muslim’s usage, Yaḥyā’s word means he had read the text to their teacher, and the others’ that they had heard it from him. In the first chain of the same chapter, quoted above, Yaḥyā says plainly **قَرَأتُ عَلَى مَالِكٍ**, “I read to Mālik”.")),
            .text("ʿAn is the word that matters most for the next questions. From a trustworthy narrator who is known to have met his teacher, it is read as hearing. From a narrator known for concealing his sources, it is held back until he says “I heard” or “narrated to me”, in that report or another route of it."),
            .door(.article("HadithScienceBreaksView")),
        ]),
        ArticleSection("AT-TIRMIDHĪ'S ḤASAN ṢAḤĪḤ", [
            .longOnly(.text("Ibn Taymiyyah (may Allah have mercy on him) noted that at-Tirmidhī was the first known to divide hadith into three, Ṣaḥīḥ, ḥasan and Ḍaʿīf; the word ḥasan was older, but not as a fixed grade. At-Tirmidhī (may Allah have mercy on him) explained what he meant by it at the end of his Jāmiʿ:")),
            .longOnly(.quote(text: "“Whenever we have said in this book ‘a ḥasan hadith’, we meant that its chain is good in our view: every hadith that is narrated with no one in its chain accused of lying, that is not shādh, and that is narrated through more than one route in that sense; that, to us, is a ḥasan hadith.” (at-Tirmidhī, al-ʿIlal at the end of the Jāmiʿ, 5/758).", arabic: "وَمَا ذَكَرنَا فِي هَذَا الكِتَابِ حَدِيثٌ حَسَنٌ فَإِنَّمَا أَرَدنَا بِهِ حُسنَ إِسنَادِهِ عِندَنَا: كُلُّ حَدِيثٍ يُروَى لَا يَكُونُ فِي إِسنَادِهِ مَن يُتَّهَمُ بِالكَذِبِ، وَلَا يَكُونُ الحَدِيثُ شَاذًّا، وَيُروَى مِن غَيرِ وَجهٍ نَحوَ ذَاكَ، فَهُوَ عِندَنَا حَدِيثٌ حَسَنٌ", dimmed: true)),
            .longOnly(.text("His ḥasan, then, is a report held up by its routes, close to what was later called ḥasan through another. Yet he often joins two grades in one phrase, ḥasan Ṣaḥīḥ, and sometimes three, ḥasan Ṣaḥīḥ gharīb, and he uses it for hadiths at the very top of the scale. This one al-Bukhārī also narrates, through the same Successor (Ṣaḥīḥ al-Bukhārī 1197):")),
            .longOnly(.hadith("tirmidhi:326", cite: "Jāmiʿ at-Tirmidhī 326; graded Ṣaḥīḥ by al-Albānī", arabic: 29...50, english: [3...31])),
            .longOnly(.hadith("bukhari:1197", cite: "Ṣaḥīḥ al-Bukhārī 1197", arabic: 64...75, english: [83...103])),
            .longOnly(.text("The scholars offered several readings of the phrase. Ibn Ḥajar’s, in Nuzhat an-Naẓar, is the most cited: where the hadith has two chains, it is ḥasan by one and Ṣaḥīḥ by the other; where it has one, the critics hesitated between the two grades, and at-Tirmidhī gives both. Others held that ḥasan here means good in its plain sense, a fine text, beside the technical Ṣaḥīḥ. Whichever is right, the practical rule is clear: in at-Tirmidhī’s own judgement, “ḥasan Ṣaḥīḥ” is never below ḥasan, and “gharīb” beside it means only that one route carries it. “Gharīb” alone, or “ḥasan gharīb”, is a prompt to look at the chain itself.")),
            .shortOnly(.text("At-Tirmidhī often joins two grades in one phrase, ḥasan Ṣaḥīḥ, and uses it for hadiths at the very top of the scale. The most cited reading is Ibn Ḥajar’s, in Nuzhat an-Naẓar: where the hadith has two chains, it is ḥasan by one and Ṣaḥīḥ by the other; where it has one, the critics hesitated between the two grades, and at-Tirmidhī gives both. Whichever reading is right, in at-Tirmidhī’s own judgement “ḥasan Ṣaḥīḥ” is never below ḥasan, and “gharīb” beside it means only that one route carries it. “Gharīb” alone, or “ḥasan gharīb”, is a prompt to look at the chain itself.")),
            .versus(ArticleVersus.Side("With two chains", caption: "On Ibn Ḥajar’s reading, “ḥasan Ṣaḥīḥ” means **ḥasan by one** chain and **Ṣaḥīḥ by the other**."), ArticleVersus.Side("With one chain", caption: "The critics **hesitated between the two grades**, and at-Tirmidhī gives both."), quranic: false),
            .door(.article("HadithScienceGradesView")),
        ]),
        ArticleSection("COMMON QUESTIONS", only: .long, [
            .markdown("**Is a mawqūf report a weak hadith?**"),
            .text("No. Mawqūf names the speaker, not the strength. A Companion’s saying can reach us through a flawless chain, and it is then a Ṣaḥīḥ mawqūf: a certain report of what that Companion said. It is not quoted as the Prophet’s word, but the scholars have always given the Companions’ words great weight in explaining the Quran and the Sunnah."),
            .markdown("**Does gharīb mean weak?**"),
            .text("No. Gharīb counts routes; it does not grade them. The hadith of intentions is gharīb at its first four levels and is among the most certain hadiths there are. When at-Tirmidhī says “gharīb” alone, though, he often means that he knows the report through one route only and that route is not strong, so the word is a reason to look closer."),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("The vocabulary of hadith answers a handful of questions about every report: whose words it ends with, whether its chain is whole and how long it is, how many carried it, what grade the critics gave it, whether anyone else carried it, what defect may hide in it, and how each narrator received it. Every term is a short answer to one of those questions. Once they are learned, a grading note in any book reads as plainly as a sentence."),
        ]),
    ]
}

struct HadithScienceBreaksView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "HadithScienceBreaksView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("When the Chain Breaks")
        .englishArticle().selectableArticleList(article: "HadithScienceBreaksView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: a chain can fail at any link, and the hadith scholars named each gap by where it falls. A chain cut at the collector’s end is muʿallaq; a Successor quoting the Prophet Muḥammad (peace and blessings be upon him) with no Companion named is mursal; one man missing lower down is munqaṭiʿ, and two in a row muʿḍal. Harder to see are the hidden breaks: tadlīs, where a narrator passes over the man he really heard from, and the hidden mursal, a report from a contemporary he never met. This chapter explains each, how the critics found them, and why the chains of the two Ṣaḥīḥs are known to be whole."),
        ]),
        ArticleSection("WHERE THE GAP FALLS", [
            .text("A connected chain is the first condition of a Ṣaḥīḥ hadith, so the critics needed to know exactly where a chain could break and what each kind of break did to it. Ibn Hājar (may Allah have mercy on him) set the visible gaps out by position in Nukhbat al-Fikar, and their names follow the chain from the collector down to the Prophet (peace be upon him):"),
            .chain([
                ArticleChainLink("The collector", "Al-Bukhārī, Muslim, Abū Dāwūd and the rest"),
                ArticleChainLink("The top of the chain", "One or more men dropped at the collector’s end: muʿallaq"),
                ArticleChainLink("The middle of the chain", "One man dropped: munqaṭiʿ. Two or more in a row: muʿḍal"),
                ArticleChainLink("The Successor", "Quotes the Prophet with the Companion dropped: mursal"),
                ArticleChainLink("The Companion", "Heard the Prophet ﷺ"),
                ArticleChainLink("The Prophet ﷺ"),
            ], caption: "Where each visible gap falls, from the collector down"),
            .text("These are the visible breaks, known from history: the narrator was born after his source died, or lived in another land and never travelled to him, or the critics state plainly that he did not hear from him. Then there are hidden breaks, where both men lived at the same time and the chain looks whole. Both kinds were found by checking lives and comparing chains."),
            .longOnly(.text("Checking lives was everyday work. A blind man, Abū Dāwūd al-Aʿmā, came to Baṣrah claiming to narrate from Companions who had fought at Badr. Qatādah knew where he had really been:")),
            .longOnly(.hadith("muslim:64", cite: "Muqaddimah of Ṣaḥīḥ Muslim 64", arabic: 22...68, english: [0...90])),
            .longOnly(.text("Qatādah’s answer was a matter of dates. If the two greatest Successors of Baṣrah and Madinah had heard directly from only one veteran of Badr between them, a man who had been begging in the streets before the great plague could not have met eighteen.")),
        ]),
        ArticleSection("AL-BUKHĀRĪ'S SUSPENDED REPORTS", [
            .markdown("A **muʿallaq** (مُعَلَّق), “suspended”, report has its chain cut at the collector’s end: he quotes a teacher’s teacher, a Companion or the Prophet himself without the men in between, like a lamp hung from the ceiling with nothing beneath it. Al-Bukhārī uses such reports constantly in his chapter headings, to state a ruling, to explain a word, or to point to a hadith he gives in full elsewhere. They are not among his numbered, connected hadiths, and Ibn aṣ-Ṣalāh drew the rule for reading them from the verb al-Bukhārī chose:"),
            .step("1. **Stated firmly.** When he writes “so-and-so said”, “mentioned” or “narrated”, in the active voice, he vouches for the report as far as the man he names. What lies beyond that man still has to be examined."),
            .step("2. **Stated softly.** When he writes “it is mentioned”, “it is narrated” or “it is said”, in the passive, he does not vouch for it. Some of these are Ṣaḥīḥ and many are not, and sometimes he says so himself."),
            .longOnly(.text("Both kinds appear in his book. Heading a chapter on bathing alone, he states firmly that Bahz ibn Ḥakīm narrated, from his father, from his grandfather, that the Prophet said Allah is more deserving of modesty than people. Bahz’s chain was not of al-Bukhārī’s highest standard, so he did not make it one of his connected hadiths, but stating it firmly vouches for it as far as Bahz. Abū Dāwūd gives it connected:")),
            .longOnly(.hadith("abudawud:4017", cite: "Sunan Abī Dāwūd 4017; graded ḥasan by al-Albānī", arabic: 74...86, english: [80...104])),
            .longOnly(.text("And heading a chapter on the imām staying in his place after the prayer, he writes softly that it is mentioned from Abū Hurayrah (may Allah be pleased with him) that the Prophet forbade the imām to pray his voluntary prayer in the same spot, and adds a judgement of his own: “and it is not authentic.”")),
            .longOnly(.text("Ibn Ḥajar counted 1,341 such reports in the Ṣaḥīḥ, nearly all of them given with full chains elsewhere in the book; only about 160 are not connected anywhere in it. He then searched the other collections for every one of them and published their chains in a book of its own, Taghlīq at-Taʿlīq, “closing the suspension”.")),
            .longOnly(.stats([
                ArticleStat("1,341", "suspended reports in the Ṣaḥīḥ"),
                ArticleStat("~160", "not connected anywhere in it"),
            ])),
            .longOnly(.markdown("One report that looks suspended became famous through an argument. Al-Bukhārī opens the hadith of the musical instruments with **“and Hishām ibn ʿAmmār said”**, not “narrated to us”:")),
            .longOnly(.hadith("bukhari:5590", cite: "Ṣaḥīḥ al-Bukhārī 5590", arabic: 48...56, english: [7...38])),
            .longOnly(.text("Ibn Ḥazm (may Allah have mercy on him) declared it broken between al-Bukhārī and Hishām and rejected it. The scholars of hadith did not accept that. Hishām ibn ʿAmmār was one of al-Bukhārī’s own teachers, and Ibn aṣ-Ṣalāh explained that when a narrator says “so-and-so said” of a teacher he met, and he is not known for concealing his sources, it has the force of “from”, which is connected. Ibn Ḥajar gave the chains through which others heard it from Hishām directly, and Abū Dāwūd narrates the same hadith, in a shorter wording, through a chain that meets al-Bukhārī’s above Hishām (Sunan Abī Dāwūd 4039). Ibn al-Qayyim and, in our time, al-Albānī answered Ibn Ḥazm at length, and the hadith stands.")),
            .longOnly(.hadith("abudawud:4039", cite: "Sunan Abī Dāwūd 4039; graded Ṣaḥīḥ by al-Albānī", arabic: 51...72, english: [27...53])),
            .shortOnly(.text("Ibn Ḥajar counted 1,341 such reports in the Ṣaḥīḥ, nearly all of them given with full chains elsewhere in the book; only about 160 are not connected anywhere in it.")),
        ]),
        ArticleSection("MURSAL: THE MISSING COMPANION", [
            .root("mursal"),
            .markdown("A **mursal** (مُرسَل), “let loose”, report is one in which a Successor says “the Messenger of Allah said” without naming the Companion he heard it from. If the missing man were certainly a Companion, nothing would be lost, since the Companions are all upright. The difficulty is that he may not be: Successors narrated from other Successors, some of them weak, and a single gap can hide more than one man."),
            .longOnly(.text("The early scholars did not treat it alike. Abū Dāwūd wrote in his letter to the people of Makkah that the scholars of the past, such as Sufyān ath-Thawrī, Mālik and al-Awzāʿī, used the mursal as proof until ash-Shāfiʿī spoke against it, and Aḥmad followed him. Abū Ḥanīfah and Mālik and their schools accepted the mursal of a trustworthy Successor. Aḥmad, in the account Ibn al-Qayyim gives of his principles, would act on a mursal or a lightly weak report when nothing stronger contradicted it, and put it before analogy.")),
            .longOnly(.text("Ash-Shāfiʿī (may Allah have mercy on him) set out in ar-Risālah when he would accept one. The Successor had to be one of the senior Successors who met many Companions, and his report had to be supported by one of four things:")),
            .longOnly(.checklist(["A **connected chain** with the same meaning, by another route", "Another **mursal** from a Successor who learned from different teachers", "The **saying of a Companion** that agrees with it", "The **verdict of most scholars** in agreement with it"], title: "Ash-Shāfiʿī’s Supports for a Mursal", icon: "checkmark.seal.fill")),
            .longOnly(.text("He set conditions on the man himself as well: when he names his sources, he names no one unknown or disliked, and when he narrates alongside the memorizers, he does not contradict them. The view that settled among the critics was stricter still, and Muslim (may Allah have mercy on him) stated it in the introduction to his Ṣaḥīḥ:")),
            .shortOnly(.text("The early scholars did not treat it alike. Abū Ḥanīfah and Mālik and their schools accepted the mursal of a trustworthy Successor, and ash-Shāfiʿī accepted it only from a senior Successor whose report was supported. The view that settled among the critics was stricter still, and Muslim (may Allah have mercy on him) stated it in the introduction to his Ṣaḥīḥ:")),
            .quote(text: "“The mursal report, in the foundation of our view and the view of those who know the reports, is not a proof.” (Muslim, the Muqaddimah of his Ṣaḥīḥ, 1/29).", arabic: "وَالمُرسَلُ مِنَ الرِّوَايَاتِ فِي أَصلِ قَولِنَا وَقَولِ أَهلِ العِلمِ بِالأَخبَارِ لَيسَ بِحُجَّةٍ", dimmed: true),
            .longOnly(.text("Ibn aṣ-Ṣalāh records the same as the view of the great majority of the memorizers of hadith. Not all mursal reports are equal, though. Those of Saʿīd ibn al-Musayyib (d. 94 AH) were searched and found connected elsewhere, and ash-Shāfiʿī spoke well of them. Those of al-Ḥasan al-Baṣrī and ʿAṭāʾ were held among the weakest, because, as Aḥmad is reported to have said, they took from everyone.")),
            .table("How the scholars treated the mursal", columns: ["Who", "Their view"], rows: [
                ["Abū Ḥanīfah and Mālik", "Accepted the mursal of a trustworthy Successor"],
                ["Ash-Shāfiʿī", "Only from a senior Successor whose report was supported"],
                ["Muslim and the critics", "The mursal report is not a proof"],
            ]),
            .longOnly(.markdown("**The mursal of a Companion** is a different case, and the scholars accept it. A young Companion often narrated what happened before he was old enough to witness it, having heard it from the Prophet or from another Companion. ʿĀʾishah (may Allah be pleased with her) describes the first revelation in the cave of Ḥirāʾ, which came before she was born (Ṣaḥīḥ al-Bukhārī 3). The man she does not name is the Prophet himself or a Companion, and either way the chain loses nothing.")),
            .longOnly(.hadith("bukhari:3", cite: "Ṣaḥīḥ al-Bukhārī 3", arabic: 20...68, english: [0...61])),
            .longOnly(.text("Two books were written on this question alone: al-Marāsīl of Abū Dāwūd, which gathers mursal reports, and al-Marāsīl of Ibn Abī Ḥātim, which records which narrators did and did not hear from which.")),
            .shortOnly(.markdown("**The mursal of a Companion** is a different case, and the scholars accept it. The man he does not name is the Prophet himself or another Companion, and either way the chain loses nothing.")),
        ]),
        ArticleSection("MUNQAṬIʿ AND MUʿḌAL", [
            .markdown("When the gap lies lower in the chain, the names change. **Munqaṭiʿ** (مُنقَطِع), “broken”, is a chain with one man missing somewhere after the Companion, or at several points that are not next to each other. **Muʿḍal** (مُعضَل), “made difficult”, has two or more missing in a row, and the critics counted it worse than a single break: the more men are missing, the less can be known about them."),
            .longOnly(.text("A common munqaṭiʿ is a son narrating from a father he did not hear from. Abū ʿUbaydah, the son of ʿAbdullāh ibn Masʿūd (may Allah be pleased with him), narrated a great deal from his father, and at-Tirmidhī repeatedly notes after such reports that Abū ʿUbaydah did not hear from him; he was a small boy when his father died. The chain names every man, and still has a gap.")),
            .longOnly(.text("Mālik’s Muwaṭṭaʾ has the classic muʿḍal. Mālik writes that it reached him that Abū Hurayrah (may Allah be pleased with him) said the Messenger of Allah said: the slave is owed his food and clothing, and is not burdened with more work than he can bear. Between Mālik and Abū Hurayrah two men are missing. Outside the Muwaṭṭaʾ the chain is known: Mālik had it from Muḥammad ibn ʿAjlān, from his father al-ʿAjlān, from Abū Hurayrah, and Muslim has it through another student of al-ʿAjlān:")),
            .longOnly(.hadith("muslim:1662", cite: "Ṣaḥīḥ Muslim 1662", arabic: 38...47, english: [0...20])),
            .longOnly(.text("This is why a broken chain is not the end of the inquiry. The break makes that chain weak, and the critic then searches for the same report through a whole one. Ibn ʿAbd al-Barr found connected chains for all of Mālik’s “it reached me” reports in the Muwaṭṭaʾ except four, and Ibn aṣ-Ṣalāh later wrote a short work connecting those four as well.")),
            .shortOnly(.text("A broken chain is not the end of the inquiry. The break makes that chain weak, and the critic then searches for the same report through a whole one.")),
            .figure("chainCuts"),
        ]),
        ArticleSection("TADLĪS: CONCEALING THE MAN BETWEEN", [
            .root("tadlis"),
            .markdown("**Tadlīs** (تَدلِيس) comes from dalas, the dimness of dusk, and means obscuring a flaw, as a seller hides a defect in his goods. In a chain it means that a narrator conceals whom he really heard a report from. It is not a lie, because he never says “I heard” when he did not; he uses a word that could mean hearing and lets the listener assume. But it hides a gap, and the scholars described three main kinds:"),
            .step("1. **Tadlīs al-isnād.** A narrator reports from a teacher he did meet something he did not hear from him, with “from” or “said”, dropping the man in between. This is the common kind, and what the word usually means."),
            .step("2. **Tadlīs at-taswiyah**, “levelling”. He drops not his own teacher but a weak man further up, between two trustworthy men who met each other, so that the whole chain looks sound. It is the worst kind, because it hides the defect from everyone after him. Al-Walīd ibn Muslim and Baqiyyah ibn al-Walīd were known for it."),
            .step("3. **Tadlīs ash-shuyūkh**, “of teachers”. He names his source, but by an unfamiliar name, kunyah or place, so that no one recognises a weak man."),
            .tree("Tadlīs", note: "A narrator conceals whom he really heard a report from", branches: [
                ArticleBranch("Tadlīs al-isnād", "He reports from a teacher he did meet something he did not hear from him, dropping the man in between. The common kind."),
                ArticleBranch("Tadlīs at-taswiyah", "“Levelling”: he drops a weak man further up, between two trustworthy men who met each other. The worst kind."),
                ArticleBranch("Tadlīs ash-shuyūkh", "“Of teachers”: he names his source by an unfamiliar name, kunyah or place, so that no one recognises a weak man."),
            ]),
            .longOnly(.text("ʿAbdullāh ibn al-Mubārak (may Allah have mercy on him) described the third kind exactly, speaking of Baqiyyah:")),
            .longOnly(.hadith("muslim:81", cite: "Muqaddimah of Ṣaḥīḥ Muslim 81", arabic: 15...36, english: [26...95])),
            .longOnly(.text("ʿAbd al-Quddūs was a man Ibn al-Mubārak called a liar to his face (Muqaddimah of Ṣaḥīḥ Muslim 82). Behind a harmless kunyah, Baqiyyah had been passing on a liar’s reports. Hence the advice Muslim records from Abū Isḥāq al-Fazārī: write from Baqiyyah what he narrates from well-known men, and not what he narrates from unknown ones (Muqaddimah of Ṣaḥīḥ Muslim 80).")),
            .longOnly(.text("Shuʿbah was the fiercest enemy of tadlīs, and al-Khaṭīb al-Baghdādī relates that he called it the brother of lying. A narrator who openly claimed to have heard what he had not was no mudallis but a liar, and Ayyūb as-Sakhtiyānī, who almost never spoke ill of anyone, dismissed a man for exactly that:")),
            .longOnly(.hadith("muslim:#7429", cite: "Muqaddimah of Ṣaḥīḥ Muslim 62", arabic: 14...44, english: [0...51])),
            .text("The rule for a mudallis followed from all this: his report is accepted where he clearly says he heard it, with “narrated to me” or “I heard”, and held back where he says only “from”."),
            .shortOnly(.text("Some of the greatest narrators did it now and then, so the critics did not reject every mudallis. They measured how often each did it and from whom, and Ibn Ḥajar sorted them into five ranks, from those who did it so rarely that their reports are treated as connected, to those weakened for another reason besides.")),
        ]),
        ArticleSection("THE KNOWN MUDALLISŪN", only: .long, [
            .text("Tadlīs was not rare, and some of the greatest narrators did it now and then, usually to shorten a chain or to pass over a contemporary. So the critics did not reject every mudallis. They measured how often each did it and from whom, and Ibn Ḥajar’s Ṭabaqāt al-Mudallisīn sorts them into five ranks:"),
            .step("1. **Those who did it very rarely**, like Yaḥyā ibn Saʿīd al-Anṣārī. Their reports are treated as connected."),
            .step("2. **Those whose tadlīs the imāms bore**, because they were great imāms who did it seldom beside all they narrated, like Sufyān ath-Thawrī, or did it only from trustworthy men, like Sufyān ibn ʿUyaynah. The Ṣaḥīḥs narrate from them freely."),
            .step("3. **Those who did it often**, so that the imāms took as proof only what they stated they had heard, like Abū az-Zubayr al-Makkī."),
            .step("4. **Those agreed to be unusable unless they state their hearing**, because they concealed weak and unknown men, like Baqiyyah ibn al-Walīd."),
            .step("5. **Those weakened for another reason** besides tadlīs, like ʿAbdullāh ibn Lahīʿah, whose reports are weak even when he says “narrated to us”."),
            .table("Ibn Ḥajar’s five ranks of mudallisūn", columns: ["Rank", "Who they are", "Their reports"], rows: [
                ["1", "Did it very rarely, like Yaḥyā ibn Saʿīd al-Anṣārī", "Treated as connected"],
                ["2", "Did it seldom, like Sufyān ath-Thawrī, or only from trustworthy men, like Sufyān ibn ʿUyaynah", "The Ṣaḥīḥs narrate from them freely"],
                ["3", "Did it often, like Abū az-Zubayr al-Makkī", "Proof only where they stated they had heard"],
                ["4", "Concealed weak and unknown men, like Baqiyyah ibn al-Walīd", "Unusable unless they state their hearing"],
                ["5", "Weakened for another reason, like ʿAbdullāh ibn Lahīʿah", "Weak even with “narrated to us”"],
            ]),
            .text("Other names recur in every discussion of the subject: Qatādah, al-Aʿmash, Abū Isḥāq as-Sabīʿī, Hushaym ibn Bashīr, Ibn Jurayj, and Muḥammad ibn Isḥāq, the author of the Sīrah, whom Ibn Ḥajar sums up in Taqrīb at-Tahdhīb as “truthful, practises tadlīs”. Ibn Isḥāq’s reports are taken as ḥasan where he says “narrated to me”, and examined where he says “from”."),
        ]),
        ArticleSection("ʿANʿANAH AND THE HIDDEN BREAK", [
            .markdown("A chain linked by “from” is said to have **ʿanʿanah** (عَنعَنَة). From a trustworthy narrator who is not a mudallis, the scholars agree that it is read as hearing, provided the two men could have met. How sure must we be that they met? Here al-Bukhārī and Muslim differed."),
            .longOnly(.text("Al-Bukhārī, following his teacher ʿAlī ibn al-Madīnī, required evidence that the two had met at least once; after that, every “from” between them was read as hearing. Muslim, in the introduction to his Ṣaḥīḥ, argued at length against making this a condition. He held that the report of a trustworthy narrator from a contemporary he could have met is connected unless there is clear evidence that he did not hear from him, and that the Salaf had accepted such chains without asking for proof of a meeting. Most later scholars preferred al-Bukhārī’s stricter condition, and it is one reason his book is ranked first.")),
            .versus(ArticleVersus.Side("Muslim", caption: "A trustworthy narrator’s “from” a contemporary he **could have met** is connected, unless clear evidence shows he did not hear from him."), ArticleVersus.Side("Al-Bukhārī", caption: "“From” is read as hearing only with evidence that the two **had met at least once**. Most later scholars preferred this stricter condition."), quranic: false),
            .longOnly(.markdown("The question matters because of the **mursal khafī** (مُرسَل خَفِيّ), the hidden mursal: a narrator reports with “from” from a contemporary he never actually met. Unlike tadlīs, there was no meeting at all; the two simply lived at the same time. It is found through a critic’s statement that one did not hear from the other, a route that shows a man between them, or the narrator’s own admission. Most of the critics held, for example, that al-Ḥasan al-Baṣrī did not hear from Abū Hurayrah (may Allah be pleased with him), though the two were contemporaries.")),
            .longOnly(.text("The critics also confirmed hearing where it was doubted. Whether al-Ḥasan heard from Samurah ibn Jundub (may Allah be pleased with him) was debated, so when al-Bukhārī narrated the hadith of the ʿaqīqah, he added a short report proving that this hadith, at least, al-Ḥasan had heard:")),
            .longOnly(.hadith("bukhari:5472", cite: "Ṣaḥīḥ al-Bukhārī 5472", arabic: 56...71, english: [32...57])),
            .shortOnly(.text("Al-Bukhārī required evidence that the two had met at least once; Muslim held that the report of a trustworthy narrator from a contemporary he could have met is connected unless there is clear evidence that he did not hear from him. Most later scholars preferred al-Bukhārī’s stricter condition, and it is one reason his book is ranked first.")),
            .shortOnly(.markdown("The question matters because of the **mursal khafī** (مُرسَل خَفِيّ), the hidden mursal: a narrator reports with “from” from a contemporary he never actually met. It is found through a critic’s statement that one did not hear from the other, a route that shows a man between them, or the narrator’s own admission.")),
            .figure("fromAsk"),
        ]),
        ArticleSection("WHY THE ṢAḤĪḤAYN'S CHAINS ARE WHOLE", [
            .longOnly(.text("Both Ṣaḥīḥs contain reports from mudallisūn linked only by “from”, and the scholars did not leave this as an open question. Ibn aṣ-Ṣalāh and an-Nawawī state the rule: what the two Ṣaḥīḥs narrate from a mudallis with “from” is known, through other routes, to have been heard. The two collectors chose such reports knowing them to be connected, and later scholars showed it case by case:")),
            .longOnly(.bullet("**The careful student.** Shuʿbah is reported to have said that he had spared his students the tadlīs of three men, al-Aʿmash, Abū Isḥāq and Qatādah, because he took from them only what they had heard. Their reports through Shuʿbah are treated as heard.")),
            .longOnly(.bullet("**The marked pages.** Al-Layth ibn Saʿd received two books from Abū az-Zubayr and asked whether he had heard all of it from Jābir (may Allah be pleased with him). Abū az-Zubayr said he had heard some and been told the rest, and at al-Layth’s request he marked what he had heard. Al-Layth’s reports from Abū az-Zubayr from Jābir are therefore heard.")),
            .longOnly(.bullet("**The parallel books.** Scholars such as Abū ʿAwānah, al-Ismāʿīlī and Abū Nuʿaym compiled mustakhrajāt, narrating the hadiths of the Ṣaḥīḥayn again through their own chains. Again and again these chains show the mudallis saying “narrated to us” where the Ṣaḥīḥ has “from”.")),
            .longOnly(.text("Ibn Ḥajar and others traced this evidence report by report. Later scholars, al-Albānī among them, examined one by one a small number of Abū az-Zubayr’s reports in Muslim that come through students other than al-Layth, but the principle held, and it is one reason the scholars of the Sunnah receive the chains of the two Ṣaḥīḥs as connected.")),
            .shortOnly(.text("Both Ṣaḥīḥs contain reports from mudallisūn linked only by “from”. Ibn aṣ-Ṣalāh and an-Nawawī state the rule: what the two Ṣaḥīḥs narrate from a mudallis with “from” is known, through other routes, to have been heard. Later scholars showed it case by case, through careful students like Shuʿbah, who took from certain mudallisūn only what they had heard, and through the mustakhrajāt, which narrate the hadiths of the Ṣaḥīḥayn again through their own chains and show the mudallis saying “narrated to us” where the Ṣaḥīḥ has “from”.")),
            .door(.article("HadithPreservationView")),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("A chain can break where anyone can see it, at the top, the bottom or the middle, or where only a specialist can, behind a word like “from”. The scholars named every kind of break and set a rule for each, and then did the slower work: searching for whole chains to replace broken ones, recording who heard from whom, and testing the mudallisūn report by report. A break weakens the chain it is found in; it does not end the search for the hadith."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .term("Muʿallaq", arabic: "مُعَلَّق", meaning: "**Suspended**: a chain with one or more men dropped at the collector’s end. In al-Bukhārī’s headings, a firm verb vouches for it as far as the man named; a passive verb does not."),
            .term("Mursal", arabic: "مُرسَل", meaning: "A Successor’s report from the Prophet ﷺ with the Companion **left out**. Weak in the view the critics settled on, unless supported; a Companion’s mursal is accepted."),
            .term("Muʿḍal", arabic: "مُعضَل", meaning: "A chain with **two or more men missing in a row**. A single missing man, or gaps that are not adjacent, make it munqaṭiʿ."),
            .term("Tadlīs", arabic: "تَدلِيس", meaning: "**Concealing** a gap with a word that could mean hearing, such as “from”. Its narrator, the mudallis, is accepted only where he states that he heard."),
            .term("Mustakhraj", arabic: "مُستَخرَج", meaning: "A book that narrates the hadiths of another collection again **through its compiler’s own chains**, often showing hearing where the original has “from”."),
        ]),
    ]
}

struct HadithScienceRijalView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "HadithScienceRijalView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("The Narrators and Their Critics")
        .englishArticle().selectableArticleList(article: "HadithScienceRijalView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: a chain is only as strong as its weakest man, so the hadith scholars built a science of the men themselves. Every narrator had to be upright in his religion and precise in what he carried. The critics tested both, spoke openly about what they found because the religion depended on it, ranked every narrator on a scale from the Companions down to the forgers, and wrote their verdicts into great dictionaries of narrators. They also bound themselves by rules, so that an unexplained remark, a rivalry or a difference of school could not decide a man’s standing."),
            .root("jarh"),
            .figure("hadithSpread"),
        ]),
        ArticleSection("TWO QUALITIES IN EVERY NARRATOR", [
            .text("The Quran gives the starting point: news is weighed by the one who brings it."),
            .ayah("49:6"),
            .markdown("From that command the critics drew two questions about every narrator. Is he **upright**, with ʿadālah (عَدَالَة): a Muslim of sound religion and decent conduct who does not lie? And is he **precise**, with Ḍabṭ (ضَبط): does he keep what he heard exactly, in his memory or in a guarded book? The first is a question of character, the second of skill, and a narrator could pass one and fail the other."),
            .versus(ArticleVersus.Side("Upright", arabic: "عَدَالَة", caption: "ʿAdālah: a Muslim of **sound religion and decent conduct** who does not lie. A question of character."), ArticleVersus.Side("Precise", arabic: "ضَبط", caption: "Ḍabṭ: he **keeps what he heard exactly**, in his memory or in a guarded book. A question of skill."), quranic: false),
            .longOnly(.text("Uprightness was judged by what could be seen, as ʿUmar ibn al-Khaṭṭāb (may Allah be pleased with him) laid down once revelation had ended:")),
            .longOnly(.hadith("bukhari:2641", cite: "Ṣaḥīḥ al-Bukhārī 2641", arabic: 32...84, english: [0...101])),
            .text("Precision was a separate test, and the critics were blunt that piety did not pass it. Abū az-Zinād, one of the jurists of Madinah, said:"),
            .hadith("muslim:30", cite: "Muqaddimah of Ṣaḥīḥ Muslim 30", arabic: 14...27, english: [0...28]),
            .longOnly(.text("Yaḥyā ibn Saʿīd al-Qaṭṭān (may Allah have mercy on him) put it more sharply still, and Muslim explained what he meant:")),
            .longOnly(.hadith("muslim:#7407", cite: "Muqaddimah of Ṣaḥīḥ Muslim 40", arabic: 18...65, english: [0...14, 62...79])),
            .longOnly(.text("The pious men he meant were not liars. They were careless, repeating what they heard without checking it, and their mistakes travelled under the cover of their good name. A man could be a saint and still not be a narrator.")),
            .shortOnly(.text("A man could be a saint and still not be a narrator.")),
            .figure("twoQualities"),
        ]),
        ArticleSection("SPEAKING ABOUT MEN IS A DUTY", [
            .text("The Prophet Muḥammad (peace and blessings be upon him) said that passing on everything one hears is lie enough:"),
            .hadith("muslim:5", cite: "Muqaddimah of Ṣaḥīḥ Muslim 5", arabic: 40...47, english: [36...49]),
            .text("If no one may pass on everything he hears, someone has to say whose reports may be passed on, and the imāms of the second century treated that as an obligation. Yaḥyā al-Qaṭṭān asked four of them what he should say when asked about an unreliable narrator:"),
            .hadith("muslim:35", cite: "Muqaddimah of Ṣaḥīḥ Muslim 35", arabic: 12...36, english: [0...38]),
            .longOnly(.text("When a listener once objected that such a verdict was backbiting, Ismāʿīl ibn ʿUlayyah answered him:")),
            .longOnly(.hadith("muslim:84", cite: "Muqaddimah of Ṣaḥīḥ Muslim 84", arabic: 12...25, english: [0...44])),
            .longOnly(.text("The scholars found their warrant in the Sunnah. The Prophet (peace be upon him) warned ʿĀʾishah (may Allah be pleased with her) about a man’s character before receiving him courteously, and al-Bukhārī placed the hadith in a chapter on what is permitted of speaking about people of corruption and suspicion:")),
            .longOnly(.hadith("bukhari:6054", cite: "Ṣaḥīḥ al-Bukhārī 6054", arabic: 34...41, english: [14...28])),
            .longOnly(.text("Not even family was spared. Zayd ibn Abī Unaysah, a trustworthy narrator of al-Jazīrah, told students, “Do not take from my brother” (Muqaddimah of Ṣaḥīḥ Muslim 88), and another contemporary said plainly that the brother, Yaḥyā, was a liar. ʿAlī ibn al-Madīnī, asked about his own father, is reported to have answered that this was religion: his father was weak. And when Yaḥyā al-Qaṭṭān was asked whether he feared that the men he had abandoned would be his opponents before Allah, he is reported to have said he would rather have them as opponents than the Prophet, asking him why he had not defended his hadith from lies.")),
        ]),
        ArticleSection("HOW A NARRATOR WAS TESTED", [
            .text("Uprightness was established by testimony. A narrator became known as trustworthy when critics who knew him declared him so, or when his standing was so widely known that no one needed to ask; Imām Aḥmad, asked about Isḥāq ibn Rāhawayh, is reported to have replied that the like of Isḥāq is not asked about. Precision was established by evidence, and the main evidence was comparison."),
            .longOnly(.text("A critic gathered what a narrator reported and set it beside what his fellow students reported from the same teachers. Where he agreed with them, at least in meaning, he was precise; where he often stood alone or contradicted them, he was not. Mālik (may Allah have mercy on him) applied this so strictly that his own book became his verdict:")),
            .longOnly(.hadith("muslim:85", cite: "Muqaddimah of Ṣaḥīḥ Muslim 85", arabic: 78...98, english: [106...144])),
            .longOnly(.text("Sometimes a teacher was tested to his face. Al-Khaṭīb al-Baghdādī relates that Yaḥyā ibn Maʿīn, travelling with Aḥmad ibn Ḥanbal, visited the Kufan scholar Abū Nuʿaym al-Faḍl ibn Dukayn and slipped into a page of his own hadiths some that were not his. Abū Nuʿaym caught every one, guessed who had done it, and kicked Ibn Maʿīn off the bench. Ibn Maʿīn said the kick was dearer to him than his journey: he had learned that Abū Nuʿaym was precise.")),
            .longOnly(.text("Shuʿbah tested reports against their sources. He had asked al-Ḥakam ibn ʿUtaybah whether the Prophet (peace be upon him) prayed over the martyrs of Uḥud, and al-Ḥakam said he did not. When al-Ḥasan ibn ʿUmārah later narrated from al-Ḥakam that he did, Shuʿbah knew which of them was lying, and he sent word that no one should narrate from him (Muqaddimah of Ṣaḥīḥ Muslim 74).")),
            .longOnly(.markdown("Memory could also change with age. A narrator whose memory failed late in life is **mukhtaliṭ** (مُختَلِط), “confused”, and the critics recorded who had heard from him before and who after. The early students of ʿAṭāʾ ibn as-Sāʾib, such as Sufyān ath-Thawrī and Shuʿbah, are accepted from him; those who came to him late are examined. ʿAbdullāh ibn Lahīʿah of Egypt lost his books in a fire, and the verdict of Ibn Hājar (may Allah have mercy on him) in the Taqrīb records the result: truthful, confused after his books burned, and the reports of Ibn al-Mubārak and Ibn Wahb from him sounder than others’.")),
            .shortOnly(.text("A critic gathered what a narrator reported and set it beside what his fellow students reported from the same teachers. Where he agreed with them, at least in meaning, he was precise; where he often stood alone or contradicted them, he was not.")),
        ]),
        ArticleSection("THE SCALE OF PRAISE AND CRITICISM", [
            .root("tadil"),
            .longOnly(.text("Once a critic had judged a man, he had to say so in words others would understand the same way. Ibn Abī Ḥātim (d. 327 AH) set out the first fixed scale in the introduction to al-Jarḥ wa-t-Taʿdīl, four ranks of praise and four of criticism, each with what it means for the narrator’s reports:")),
            .longOnly(.checklist(["**Thiqah**, or **mutqin thabt**: his hadith is used as proof", "**Ṣadūq**, “his place is truthfulness”, or “no harm in him”: written and examined", "**Shaykh**: written and examined, below the last", "**Ṣāliḥ al-hadith**: written, to be considered alongside others"], title: "Ibn Abī Ḥātim’s Ranks of Praise", icon: "hand.thumbsup.fill")),
            .longOnly(.checklist(["**Layyin al-hadith**, soft: written and examined, for consideration", "**Laysa bi-qawī**, not strong: as the last, but lower", "**Ḍaʿīf al-hadith**, weak: lower still, not thrown away but only considered", "**Matrūk**, **dhāhib al-hadith** or **kadhdhāb**: thrown away and not written"], title: "Ibn Abī Ḥātim’s Ranks of Criticism", icon: "hand.thumbsdown.fill")),
            .longOnly(.text("Later critics refined the scale, and the form most readers meet today is Ibn Ḥajar’s in the introduction to Taqrīb at-Tahdhīb, which gives each narrator of the six books one of twelve ranks:")),
            .longOnly(.step("1. **The Companions**, named as a rank only to honour them.")),
            .longOnly(.step("2. **Praise doubled**: a superlative such as “the most trustworthy of people”, or a repeated or paired word, such as “thiqah thiqah” or “thiqah Ḥāfiẓ”.")),
            .longOnly(.step("3. **A single word of praise**: thiqah, mutqin, thabt or ʿadl.")),
            .longOnly(.step("4. **Just below**: Ṣadūq, or “no harm in him”.")),
            .longOnly(.step("5. **Truthful with a weakness**: “truthful, poor memory”, “truthful, makes mistakes”, “changed at the end”; and here too the truthful accused of an innovation such as Shīʿism, qadar or irjāʾ.")),
            .longOnly(.step("6. **Few reports and nothing proven against him**: maqbūl, acceptable where another supports him, and otherwise soft.")),
            .longOnly(.step("7. **More than one narrated from him, and no one declared him trustworthy**: mastūr, or unknown in his condition.")),
            .longOnly(.step("8. **No reliable praise, and some criticism**, even unexplained: Ḍaʿīf.")),
            .longOnly(.step("9. **Only one narrated from him, and no one declared him trustworthy**: majhūl, unknown.")),
            .longOnly(.step("10. **Not trustworthy at all, and weakened for a defect**: matrūk, wāhī or sāqiṭ.")),
            .longOnly(.step("11. **Accused of lying.**")),
            .longOnly(.step("12. **Named a liar or a forger.**")),
            .shortOnly(.text("Once a critic had judged a man, he had to say so in words others would understand the same way. The scale most readers meet today is Ibn Ḥajar’s, in the introduction to Taqrīb at-Tahdhīb, which gives each narrator of the six books one of twelve ranks. After the Companions come praise doubled, such as “thiqah thiqah” (rank two), a single word of praise such as thiqah (three), and Ṣadūq, “truthful” (four); then the truthful with a weakness (five), the acceptable with few reports (six), and the narrator of unknown condition (seven); and below them the weak, the unknown, the abandoned, the accused and the named liar.")),
            .text("A one-line Taqrīb verdict is therefore a compressed judgement. Ranks two and three are the men of the Ṣaḥīḥ, four usually the men of the ḥasan, and from seven down a narrator cannot stand alone. When a modern grader writes that a chain is ḥasan because one of its men is Ṣadūq, this is the scale he is reading."),
            .table("Ibn Ḥajar’s twelve ranks of narrators", columns: ["Rank", "The narrator"], rows: [
                ["1", "The Companions"],
                ["2", "Praise doubled, such as “thiqah thiqah”"],
                ["3", "A single word of praise, such as thiqah"],
                ["4", "Ṣadūq, “truthful”"],
                ["5", "The truthful with a weakness"],
                ["6", "The acceptable, with few reports"],
                ["7", "The narrator of unknown condition"],
                ["8 to 12", "The weak, the unknown, the abandoned, the accused and the named liar"],
            ], note: "Ranks 2 and 3 are the men of the Ṣaḥīḥ, and 4 usually the men of the ḥasan. From 7 down a narrator cannot stand alone."),
            .figure("narratorRanks"),
        ]),
        ArticleSection("THE GREAT CRITICS", [
            .longOnly(.text("The science passed from teacher to student like the hadiths themselves, each generation of critics learning from the one before:")),
            .longOnly(.chain([
                ArticleChainLink("Shuʿbah ibn al-Ḥajjāj (d. 160 AH / 776–77 CE) and Mālik ibn Anas (d. 179 AH / 795 CE)", "The first to search out narrators in Iraq, and the strict examiner of Madinah"),
                ArticleChainLink("Yaḥyā ibn Saʿīd al-Qaṭṭān and ʿAbd ar-Raḥmān ibn Mahdī (both d. 198 AH / 813–14 CE)", "Shuʿbah’s students, the two pillars of criticism in Baṣrah"),
                ArticleChainLink("Yaḥyā ibn Maʿīn (d. 233 AH / 847–48 CE), ʿAlī ibn al-Madīnī (d. 234 AH / 848–49 CE) and Aḥmad ibn Ḥanbal (d. 241 AH / 855 CE)", "Their students, who set the verdicts down in words and books"),
                ArticleChainLink("Al-Bukhārī (d. 256 AH / 870 CE), Abū Zurʿah (d. 264 AH / 877–78 CE) and Abū Ḥātim (d. 277 AH / 890–91 CE)", "The students of those three"),
                ArticleChainLink("Muslim, Abū Dāwūd, at-Tirmidhī and an-Nasāʾī (d. 303 AH / 915 CE)", "The great compilers, critics in their own right"),
                ArticleChainLink("Ad-Dāraquṭnī (d. 385 AH / 995 CE)", "The master of hidden defects in the fourth century"),
            ], caption: "The critics, generation by generation")),
            .longOnly(.text("They did not all weigh alike, and the later scholars said so openly. Adh-Dhahabī (may Allah have mercy on him) divided the critics into three: the strict, quick to criticise and slow to praise, such as Yaḥyā ibn Maʿīn and Abū Ḥātim; the moderate and fair, such as al-Bukhārī, Aḥmad, Abū Zurʿah and Ibn ʿAdī; and the lenient, such as at-Tirmidhī and al-Ḥākim. The rule that follows is practical. When a strict critic praises a man, his praise is worth holding on to; when he alone criticises a man others praise, his criticism is examined. When a lenient critic declares a man trustworthy or a hadith Ṣaḥīḥ, the verdict needs support.")),
            .longOnly(.text("Ibn Ḥibbān’s book of trustworthy narrators, ath-Thiqāt, is the best-known case of leniency. He counted a narrator trustworthy until something was known against him, and so included many men known to almost no one, and the critics after him did not follow him in that.")),
            .longOnly(.text("The strictness was not personal. Shuʿbah once wrote to a student about a judge of Wāsiṭ: write nothing from him, and tear up my letter (Muqaddimah of Ṣaḥīḥ Muslim 72). The verdict was meant to protect the hadith and to go no further than it needed to.")),
            .shortOnly(.text("The critics did not all weigh alike. Adh-Dhahabī (may Allah have mercy on him) divided them into the strict, such as Yaḥyā ibn Maʿīn and Abū Ḥātim; the moderate, such as al-Bukhārī and Aḥmad; and the lenient, such as at-Tirmidhī and al-Ḥākim. When a strict critic praises a man, his praise is worth holding on to; when a lenient critic declares a man trustworthy or a hadith Ṣaḥīḥ, the verdict needs support.")),
            .tree("The critics", note: "Adh-Dhahabī divided them into three", branches: [
                ArticleBranch("The strict", "Such as Yaḥyā ibn Maʿīn and Abū Ḥātim. When a strict critic praises a man, his praise is worth holding on to."),
                ArticleBranch("The moderate", "Such as al-Bukhārī and Aḥmad."),
                ArticleBranch("The lenient", "Such as at-Tirmidhī and al-Ḥākim. When a lenient critic declares a man trustworthy or a hadith Ṣaḥīḥ, the verdict needs support."),
            ]),
        ]),
        ArticleSection("THE BOOKS OF THE NARRATORS", only: .long, [
            .text("The verdicts were collected into books of several kinds: histories of narrators by generation and city, such as al-Bukhārī’s at-Tārīkh al-Kabīr and the Ṭabaqāt of Ibn Saʿd; books of the trustworthy, such as those of al-ʿIjlī and Ibn Ḥibbān; books of the weak, such as those of al-ʿUqaylī and Ibn Ḥibbān’s al-Majrūḥīn; and the great works that set praise and criticism side by side, beginning with Ibn Abī Ḥātim’s al-Jarḥ wa-t-Taʿdīl, which gathers the verdicts of his father Abū Ḥātim, of Abū Zurʿah and of those before them. Two families of books then grew, each built on the one before it:"),
            .chain([
                ArticleChainLink("Al-Kamāl fī Asmāʾ ar-Rijāl", "ʿAbd al-Ghanī al-Maqdisī (d. 600 AH / 1203 CE): every narrator of the six books"),
                ArticleChainLink("Tahdhīb al-Kamāl", "Al-Mizzī (d. 742 AH / 1341 CE): corrected and greatly expanded, with each man’s teachers and students"),
                ArticleChainLink("Tahdhīb at-Tahdhīb", "Ibn Hājar (d. 852 AH / 1449 CE): abridged, with verdicts al-Mizzī left out"),
                ArticleChainLink("Taqrīb at-Tahdhīb", "Ibn Ḥajar: one line for each narrator, with his rank"),
            ], caption: "The narrators of the six books"),
            .chain([
                ArticleChainLink("Al-Kāmil fī Ḍuʿafāʾ ar-Rijāl", "Ibn ʿAdī (d. 365 AH / 975–76 CE): the criticised narrators, with the reports held against them"),
                ArticleChainLink("Mīzān al-Iʿtidāl", "Adh-Dhahabī (d. 748 AH / 1348 CE): everyone who was ever criticised, with a judgement on the criticism"),
                ArticleChainLink("Lisān al-Mīzān", "Ibn Ḥajar: the Mīzān’s men outside the six books, with additions"),
            ], caption: "The criticised narrators"),
            .text("Ibn ʿAdī’s method shows how the critics argued. Under each man he lists the reports he alone narrated or got wrong, so that the reader sees the evidence for the verdict and not only the verdict. A student today usually starts with a narrator’s single line in the Taqrīb, turns to Tahdhīb at-Tahdhīb or Tahdhīb al-Kamāl to see who said what about him, and to the Mīzān if he was ever criticised."),
        ]),
        ArticleSection("THE RULES THEY FOLLOWED", [
            .longOnly(.markdown("**Criticism must be explained.** Ibn aṣ-Ṣalāh set down the rule the critics practised: praise is accepted without its reasons, because they are many and hard to list, but criticism only with its reason stated, because people differ about what counts as a fault. Al-Khaṭīb al-Baghdādī relates that Shuʿbah was asked why he had left a certain man’s hadith and answered that he had seen him galloping on a horse, a reason no one else would accept. Where explained criticism meets general praise, the explained criticism wins, since the critic saw something the praiser missed; where unexplained criticism meets established praise, the praise stands.")),
            .shortOnly(.markdown("**Criticism must be explained.** Praise is accepted without its reasons, but criticism only with its reason stated, because people differ about what counts as a fault. Where explained criticism meets general praise, the explained criticism wins; where unexplained criticism meets established praise, the praise stands.")),
            .markdown("**Rivals are not believed against each other.** Contemporaries in the same city and the same field sometimes spoke harshly of one another, and adh-Dhahabī gave the rule for such words:"),
            .quote(text: "“The words of contemporaries about one another are not to be weighed, especially when it is clear that they come from enmity, from a difference of school, or from envy.” (adh-Dhahabī, Mīzān al-Iʿtidāl 1/111).", arabic: "كَلَامُ الأَقرَانِ بَعضِهِم فِي بَعضٍ لَا يُعبَأُ بِهِ، لَا سِيَّمَا إِذَا لَاحَ لَكَ أَنَّهُ لِعَدَاوَةٍ أَو لِمَذهَبٍ أَو لِحَسَدٍ", dimmed: true),
            .longOnly(.text("Mālik’s harsh words about Muḥammad ibn Isḥāq are the best-known case. The critics recorded them, weighed them against everything else known of Ibn Isḥāq, and settled where Ibn Ḥajar’s Taqrīb places him: the imām of the Prophet’s campaigns, truthful, practising tadlīs.")),
            .longOnly(.markdown("**Innovators are judged by their innovation and their honesty.** A narrator whose innovation amounts to disbelief is rejected outright. For lesser innovation, the view of most critics was that a truthful narrator is accepted if he does not call others to it, and Ibn Ḥajar added that the report must not support his innovation. Adh-Dhahabī, writing on the narrator Abān ibn Taghlib, distinguished the lighter Shīʿism of many early Kufans, who preferred ʿAlī (may Allah be pleased with him) without reviling anyone and whose reports, if dropped, would take much of the Sunnah with them, from the full rafḍ of those who revile Abū Bakr and ʿUmar (may Allah be pleased with them), whose reports are not taken. Belief and honesty went together, as Ayyūb as-Sakhtiyānī told a student who kept company with the Muʿtazilī ʿAmr ibn ʿUbayd:")),
            .longOnly(.hadith("muslim:#7437", cite: "Muqaddimah of Ṣaḥīḥ Muslim 70", arabic: 22...31, english: [0...17])),
            .longOnly(.text("The early critics abandoned Jābir al-Juʿfī once he made public his belief in the rajʿah, the return of ʿAlī before the Hour, though they had narrated from him before (Muqaddimah of Ṣaḥīḥ Muslim 54). Ash-Shāfiʿī is reported to have said that he had seen no people more given to false testimony than the Rāfiḍah, and the critics’ caution toward their reports follows from that.")),
            .shortOnly(.markdown("**Innovators are judged by their innovation and their honesty.** A narrator whose innovation amounts to disbelief is rejected outright. For lesser innovation, most critics accepted a truthful narrator who did not call others to it, provided the report did not support his innovation.")),
            .door(.article("BidahView")),
        ]),
        ArticleSection("THE COMPANIONS STAND ABOVE THE SCALE", [
            .text("One generation is not weighed at all. Ibn Ḥajar’s first rank is simply “the Companions”. Allah praised them and declared His pleasure with them:"),
            .ayah("9:100"),
            .longOnly(.text("And the Prophet (peace be upon him) called his own generation the best of people:")),
            .longOnly(.hadith("bukhari:2652", cite: "Ṣaḥīḥ al-Bukhārī 2652", arabic: 29...37, english: [4...23])),
            .longOnly(.text("Ibn aṣ-Ṣalāh and al-Khaṭīb al-Baghdādī report the agreement of the scholars that every Companion is upright, including those caught up in the strife between them, whose disputes the Ahl as-Sunnah leave to Allah while holding that each acted on his own judgement. So the critic’s work begins below the Companions. When a Successor says “a man from the Companions of the Prophet told me”, the missing name does no harm, because whoever he was, he was upright. That is why the books of criticism are filled with Successors and later men, and why no grading note ever reads “weak because of the Companion”.")),
            .shortOnly(.text("The scholars agree that every Companion is upright, including those caught up in the strife between them, whose disputes the Ahl as-Sunnah leave to Allah. So the critic’s work begins below the Companions, and no grading note ever reads “weak because of the Companion”.")),
            .door(.article("SahabahView")),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("The science of narrators asked two questions of every man in every chain: was he upright, and was he precise? The critics answered from his conduct, from comparing everything he narrated, and from tests of his memory and his books, and they spoke openly because a word about a narrator protects the words of the Prophet (peace be upon him). They fixed a scale so that a verdict meant the same thing in every city, wrote their verdicts into books still in print, and held themselves to rules about explanation, rivalry and innovation. Above the whole scale stand the Companions, whom Allah Himself declared upright."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .term("Thiqah", arabic: "ثِقَة", meaning: "**Trustworthy**: upright and fully precise. The narrator of the Ṣaḥīḥ hadith, and the third rank of Ibn Ḥajar’s scale."),
            .term("Ṣadūq", arabic: "صَدُوق", meaning: "**Truthful**: upright, with precision a little short of the thiqah. The usual narrator of the ḥasan hadith."),
            .term("Tazkiyah", arabic: "تَزكِيَة", meaning: "**Declaring a narrator upright**: the testimony of a critic who knew him, or the wide fame that makes testimony unnecessary."),
            .term("Jarḥ Mufassar", arabic: "جَرح مُفَسَّر", meaning: "**Explained criticism**: a verdict against a narrator that states its reason. It outweighs general praise; unexplained criticism does not outweigh established praise."),
            .term("Mukhtaliṭ", arabic: "مُختَلِط", meaning: "A narrator whose memory **became confused** late in life. What students heard from him before the change is accepted; what they heard after is examined."),
        ]),
    ]
}

struct HadithScienceAhadView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "HadithScienceAhadView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Mutawaatir, AaHaad and Belief")
        .englishArticle().selectableArticleList(article: "HadithScienceAhadView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: a mutawātir report is carried at every stage by so many that a shared lie is impossible; every other report is āḥād, however sound. The Companions and the imāms after them acted on a sound āḥād report in belief and in law alike: the Prophet Muḥammad (peace and blessings be upon him) sent single men to teach tawḥīd, and whole congregations turned their qiblah on one man’s word. Later theologians of the kalām schools held that such reports give only probability and kept them out of creed. The scholars of the Sunnah answered them from the Quran, the Sunnah and the practice of the Companions, and held that a sound report the Ummah has received, above all in the two Ṣaḥīḥs, yields knowledge."),
            .root("ahad"),
            .figure("ahadLadder"),
        ]),
        ArticleSection("TWO KINDS OF REPORT", [
            .text("Every report the Muslims hold from the Prophet (peace be upon him) reached them in one of two ways. Either it was carried by such numbers that its truth is beyond doubt for anyone who hears it, or it was carried by fewer, and its truth rests on the men who carried it."),
            .longOnly(.markdown("Ibn Hājar (may Allah have mercy on him) listed the conditions of the first kind, the **mutawātir** (مُتَوَاتِر), in Nuzhat an-Naẓar: a great number, so many that custom rules out their agreeing on a lie or falling into the same error by chance; that number at every level of the chain, first to last; a report resting on what they perceived, what they heard or saw, not on reasoning; and certainty produced in the one who hears it. No fixed number makes a report mutawātir. Some named four, five, ten, forty or seventy, and Ibn Ḥajar rejected them all: the test is the certainty, not the count.")),
            .shortOnly(.markdown("The first kind is the **mutawātir** (مُتَوَاتِر): a report carried at every level of its chain by so many that custom rules out their agreeing on a lie or falling into the same error by chance, resting on what they heard or saw. No fixed number makes a report mutawātir; the test is the certainty, not the count.")),
            .longOnly(.checklist([
                "**A great number**: so many that custom rules out their agreeing on a lie or falling into the same error by chance",
                "**That number at every level** of the chain, first to last",
                "**Resting on what they perceived**, what they heard or saw, not on reasoning",
                "**Certainty** produced in the one who hears it",
            ], title: "Ibn Ḥajar’s conditions of the mutawātir")),
            .markdown("Everything else is **āḥād** (آحَاد), “of ones”, even a report carried by several at every level. The word is the plural of **aḥad** (أَحَد), one, which is why it is written with two long vowels. Āḥād is not a grade. A report is āḥād and Ṣaḥīḥ, or āḥād and Ḍaʿīf, and most of the Sunnah, including most of the two Ṣaḥīḥs, is āḥād and Ṣaḥīḥ. The scrutiny of chains and narrators applies to the āḥād report; the mutawātir needs none, because its certainty does not rest on any single narrator."),
            .longOnly(.text("A report can be mutawātir in two ways. It is mutawātir in wording when many carry the same words, as with “whoever lies about me deliberately, let him take his seat in the Fire” (Ṣaḥīḥ al-Bukhārī 110, Ṣaḥīḥ Muslim 3). It is mutawātir in meaning when many separate reports, each āḥād in its own words, share a meaning that none of them could establish alone, as with the Prophet raising his hands in supplication, which as-Suyūṭī found in about a hundred reports.")),
            .figure("countAndGrade"),
            .door(.article("HadithScienceTermsView")),
        ]),
        ArticleSection("WHAT CAME BY TAWĀTUR", [
            .root("mutawatir"),
            .longOnly(.text("Ibn aṣ-Ṣalāh thought examples of the mutawātir were hard to find. Ibn Ḥajar disagreed: the famous collections of east and west contain many reports whose routes are so numerous and independent that their agreement on a lie is impossible. Later scholars gathered hundreds, as-Suyūṭī in al-Azhar al-Mutanāthirah and Muḥammad ibn Jaʿfar al-Kattānī in Naẓm al-Mutanāthir, and several matters of creed are among them.")),
            .longOnly(.markdown("**Seeing Allah in the Hereafter.** Some thirty Companions narrate that the believers will see their Lord, as Ibn al-Qayyim lists them in Hādī al-Arwāḥ. Jarīr ibn ʿAbdullāh (may Allah be pleased with him) reported it from a night of the full moon:")),
            .longOnly(.hadith("bukhari:554", cite: "Ṣaḥīḥ al-Bukhārī 554", arabic: 32...42, english: [15...34])),
            .longOnly(.markdown("**The Basin, the intercession and the descent of ʿĪsā.** The Prophet’s Basin on the Day of Resurrection, his intercession for the sinners of his Ummah, and the return of ʿĪsā son of Maryam (peace be upon him) before the Hour are each narrated by many Companions. Abū Hurayrah (may Allah be pleased with him) narrated the last:")),
            .longOnly(.hadith("bukhari:3448", cite: "Ṣaḥīḥ al-Bukhārī 3448", arabic: 37...50, english: [12...52])),
            .longOnly(.text("Anwār Shah al-Kashmīrī wrote a whole book, at-Taṣrīḥ bimā Tawātara fī Nuzūl al-Masīḥ, to show that the descent of ʿĪsā is mass-transmitted. Notice how such certainty is built. Each of these doctrines rests on many reports that are āḥād one by one; no single route is mutawātir, and the certainty comes from their sum. A method that refused every āḥād report in belief would have no way to reach these beliefs at all.")),
            .longOnly(.markdown("**Wiping over leather socks.** So many Companions narrated that the Prophet wiped over his khuffs in wuḍūʾ that the scholars of creed wrote it into their creeds, as aṭ-Ṭaḥāwī did, as a mark of the Sunnah against those who denied it.")),
            .shortOnly(.text("Many reports did come by tawātur, and several matters of creed are among them: the believers seeing their Lord in the Hereafter, the Prophet’s Basin, his intercession, and the descent of ʿĪsā (peace be upon him) before the Hour. Each rests on many reports that are āḥād one by one; no single route is mutawātir, and the certainty comes from their sum. A method that refused every āḥād report in belief would have no way to reach these beliefs at all.")),
            .checklist([
                "The believers **seeing their Lord** in the Hereafter",
                "The Prophet’s **Basin**",
                "His **intercession**",
                "The **descent of ʿĪsā** before the Hour",
            ], title: "Matters of creed that came by tawātur"),
        ]),
        ArticleSection("THE QURAN'S RULE FOR A REPORT", [
            .text("The Quran tells the believers to stop and verify when the bearer of news is a sinner:"),
            .ayah("49:6"),
            .longOnly(.text("The verse singles out the disobedient one. If every single report had to be held back, naming the sinner would serve no purpose; the command implies that the report of an upright man is accepted. Another verse makes a small party, which can be one man, the means by which the religion reaches a whole people:")),
            .longOnly(.ayah("9:122", words: 6...22)),
            .longOnly(.markdown("Al-Bukhārī placed both verses at the head of the **Book of Single Reports** (Akhbār al-Āḥād) in his Ṣaḥīḥ, in a chapter on accepting the report of one truthful man in the call to prayer, the prayer, fasting, inheritance and rulings. He noted that the word **Ṭāʾifah**, a party, can mean a single man, since Allah commands making peace when two Ṭāʾifahs of the believers fight (49:9), and two men who fight fall under the verse. He added, in the same heading, that the Prophet sent his governors one after another, and that if one of them slipped, he was brought back to the Sunnah.")),
            .longOnly(.ayah("49:9", words: 0...6)),
            .longOnly(.text("The command to ask the people of knowledge if you do not know (16:43) assumes the same thing. A man who does not know asks one who does and acts on his answer; he does not wait for a crowd to repeat it.")),
            .longOnly(.ayah("16:43", words: 8...14)),
            .shortOnly(.text("The verse singles out the disobedient one. If every single report had to be held back, naming the sinner would serve no purpose; the command implies that the report of an upright man is accepted.")),
        ]),
        ArticleSection("ONE MAN, ONE MESSAGE", [
            .text("The Prophet (peace be upon him) carried Islam to the world largely through single men. When he sent Muʿādh ibn Jabal (may Allah be pleased with him) to Yemen as teacher and governor, he told him what to teach first:"),
            .hadith("bukhari:1395", cite: "Ṣaḥīḥ al-Bukhārī 1395", arabic: 46...90, english: [9...98]),
            .longOnly(.text("The first thing Muʿādh carried, alone, was the testimony of tawḥīd, which is belief before it is anything else. If one trustworthy man could not establish a matter of creed, the people of Yemen would have owed him no belief, and he would have been sent in vain. The same is true of the letters the Prophet sent to kings, each carried by one man (Ṣaḥīḥ al-Bukhārī 7, 7264), and of the young men he sent home to teach their people.")),
            .longOnly(.hadith("bukhari:7", cite: "Ṣaḥīḥ al-Bukhārī 7", arabic: 464...482, english: [884...910])),
            .longOnly(.hadith("bukhari:7264", cite: "Ṣaḥīḥ al-Bukhārī 7264", arabic: 28...52, english: [0...38])),
            .longOnly(.text("Mālik ibn al-Ḥuwayrith (may Allah be pleased with him) and his companions had stayed with him for twenty nights when he told them:")),
            .longOnly(.hadith("bukhari:7246", cite: "Ṣaḥīḥ al-Bukhārī 7246", arabic: 53...79, english: [56...128])),
            .longOnly(.text("A handful of young men, nowhere near a mass transmission, were to teach their whole people how to believe and how to pray.")),
            .shortOnly(.text("The first thing Muʿādh carried, alone, was the testimony of tawḥīd, which is belief before it is anything else. If one trustworthy man could not establish a matter of creed, the people of Yemen would have owed him no belief, and he would have been sent in vain.")),
            .figure("envoysMap"),
        ]),
        ArticleSection("THE COMPANIONS ACTED ON IT", [
            .text("The Companions understood this without being told. When the qiblah changed, the news reached the people of Qubāʾ through one man, in the middle of the dawn prayer:"),
            .hadith("bukhari:403", cite: "Ṣaḥīḥ al-Bukhārī 403", arabic: 21...55, english: [0...58]),
            .longOnly(.text("They did not finish the prayer facing Jerusalem and wait for confirmation. On one man’s word they turned, in the very act of worship, from a direction they knew had been commanded to a new one. When wine was forbidden, the same happened in the house of Abū Ṭalḥah (may Allah be pleased with him):")),
            .longOnly(.hadith("bukhari:7253", cite: "Ṣaḥīḥ al-Bukhārī 7253", arabic: 41...67, english: [22...70])),
            .longOnly(.text("ʿUmar ibn al-Khaṭṭāb (may Allah be pleased with him), the most cautious of them, acted on single reports when they reached him. He did not take the jizyah from the Magians until one Companion bore witness to the Prophet’s practice:")),
            .longOnly(.hadith("bukhari:3156", cite: "Ṣaḥīḥ al-Bukhārī 3156", arabic: 59...82, english: [100...127])),
            .longOnly(.text("And when he was leading an army toward Syria and plague broke out there, he had consulted the Emigrants, the Anṣār and the elders of Quraysh and decided to turn back when ʿAbd ar-Raḥmān ibn ʿAwf (may Allah be pleased with him) arrived with a hadith that settled it:")),
            .longOnly(.hadith("bukhari:5729", cite: "Ṣaḥīḥ al-Bukhārī 5729", arabic: 234...271, english: [346...401])),
            .longOnly(.table("Acting on one man’s word", columns: ["Who", "What they did"], rows: [
                ["The people of Qubāʾ", "Turned to the new qiblah in the middle of the dawn prayer"],
                ["The house of Abū Ṭalḥah", "Broke the jars when word came that wine was forbidden"],
                ["ʿUmar and the Magians", "Took the jizyah once one Companion bore witness to the Prophet’s practice"],
                ["ʿUmar and the plague", "Settled the question of turning back on ʿAbd ar-Raḥmān ibn ʿAwf’s hadith"],
            ])),
            .longOnly(.text("ʿUmar’s request to Abū Mūsā al-Ashʿarī (may Allah be pleased with him) for a second witness, in the matter of asking permission three times, is sometimes cited against all this. But ʿUmar told Abū Mūsā that he did not blame him, only that narrating from the Messenger of Allah was a serious matter (Sunan Abī Dāwūd 5183). A man who settled the jizyah and the plague on one Companion’s word did not hold that one Companion’s word was too little.")),
            .longOnly(.hadith("abudawud:5183", cite: "Sunan Abī Dāwūd 5183; its chain graded Ṣaḥīḥ by al-Albānī", arabic: 26...42, english: [0...28])),
            .shortOnly(.text("They did not finish the prayer facing Jerusalem and wait for confirmation. On one man’s word they turned, in the very act of worship, from a direction they knew had been commanded to a new one.")),
        ]),
        ArticleSection("ASH-SHĀFIʿĪ'S ARGUMENT", [
            .longOnly(.text("Ash-Shāfiʿī (may Allah have mercy on him) wrote the first systematic defence of the single report, in the chapter on khabar al-wāḥid in ar-Risālah. He gathered the evidence above and more: the people of Qubāʾ turning in their prayer, Abū Ṭalḥah breaking his jars, the Prophet’s governors and envoys sent one at a time, ʿUmar changing his ruling when a single report reached him. He argued from the Prophet’s prayer for the one who hears a hadith and conveys it as he heard it (Jāmiʿ at-Tirmidhī 2657): the Prophet would not urge one listener to convey his words unless what that listener conveyed was a proof for those who heard it from him.")),
            .longOnly(.hadith("tirmidhi:2657", cite: "Jāmiʿ at-Tirmidhī 2657; graded Ṣaḥīḥ by al-Albānī", arabic: 36...49, english: [21...54])),
            .longOnly(.text("He pointed out that the Prophet sent one man at a time where he could easily have sent many, because the proof was established by one trustworthy messenger. And he concluded that he knew of no jurist of the Muslims, from the Companions to his own day, who had not accepted the single report, so that if anyone could claim the agreement of the specialists on any question, he could claim it on this one.")),
            .longOnly(.text("Ash-Shāfiʿī drew no line between belief and law: a sound report was a proof, whatever it was about. Neither did his contemporaries. The Salaf narrated the hadiths of Allah’s attributes, of His descent to the lowest heaven, His laughter and His Hand, through the same kind of chains as the hadiths of prayer and trade, and believed them as they narrated them, without asking how and without likening Him to His creation.")),
            .shortOnly(.text("Ash-Shāfiʿī (may Allah have mercy on him) wrote the first systematic defence of the single report, in ar-Risālah. He gathered this evidence and more, and concluded that he knew of no jurist of the Muslims, from the Companions to his own day, who had not accepted the single report. He drew no line between belief and law: a sound report was a proof, whatever it was about. Neither did his contemporaries. The Salaf narrated the hadiths of Allah’s attributes through the same kind of chains as the hadiths of prayer and trade, and believed them as they narrated them, without asking how and without likening Him to His creation.")),
            .door(.article("AsmaSifatView")),
        ]),
        ArticleSection("THE KALĀM POSITION", [
            .text("The opposing view should be stated fairly, because those who held it were serious men. The Muʿtazilah, and after them many theologians of the later kalām schools, argued like this. Belief about Allah must rest on certainty. A single narrator, however honest, can make a mistake, so his report gives only probability, Ẓann. And the Quran condemns following Ẓann:"),
            .ayah("53:28"),
            .text("So, they said, āḥād reports may be used in law, where acting on the more probable is unavoidable, but not in creed, where only the plain texts of the Quran, mutawātir reports and reason may decide. Some went further and held that when an āḥād report about Allah’s attributes seemed to conflict with what they took reason to require, it was to be rejected or explained away."),
            .text("The position sounds cautious, but its effect was not. In practice it was used to set aside, one after another, the sound hadiths on Allah’s attributes, on His descent and His being above His creation, on the punishment of the grave, the scales, the bridge and the intercession, wherever they did not fit a theology built first."),
            .door(.article("AqeedahMadhabView")),
        ]),
        ArticleSection("THE ANSWER OF THE SUNNAH", [
            .longOnly(.text("The scholars of the Sunnah answered on several grounds. Ibn al-Qayyim (may Allah have mercy on him) answered the claim at length in aṣ-Ṣawāʿiq al-Mursalah, his book against those who deny the attributes, as one of the principles by which they emptied the texts of their meaning. In the twentieth century al-Albānī summed up the case in two short treatises, al-Hadith Ḥujjah bi-Nafsihi and Wujūb al-Akhdh bi-Hadith al-Āḥād fī l-ʿAqīdah.")),
            .shortOnly(.text("The scholars of the Sunnah answered on several grounds:")),
            .step("1. **The Salaf drew no such line.** No Companion said “I accept this in law but not in belief”. The envoys taught tawḥīd first, and the Companions, the Successors and the imāms narrated and believed the hadiths of the attributes through single chains. The division came later."),
            .longOnly(.step("2. **The Ẓann the Quran condemns is something else.** The verse is about the idolaters, who named the angels as females without any knowledge (53:27-28): the Ẓann of guesswork. The same Quran commands acting on the word of upright witnesses, two in a contract (2:282) and one bringing news (49:6), and no one calls that following guesswork.")),
            .longOnly(.ayah("2:282", words: 51...54)),
            .longOnly(.step("3. **The division defeats itself.** Every ruling of law is also a belief: that Allah made this prayer obligatory or that sale unlawful. Allah forbids saying about Him what one does not know (7:33). If an āḥād report were mere guesswork, it could not be used to say what Allah has made obligatory either; if it is enough for that, it is enough for belief.")),
            .longOnly(.ayah("7:33")),
            .shortOnly(.step("2. **The Ẓann the Quran condemns is something else.** The verse is about the idolaters, who named the angels as females without any knowledge: the Ẓann of guesswork. The same Quran commands acting on the word of upright witnesses, and no one calls that following guesswork.")),
            .shortOnly(.step("3. **The division defeats itself.** Every ruling of law is also a belief: that Allah made this prayer obligatory or that sale unlawful. If an āḥād report were mere guesswork, it could not be used to say what Allah has made obligatory either; if it is enough for that, it is enough for belief.")),
            .step("4. **Its result condemns it.** Applied consistently, the rule would strip from the creed much that every Muslim of the first centuries believed, and the creeds of the Salaf list exactly these matters, from the questioning in the grave to the intercession, as part of belief."),
            .text("Even many who held that an āḥād report gives only probability agreed that it must be acted on. The Ahl as-Sunnah go further: a sound report from the Prophet (peace be upon him) is believed and acted on alike, because it is his word, and he does not speak from desire (53:3-4)."),
            .ayah("53:3-4"),
            .versus(ArticleVersus.Side("The kalām schools", caption: "An āḥād report gives **only probability**: it may be used in law, but not in creed."), ArticleVersus.Side("The Ahl as-Sunnah", caption: "A sound report from the Prophet ﷺ is **believed and acted on alike**, because it is his word."), quranic: false, correct: .right),
        ]),
        ArticleSection("WHEN A SINGLE REPORT YIELDS CERTAINTY", [
            .longOnly(.text("A further question divided even the scholars of hadith: does a sound āḥād report give certain knowledge, or a strong probability that must be acted on? Ibn aṣ-Ṣalāh held that what al-Bukhārī and Muslim narrated is known with certainty to be authentic, apart from the few hadiths the critics questioned, because the Ummah received the two books with acceptance, and the Ummah as a whole is protected from agreeing on an error. An-Nawawī disagreed, saying most scholars held that such reports give probability unless they are mutawātir.")),
            .longOnly(.text("Ibn Taymiyyah (may Allah have mercy on him) sided with Ibn aṣ-Ṣalāh. A report the Ummah has received with acceptance, affirming it or acting on it, gives knowledge, he said, in the view of most scholars of the four schools, of the scholars of hadith, and of the Salaf; the dissent came mostly from a group of the kalām theologians. Ibn Ḥajar named in Nuzhat an-Naẓar the signs, qarāʾin, by which a single report comes to give knowledge:")),
            .longOnly(.checklist(["**Being in the two Ṣaḥīḥs**, given the standing of their authors and the Ummah’s acceptance of their books", "**Many routes**, each free of weakness, though short of mass transmission", "**A chain of imāms**, such as Aḥmad from ash-Shāfiʿī from Mālik, each a master who would have caught another’s error"], title: "When a Single Report Gives Knowledge", icon: "checkmark.seal.fill")),
            .shortOnly(.text("A further question divided even the scholars of hadith: does a sound āḥād report give certain knowledge, or a strong probability that must be acted on? Ibn aṣ-Ṣalāh held that what al-Bukhārī and Muslim narrated is known with certainty to be authentic, because the Ummah received the two books with acceptance; an-Nawawī held that such reports give probability. Ibn Taymiyyah (may Allah have mercy on him) sided with Ibn aṣ-Ṣalāh: a report the Ummah has received with acceptance gives knowledge, he said, in the view of most scholars of the four schools, of the scholars of hadith, and of the Salaf.")),
            .text("For the reader, the result is simple. A hadith of the two Ṣaḥīḥs, or any hadith the scholars have graded sound, is not a probability to be set aside when it is inconvenient. It is the Prophet’s word, to be believed and acted on. Whether a given report is sound is a question for the science of chains and narrators; once it has been answered, the question of whether to accept it is closed."),
            .door(.article("HadithRejectorsView")),
        ]),
        ArticleSection("COMMON QUESTIONS", only: .long, [
            .markdown("**Did ʿUmar not reject the report of Fāṭimah bint Qays?**"),
            .text("ʿUmar (may Allah be pleased with him) did not accept the report of Fāṭimah bint Qays (may Allah be pleased with her) that a woman divorced irrevocably has no right to lodging and maintenance, and he gave his reason, which al-Aswad ibn Yazīd repeated when the report was narrated in front of him:"),
            .hadith("muslim:1480n", cite: "Ṣaḥīḥ Muslim 1480", arabic: 63...99, english: [74...139]),
            .text("His concern was whether she had remembered, and what looked to him like a conflict with the Quran; it was not that she was one person. That is a question of precision, the same question the critics asked of every narrator. Many scholars, Aḥmad among them, later acted on her report, judging that it did not conflict with the verse."),
            .markdown("**Is it not safer to believe only what is certain?**"),
            .text("Safety lies in the way the Prophet (peace be upon him) and his Companions followed. They accepted the word of a single upright witness in belief and in practice, and a Muslim who does the same is doing what they did. Setting aside a sound hadith about Allah because it came through one chain is not caution; it is refusing the Prophet’s word on a condition he never set."),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("Mutawātir and āḥād name how many carried a report, not how true it is. The mutawātir is certain in itself; the āḥād report is as strong as its chain, and when its chain is sound it binds. The Quran told the believers to verify the sinner’s news and so to accept the upright man’s, the Prophet sent single envoys with the testimony of tawḥīd, and the Companions turned their qiblah, broke their wine jars and settled questions of state on one man’s word. The later kalām rule that keeps such reports out of belief has no root in that practice, and the scholars of the Sunnah, from ash-Shāfiʿī to Ibn al-Qayyim and al-Albānī, answered it."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .term("Khabar al-Wāḥid", arabic: "خَبَر الوَاحِد", meaning: "**The single report**: any report short of mass transmission, the same as āḥād. A proof in belief and in law when its chain is sound."),
            .term("Ẓann", arabic: "ظَنّ", meaning: "**Supposition**: in the Quran’s blame, the guesswork of those who speak without knowledge; in the theologians’ usage, any knowledge short of certainty."),
            .term("Talaqqī bi-l-Qabūl", arabic: "تَلَقِّي بِالقَبُول", meaning: "**Reception with acceptance**: the Ummah receiving a report or a book, affirming it or acting on it. It is why the scholars hold that the two Ṣaḥīḥs yield knowledge."),
            .term("Qarāʾin", arabic: "قَرَائِن", meaning: "**Indications**: the circumstances, such as many sound routes or a chain of great imāms, by which a single report comes to give knowledge."),
        ]),
    ]
}

// MARK: - hadith-2

struct HadithScienceFabricationView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "HadithScienceFabricationView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Fabrication, and How It Was Caught")
        .englishArticle().selectableArticleList(article: "HadithScienceFabricationView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: a fabricated hadith (mawḍūʿ) is a saying falsely put in the mouth of the Prophet Muḥammad (peace and blessings be upon him). He warned against it in the gravest terms and foretold that liars would come, and when they came, after the civil strife of the first century, they were sectarians, heretics, storytellers, misguided worshippers and flatterers of the powerful. The critics caught them by dates, by chains, and by texts that the Quran, the known Sunnah and the plain evidence of the senses contradict, and they listed the forgeries in books so that no Muslim need be deceived. Many sayings that circulate today are among them, and the duty on every Muslim is to check before he passes a saying on."),
            .root("mawdu"),
        ]),
        ArticleSection("A WARNING CARRIED BY MULTITUDES", [
            .text("Few sayings of the Prophet (peace be upon him) were carried by as many Companions as his warning against lying about him. In his Book of Knowledge al-Bukhārī gives it a chapter of its own and narrates it from ʿAlī, az-Zubayr, Anas, Salamah ibn al-Akwaʿ and Abū Hurayrah (may Allah be pleased with them), one after another (Ṣaḥīḥ al-Bukhārī 106 to 110)."),
            .hadith("bukhari:106", cite: "Ṣaḥīḥ al-Bukhārī 106", arabic: 27...35, english: [4...25]),
            .longOnly(.text("Abū Hurayrah’s version sets it beside two other things a liar might claim, a name and a dream:")),
            .longOnly(.hadith("bukhari:110", cite: "Ṣaḥīḥ al-Bukhārī 110", arabic: 24...48, english: [4...58])),
            .longOnly(.markdown("The scholars count it **mutawātir (مُتَوَاتِر)**: carried at every level by so many that a shared lie is impossible. Al-Mughīrah ibn Shuʿbah (may Allah be pleased with him), governor of Kūfah, explained in the mosque there why this lie is graver than others:")),
            .longOnly(.hadith("muslim:4a", cite: "Muqaddimah of Ṣaḥīḥ Muslim 4, Ṣaḥīḥ al-Bukhārī 1291", arabic: 36...50, english: [26...53])),
            .longOnly(.text("A lie about an ordinary man wrongs one man. A lie about the Messenger of Allah becomes, for everyone who believes it, a command or a prohibition from Allah that Allah never gave. In another hadith he named it among the greatest of all falsehoods, beside claiming a false father and claiming a dream one never saw:")),
            .longOnly(.hadith("bukhari:3509", cite: "Ṣaḥīḥ al-Bukhārī 3509", arabic: 29...56, english: [4...46])),
            .longOnly(.text("The dream in both hadiths matters today, when a new practice is sometimes defended with “I saw the Prophet in a dream and he told me.” Seeing him in a true dream is a real thing, as the hadith says, but the scholars, an-Nawawī (may Allah have mercy on him) among them, explain that a dream establishes no ruling of the religion: the Sunnah was completed in his waking life, and it is known by what was transmitted.")),
            .longOnly(.text("The same warning came with a command to teach. He told his Companions to convey from him even a single āyah, and in the same breath to keep the lie out of it (Ṣaḥīḥ al-Bukhārī 3461). Conveying and guarding were one duty from the start.")),
            .longOnly(.hadith("bukhari:3461", cite: "Ṣaḥīḥ al-Bukhārī 3461", arabic: 29...46, english: [4...55])),
            .shortOnly(.text("The scholars count it mutawātir. A lie about an ordinary man wrongs one man; a lie about the Messenger of Allah becomes, for everyone who believes it, a command or a prohibition from Allah that Allah never gave.")),
        ]),
        ArticleSection("FORETOLD, THEN FULFILLED", [
            .text("The Prophet (peace be upon him) knew that liars would come, and said so:"),
            .hadith("muslim:7", cite: "Muqaddimah of Ṣaḥīḥ Muslim 7", arabic: 44...64, english: [0...32]),
            .longOnly(.text("ʿAbdullāh ibn Masʿūd (may Allah be pleased with him) described one of their methods: a report with a face but no name, the kind that spreads because someone vaguely respectable seemed to say it.")),
            .longOnly(.hadith("muslim:17", cite: "Muqaddimah of Ṣaḥīḥ Muslim 17", arabic: 20...44, english: [0...52])),
            .longOnly(.text("The change came within the lifetime of the Companions. Imām Muslim records a scene from the middle of the first century: Bushayr al-ʿAdawī, a Successor, sat with ʿAbdullāh ibn ʿAbbās (may Allah be pleased with him) reciting “the Messenger of Allah said, the Messenger of Allah said,” and Ibn ʿAbbās would not even look at him:")),
            .longOnly(.hadith("muslim:21", cite: "Muqaddimah of Ṣaḥīḥ Muslim 21", arabic: 80...110, english: [85...142])),
            .longOnly(.markdown("Riding **the difficult and the docile (الصَّعبَ وَالذَّلُولَ)** is an Arab image for a man who mounts any camel at all, tame or wild: people had begun to pass on whatever reached them. The turning point was the **fitnah**, the civil strife that began with the murder of ʿUthmān (may Allah be pleased with him) in 35 AH (656 CE), after which, in Muḥammad ibn Sīrīn’s famous words, the scholars began to say: name your men. From then on a report was weighed by the men who carried it.")),
            .shortOnly(.text("The change came within the lifetime of the Companions, when people began to pass on whatever reached them. The turning point was the fitnah, the civil strife that began with the murder of ʿUthmān (may Allah be pleased with him) in 35 AH (656 CE), after which, in Muḥammad ibn Sīrīn’s famous words, the scholars began to say: name your men. From then on a report was weighed by the men who carried it.")),
        ]),
        ArticleSection("WHY MEN FORGED", [
            .text("The books of the critics name the forgers and, often, their reasons. Knowing the reasons is half of catching them."),
            .longOnly(.step("1. **Sects.** Those who needed proofs for a doctrine invented them. Ibn al-Qayyim (may Allah have mercy on him) calls the Rāfiḍah, the extreme Shīʿah, the most given to lying of all people, and quotes the Ḥāfiẓ al-Khalīlī (d. 446 AH) that they forged hundreds of thousands of reports on the virtues of ʿAlī (may Allah be pleased with him) and the Prophet’s household (al-Manār al-Munīf). They need none of it: their authentic virtues fill whole chapters of the two Ṣaḥīḥs.")),
            .longOnly(.step("2. **Partisans of the other side, and of schools, cities and dynasties.** The people of the Sunnah did not spare their own. Ibn al-Qayyim lists forgeries that ignorant men “who claim the Sunnah” made in praise of Abū Bakr (may Allah be pleased with him), reports praising Abū Ḥanīfah or ash-Shāfiʿī by name and others condemning them, praise of Baghdād, Baṣrah and Kūfah, and praise of the Abbasid caliphs, and he says the same of every hadith condemning Muʿāwiyah or ʿAmr ibn al-ʿĀṣ (may Allah be pleased with them): all of it is lies.")),
            .longOnly(.step("3. **The zanādiqah.** A **zindīq (زِندِيق)** was a hidden unbeliever who wore Islam as a disguise, and some of them set out to make the religion look absurd. ʿAbd al-Karīm ibn Abī al-ʿAwjāʾ, executed for heresy in the second century, is reported to have confessed that he had forged four thousand hadiths making the lawful unlawful and the unlawful lawful. Ibn al-Qayyim says of the grotesque reports that whoever made them was either extremely ignorant or a zindīq who meant to belittle the Messenger.")),
            .longOnly(.step("4. **Storytellers.** The **quṣṣāṣ (قُصَّاص)**, popular preachers in the mosques, wanted crowds, and wonder drew crowds: seventy thousand cities in Paradise for a small deed, birds with seventy thousand tongues. The critics despised these tales because the crowds loved them.")),
            .longOnly(.step("5. **Worshippers who meant well.** This kind did the most damage, because the forgers were pious. Ad-Dāraquṭnī names Maysarah ibn ʿAbd Rabbih as the first of four men who made up a whole book of hadiths in praise of the intellect, each later forger copying it under new chains of his own; and of the reports promising a reward for reciting each sūrah, Ibn al-Qayyim says their forger confessed that he wanted to turn people back to the Quran.")),
            .longOnly(.step("6. **The powerful and their pleasures.** Some flattered a ruler. Ghiyāth ibn Ibrāhīm was brought before the caliph al-Mahdī, who loved pigeons, and recited to him the hadith on lawful prize contests with one word added, “or a wing.” Al-Mahdī gave him ten thousand dirhams, and when he left, said that he bore witness his nape was the nape of a liar against the Messenger of Allah, that he himself had drawn the lie out, and he had the pigeons slaughtered (al-Khaṭīb, Tārīkh Baghdād 14/277). Ibn al-Qayyim tells the story of the judge Abū al-Bakhtarī Wahb ibn Wahb (al-Manār al-Munīf, pp. 106–107), but the reports with chains name Ghiyāth.")),
            .longOnly(.step("7. **Trade and appetite.** Praise of a food often served someone who sold it. The report that Jibrīl brought the Prophet harīsah from Paradise, giving him the strength of forty men, was forged by Muḥammad ibn al-Ḥajjāj al-Lakhmī, whom Yaḥyā ibn Maʿīn remembered as a harīsah seller and a wicked liar. Lentils, aubergines, rice and carnelian rings all had their forged praises too.")),
            .longOnly(.text("The authentic hadith that Ghiyāth corrupted is short, and its wording has no wing in it:")),
            .longOnly(.hadith("abudawud:2574", cite: "Sunan Abī Dāwūd 2574; graded Ṣaḥīḥ by al-Albānī", arabic: 26...35, english: [4...15])),
            .shortOnly(.text("Sects invented proofs for their doctrines, and Ibn al-Qayyim (may Allah have mercy on him) calls the Rāfiḍah the most given to lying of all people. Partisans of schools, cities and dynasties forged praise and blame, and the people of the Sunnah did not spare their own: forged praise of Abū Bakr (may Allah be pleased with him) was exposed as a lie too. The zanādiqah, hidden unbelievers, set out to make the religion look absurd; storytellers in the mosques wanted crowds; worshippers who meant well forged rewards for deeds; others flattered rulers, or praised the goods they sold.")),
            .table("Who forged, and why", columns: ["Who", "Why"], rows: [
                ["Sects", "To invent proofs for their doctrines"],
                ["Partisans", "To praise or blame schools, cities and dynasties"],
                ["The zanādiqah", "Hidden unbelievers, to make the religion look absurd"],
                ["Storytellers", "To draw crowds in the mosques"],
                ["Well-meaning worshippers", "To promise rewards for deeds"],
                ["Flatterers", "To please a ruler"],
                ["Sellers", "To praise the goods they sold"],
            ]),
            .text("The excuse of the well-meaning forger deserves its own answer, and Ibn al-Qayyim gave it:"),
            .quote(text: "“One of the ignorant forgers said of this kind: ‘We lie for the Messenger of Allah, not against him.’ This ignorant man did not know that whoever says of him what he did not say has lied against him and earned the severe threat.” (Ibn al-Qayyim, al-Manār al-Munīf, pp. 114–115)", arabic: "وَقَالَ بَعضُ جُهَلَاءِ الوَضَّاعِينَ فِي هَذَا النَّوعِ: نَحنُ نَكذِبُ لِرَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ وَلَا نَكذِبُ عَلَيهِ. وَلَم يَعلَم هَذَا الجَاهِلُ أَنَّهُ مَن قَالَ عَلَيهِ مَا لَم يَقُل فَقَد كَذَبَ عَلَيهِ وَاستَحَقَّ الوَعِيدَ الشَّدِيدَ", dimmed: true),
            .figure("forgeryWhy"),
        ]),
        ArticleSection("HOW THEY WERE CAUGHT", [
            .text("A forger could invent a sentence, but not the world around it, and that is where the critics looked."),
            .quote(text: "“When the narrators used lies, we used history against them.” (Sufyān ath-Thawrī, related by Ibn aṣ-Ṣalāh in ʿUlūm al-Hadith, type 60)", arabic: "لَمَّا استَعمَلَ الرُّوَاةُ الكَذِبَ استَعمَلنَا لَهُمُ التَّارِيخَ", dimmed: true),
            .longOnly(.markdown("**By dates.** Every narrator had a year of birth, a year of death, cities he visited and teachers he met, and the critics recorded them. A man who claimed to have heard a teacher who had died before he was born, or in a city the teacher never entered, convicted himself. The most famous case is a document the Jews of Khaybar produced in later centuries, claiming that the Prophet (peace be upon him) had freed them from the jizyah, the tax on non-Muslims under Muslim rule. It bore the witness of Saʿd ibn Muʿādh and the hand of Muʿāwiyah (may Allah be pleased with them both). But Saʿd died after the Battle of the Trench, before Khaybar was taken; Muʿāwiyah became Muslim only at the conquest of Makkah, after it; and the jizyah was not revealed until after Tabūk. Al-Khaṭīb al-Baghdādī exposed it in his time, and Ibn al-Qayyim, who gives ten reasons it is a lie, relates that his teacher Ibn Taymiyyah did the same when it was brought before him.")),
            .longOnly(.chain([
                ArticleChainLink("It bore the witness of Saʿd ibn Muʿādh", "He died after the Battle of the Trench, before Khaybar was taken"),
                ArticleChainLink("It was in the hand of Muʿāwiyah", "He became Muslim only at the conquest of Makkah, after Khaybar"),
                ArticleChainLink("It spoke of the jizyah", "The jizyah was not revealed until after Tabūk"),
                ArticleChainLink("The dates expose it as a lie", "Al-Khaṭīb al-Baghdādī exposed it, and Ibn Taymiyyah did the same"),
            ], caption: "The Khaybar document claimed that the Prophet ﷺ had freed the Jews of Khaybar from the jizyah")),
            .longOnly(.markdown("**By chains.** The critics knew which students sat with which teacher, and what each teacher’s hadiths were. A text that suddenly appeared with a new and better chain was a sign of **stealing hadith (سَرِقَةُ الحَدِيثِ)**: a forger had taken a known report and fitted it to a famous route. The book on the intellect mentioned above was exposed this way, passing from forger to forger with a fresh chain each time.")),
            .shortOnly(.markdown("**By dates.** Every narrator had a year of birth, a year of death, cities he visited and teachers he met, and the critics recorded them. A man who claimed to have heard a teacher who had died before he was born, or in a city the teacher never entered, convicted himself.")),
            .shortOnly(.markdown("**By chains.** The critics knew which students sat with which teacher, and what each teacher’s hadiths were. A text that suddenly appeared with a new and better chain was a sign of **stealing hadith (سَرِقَةُ الحَدِيثِ)**: a forger had taken a known report and fitted it to a famous route.")),
            .markdown("**By the text.** Some reports condemn themselves by what they say: they contradict the Quran, the known Sunnah, the senses or plain reason, or they simply do not sound like a prophet. Ibn al-Qayyim gathered these signs, as the next section shows."),
            .markdown("**By confession.** Many forgers admitted it, in repentance, in boasting, or on the way to execution, and the critics recorded the confessions with their names."),
            .tree("How a forgery was caught", branches: [
                ArticleBranch("By dates", "A man claims a teacher who died before he was born, or in a city the teacher never entered."),
                ArticleBranch("By chains", "A known text suddenly appears with a new and better chain: stealing hadith."),
                ArticleBranch("By the text", "It contradicts the Quran, the known Sunnah, the senses or plain reason."),
                ArticleBranch("By confession", "Many forgers admitted it, and the critics recorded their confessions."),
            ]),
            .longOnly(.text("When ʿAbdullāh ibn al-Mubārak (may Allah have mercy on him) was asked about the forged hadiths in circulation, he answered that the master critics live for them, and recited:")),
            .longOnly(.ayah("15:9")),
            .longOnly(.text("A story told of the caliph Hārūn ar-Rashīd makes the same point: when a heretic awaiting execution boasted of the hadiths he had forged, the caliph replied that Abū Isḥāq al-Fazārī and Ibn al-Mubārak would sift them out letter by letter.")),
            .figure("khaybarDates"),
        ]),
        ArticleSection("IBN AL-QAYYIM'S SIGNS", [
            .longOnly(.text("Ibn al-Qayyim (d. 751 AH) was asked whether a fabricated hadith could be known by a rule, without examining its chain. His answer, al-Manār al-Munīf fī aṣ-Ṣaḥīḥ wa-ḍ-Ḍaʿīf, begins with a condition before it gives any rule:")),
            .longOnly(.quote(text: "“This is a question of great weight. It is known only by one who has drunk deep of the knowledge of the authentic Sunnah, until it has mixed with his flesh and blood and become a settled skill in him.” (Ibn al-Qayyim, al-Manār al-Munīf, p. 44)", arabic: "فَهَذَا سُؤَالٌ عَظِيمُ القَدرِ، وَإِنَّمَا يَعلَمُ ذَلِكَ مَن تَضَلَّعَ فِي مَعرِفَةِ السُّنَنِ الصَّحِيحَةِ، وَاختَلَطَت بِلَحمِهِ وَدَمِهِ، وَصَارَ لَهُ فِيهَا مَلَكَةٌ", dimmed: true)),
            .longOnly(.text("He likens such a scholar to a Companion who lived beside the Prophet (peace be upon him) and knew what he would and would not say. Then he lists the signs. Among them:")),
            .longOnly(.step("1. **Wild exaggeration.** A bird with seventy thousand tongues, each with seventy thousand languages, created from one saying of lā ilāha illā llāh to seek forgiveness for the one who said it.")),
            .longOnly(.step("2. **The senses deny it.** “Aubergine is for whatever it is eaten for,” or “a sneeze while a hadith is told proves it true.” Of the second he says that even if someone declared its chain sound, the senses witness that it is forged: people sneeze while lying every day.")),
            .longOnly(.step("3. **It is ridiculous.** “If rice were a man, he would be forbearing”: speech that the words of sensible men are kept from, let alone the words of the master of the prophets.")),
            .longOnly(.step("4. **It contradicts the clear Sunnah.** Reports that whoever is named Muḥammad or Aḥmad will not enter the Fire, when the Sunnah makes salvation depend on faith and deeds, not on names.")),
            .longOnly(.step("5. **It claims a public event that everyone hid.** The claim that the Prophet named ʿAlī (may Allah be pleased with him) his successor before all the Companions on the way back from the Farewell Pilgrimage, and that every one of them then agreed to conceal it.")),
            .longOnly(.step("6. **It sounds like a physician or a quack.** “Harīsah (a meat porridge) strengthens the back.”")),
            .longOnly(.step("7. **It gives dates.** “When such a year comes, such and such will happen.” Every hadith of this kind, he says, is a lie.")),
            .longOnly(.step("8. **It contradicts the plain Quran.** The report that the world lasts seven thousand years and we are in the last thousand would let anyone count the years left to the Hour, which Allah keeps to Himself:")),
            .longOnly(.ayah("7:187", words: 0...14)),
            .longOnly(.text("He adds whole classes that are false without exception: every hadith that al-Khiḍr is still alive, every hadith on the intellect, the prayers assigned to each night of the week, and the long reports about the giant ʿŪj ibn ʿAnāq, which, he says, were invented to make the reports of the prophets look ridiculous.")),
            .shortOnly(.text("Ibn al-Qayyim (d. 751 AH) was asked whether a fabricated hadith could be known by a rule, without examining its chain. In al-Manār al-Munīf he answers that only one steeped in the authentic Sunnah can know it, and then lists the signs: wild exaggeration, such as a bird with seventy thousand tongues; what the senses deny; what is ridiculous; what contradicts the clear Sunnah or the plain Quran; a public event that everyone supposedly hid; speech that sounds like a physician or a quack; and dates: “when such a year comes, such and such will happen.”")),
            .longOnly(.table("Ibn al-Qayyim’s signs of forgery", columns: ["Sign", "A forged example"], rows: [
                ["Wild exaggeration", "A bird with seventy thousand tongues, created from one saying of lā ilāha illā llāh"],
                ["The senses deny it", "“A sneeze while a hadith is told proves it true”"],
                ["It is ridiculous", "“If rice were a man, he would be forbearing”"],
                ["It contradicts the clear Sunnah", "Whoever is named Muḥammad or Aḥmad will not enter the Fire"],
                ["A public event that everyone hid", "The Prophet named ʿAlī his successor before all the Companions, and all agreed to conceal it"],
                ["It sounds like a physician or a quack", "“Harīsah strengthens the back”"],
                ["It gives dates", "“When such a year comes, such and such will happen”"],
                ["It contradicts the plain Quran", "The world lasts seven thousand years and we are in the last thousand"],
            ], note: "These are a scholar’s tools: Ibn al-Qayyim made mastery of the authentic Sunnah the condition for using them.")),
            .callout("These signs are a scholar’s tools, not a licence for anyone to reject a hadith that surprises him. Ibn al-Qayyim made mastery of the authentic Sunnah the condition for using them, and the same critics accepted many sound reports that seemed strange to others. A text is judged by evidence, not by taste.", title: "Who May Use Them", icon: "exclamationmark.shield.fill"),
            .door(.article("HadithRejectorsView")),
        ]),
        ArticleSection("THE BOOKS THAT GUARD THE GATE", [
            .longOnly(.text("Because the forgeries were recorded, a Muslim today can look up almost any saying. The main works:")),
            .longOnly(.bullet("**Ibn al-Jawzī (d. 597 AH), al-Mawḍūʿāt.** The great early collection, criticised for strictness: Ibn Ḥajar found in it one hadith of Ṣaḥīḥ Muslim, on people carrying whips like the tails of cattle, and wrote al-Qawl al-Musaddad to defend narrations of Aḥmad’s Musnad that had been put among the forgeries.")),
            .longOnly(.bullet("**As-Suyūṭī (d. 911 AH), al-Laʾāliʾ al-Maṣnūʿah,** which reviews Ibn al-Jawzī report by report.")),
            .longOnly(.bullet("**Ibn al-Qayyim (d. 751 AH), al-Manār al-Munīf,** the book of signs quoted above.")),
            .longOnly(.bullet("**As-Sakhāwī (d. 902 AH), al-Maqāṣid al-Ḥasanah,** on sayings “widespread on the tongues”: the place to look when a phrase is famous but no one knows its source. Al-ʿAjlūnī’s Kashf al-Khafāʾ extends it.")),
            .longOnly(.bullet("**Ash-Shawkānī (d. 1250 AH, 1834 CE), al-Fawāʾid al-Majmūʿah,** edited with careful notes by ʿAbd ar-Raḥmān al-Muʿallimī al-Yamānī.")),
            .longOnly(.bullet("**Al-Albānī (d. 1420 AH, 1999 CE), Silsilat al-Aḥādīth aḍ-Ḍaʿīfah wa-l-Mawḍūʿah wa-Āthāruhā as-Sayyiʾ fi l-Ummah,** “the series of weak and fabricated hadiths and their evil effect on the Ummah,” which examines thousands of reports one by one across more than a dozen volumes.")),
            .longOnly(.text("The critics also weighed one another: Ibn al-Jawzī was known to be severe and al-Ḥākim, in his Mustadrak, lenient, and the scholars after them corrected both. No single verdict was beyond review.")),
            .shortOnly(.text("Because the forgeries were recorded, a Muslim today can look up almost any saying: in Ibn al-Jawzī’s al-Mawḍūʿāt and as-Suyūṭī’s review of it, in as-Sakhāwī’s al-Maqāṣid al-Ḥasanah on sayings “widespread on the tongues”, and in al-Albānī’s Silsilat al-Aḥādīth aḍ-Ḍaʿīfah wa-l-Mawḍūʿah, which examines thousands of reports one by one. No single verdict was beyond review: the scholars corrected Ibn al-Jawzī’s severity and al-Ḥākim’s leniency alike.")),
        ]),
        ArticleSection("SAYINGS THAT ARE NOT HIS", [
            .text("Some baseless sayings are repeated so often that Muslims are surprised to learn they are not hadith. Often a true teaching stands close by, and it is better."),
            .markdown("**“Seek knowledge even in China.”** Ibn Ḥibbān said it has no basis, Ibn al-Jawzī listed it among the forgeries, and al-Albānī judged it false (as-Silsilah aḍ-Ḍaʿīfah 416). The virtue of seeking knowledge needs no forgery; the Prophet (peace be upon him) said:"),
            .hadith("muslim:2699a", cite: "Ṣaḥīḥ Muslim 2699", arabic: 88...100, english: [90...109]),
            .longOnly(.markdown("**“Love of the homeland is part of faith.”** Aṣ-Ṣaghānī judged it fabricated, as-Sakhāwī said he had not come across it, and al-Albānī judged it fabricated (as-Silsilah aḍ-Ḍaʿīfah 36). Love of one’s land is natural and not blamed; the Prophet himself prayed for it when the Emigrants fell ill in their new home:")),
            .longOnly(.hadith("bukhari:1889", cite: "Ṣaḥīḥ al-Bukhārī 1889", arabic: 107...114, english: [133...147])),
            .longOnly(.text("But faith is not measured by a border, and the forged wording turns a natural feeling into a pillar of religion.")),
            .longOnly(.markdown("**“The ink of the scholar is holier than the blood of the martyr.”** Al-Khaṭīb al-Baghdādī called it fabricated, and adh-Dhahabī said its text is fabricated. The rank of knowledge is in the Quran itself, without any need to lower the martyrs:")),
            .longOnly(.ayah("58:11", words: 17...25)),
            .markdown("**“The differing of my Ummah is a mercy.”** No chain for it is known at all, sound, weak or forged (as-Subkī, Qaḍāʾ al-Arab p. 263); al-Albānī ruled that it has no basis (as-Silsilah aḍ-Ḍaʿīfah 57). Its meaning, too, cuts against the Quran, which praises those who do not divide."),
            .door(.article("MadhabView")),
            .markdown("**“If not for you, I would not have created the heavens.”** Aṣ-Ṣaghānī judged it fabricated, and so did al-Albānī (as-Silsilah aḍ-Ḍaʿīfah 282). The Quran states why creation was made:"),
            .ayah("51:56"),
            .longOnly(.text("The Prophet’s rank needs no invented words. He said of himself what is true:")),
            .longOnly(.hadith("muslim:2278", cite: "Ṣaḥīḥ Muslim 2278", arabic: 36...50, english: [0...30])),
            .longOnly(.table("Famous sayings that are not hadith", columns: ["The saying", "The verdict"], rows: [
                ["“Seek knowledge even in China”", "No basis (Ibn Ḥibbān, al-Majrūḥīn 1/489); false (al-Albānī, as-Silsilah aḍ-Ḍaʿīfah 416)"],
                ["“Love of the homeland is part of faith”", "Fabricated (aṣ-Ṣaghānī, al-Mawḍūʿāt 81; al-Albānī, as-Silsilah aḍ-Ḍaʿīfah 36)"],
                ["“The ink of the scholar is holier than the blood of the martyr”", "Fabricated (al-Khaṭīb al-Baghdādī, Tārīkh Baghdād 2/592-593)"],
                ["“The differing of my Ummah is a mercy”", "No basis: no chain for it is known at all (as-Subkī, Qaḍāʾ al-Arab p. 263; al-Albānī, as-Silsilah aḍ-Ḍaʿīfah 57)"],
                ["“If not for you, I would not have created the heavens”", "Fabricated (aṣ-Ṣaghānī, al-Mawḍūʿāt 78; al-Albānī, as-Silsilah aḍ-Ḍaʿīfah 282)"],
            ])),
        ]),
        ArticleSection("CHECK BEFORE YOU PASS IT ON", [
            .text("The Quran describes how the slander against ʿĀʾishah (may Allah be pleased with her) spread: not by one liar alone, but by believers who repeated what they heard without knowing it:"),
            .ayah("24:15"),
            .text("A forwarded message that begins “the Prophet said” is a report about the Messenger of Allah, and he counted whoever narrates from him what he thinks is a lie as one of the liars, a hadith Imām Muslim places at the very start of his Ṣaḥīḥ. Before sharing a saying, a Muslim can ask a few plain questions:"),
            .checklist([
                "**Which book, and which number?** “A hadith says” is not a source. A real hadith has a collection and a place in it.",
                "**What is its grade, and who graded it?** Outside al-Bukhārī and Muslim, look for the verdict of a known scholar.",
                "**Is it a famous saying with no known source?** Then look it up in the books of sayings that circulate, or in al-Albānī’s two Silsilahs.",
                "**Is it too wonderful?** Huge rewards for tiny deeds, exact dates, foods that cure everything: these are the forger’s fingerprints.",
                "**Is a good meaning doing the work of a chain?** A true meaning does not make a saying the Prophet’s.",
            ], title: "Before You Share", icon: "checkmark.shield.fill"),
            .text("Ibn aṣ-Ṣalāh adds a rule of speech: a report that is not established should not be told with the words “the Messenger of Allah said,” but, if it is told at all, with words like “it is reported.” A fabricated report may not be told even that way, except to warn against it."),
            .figure("beforeYouShare"),
            .door(.article("HadithScienceGradesView")),
        ]),
        ArticleSection("COMMON QUESTIONS", [
            .markdown("**If a saying has a good meaning, what is the harm in attributing it to the Prophet?**"),
            .longOnly(.text("The harm is the lie itself. The Prophet (peace be upon him) counted attributing to him what he did not say among the greatest falsehoods (Ṣaḥīḥ al-Bukhārī 3509), and the meaning of a forged saying is rarely as harmless as it looks: a reward invented for a deed changes how Muslims weigh their deeds, and a virtue invented for a person or a place changes what they love. Good meanings have their own words in the Quran and the authentic Sunnah, and those are enough.")),
            .shortOnly(.text("The harm is the lie itself, and the meaning of a forged saying is rarely as harmless as it looks: a reward invented for a deed changes how Muslims weigh their deeds, and a virtue invented for a person or a place changes what they love. Good meanings have their own words in the Quran and the authentic Sunnah, and those are enough.")),
            .longOnly(.markdown("**Did fabrication corrupt the Sunnah?**")),
            .longOnly(.text("No. The forgers were named, their forgeries were listed, and the lists are in print. A forged report that is known as forged deceives no one who checks. What the forgers achieved, in the end, was the opposite of what they wanted: they forced the Muslims to build the most careful science of reports any civilisation has produced.")),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("The Prophet (peace and blessings be upon him) warned that lying about him is not like lying about anyone else, and foretold that liars would come. They came, for sects, for schools and dynasties, out of heresy, for crowds, for piety misplaced, for rulers and for trade. The critics answered them with dates, with the knowledge of every chain, with the Quran and the known Sunnah, and with books that list the forgeries one by one. The same duty now falls on every Muslim who forwards a saying: ask for its source and its grade, and let only what is established be spoken in his name."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .term("Mawḍūʿ", arabic: "مَوضُوع", meaning: "**Fabricated**: literally “laid down” or “put in place,” a report invented and attributed to the Prophet ﷺ. It may not be narrated except to expose it."),
            .term("Waḍḍāʿ", arabic: "وَضَّاع", meaning: "A **forger** of hadith, the lowest rank in the critics’ scale of narrators, below the narrator merely accused of lying."),
            .term("Zindīq", arabic: "زِندِيق", meaning: "A hidden **unbeliever** who outwardly professes Islam. Several of the most notorious forgers were zanādiqah who meant to corrupt the religion from within."),
            .term("Lā Aṣla Lahu", arabic: "لَا أَصلَ لَهُ", meaning: "“**It has no basis**”: the critics’ verdict on a saying for which no chain at all is known, as with “the differing of my Ummah is a mercy” (as-Subkī, Qaḍāʾ al-Arab p. 263; al-Albānī, as-Silsilah aḍ-Ḍaʿīfah 57)."),
        ]),
    ]
}

struct HadithScienceQudsiView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "HadithScienceQudsiView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Hadith Qudsi")
        .englishArticle().selectableArticleList(article: "HadithScienceQudsiView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: a hadith qudsī is a saying in which the Prophet Muḥammad (peace and blessings be upon him) relates words from his Lord, with Allah speaking in the first person: “O My servants.” It is revelation, but it is not the Quran. It is not recited in the prayer, carries no challenge, may be narrated by its meaning, and reaches us through chains graded like any other hadith, so a report presented as qudsī can be Ṣaḥīḥ, ḥasan, weak or even forged. The scholars of the Sunnah differ over whether its wording is from Allah as well as its meaning. Its authentic texts hold some of the most beloved words in the religion, on mercy, justice, sincerity and drawing near to Allah."),
            .root("qudsi"),
            .figure("qudsiThree"),
        ]),
        ArticleSection("WHAT MAKES A HADITH QUDSĪ", [
            .markdown("**Qudsī (قُدسِي)** means “holy,” from **al-quds**, purity: the hadith is attributed to **al-Quddūs**, the Most Pure, Allah Himself. The scholars also call it **al-hadith al-ilāhī** (the divine hadith) or **ar-rabbānī** (the hadith of the Lord). Its mark is the speaker. In an ordinary hadith the Prophet (peace be upon him) speaks in his own voice; in a hadith qudsī he reports Allah speaking, and Allah says “I,” “Me,” “My servant.”"),
            .markdown("The narrators announce it with a fixed set of phrases: “Allah said,” “Allah says,” or the formula Abū Dharr (may Allah be pleased with him) uses at the head of the hadith on injustice, **fīmā rawā ʿan Allah (فِيمَا رَوَى عَنِ اللَّهِ)**, “in what he narrated from Allah, Blessed and Exalted.” Here is a typical one, in which Allah instructs the recording angels:"),
            .hadith("bukhari:7501", cite: "Ṣaḥīḥ al-Bukhārī 7501", arabic: 27...68, english: [4...101]),
            .longOnly(.text("Everything in it is about the unseen: what the angels write, and how Allah multiplies a good deed and pardons an evil intention. No one could know it by reasoning, and the Prophet does not present it as his own judgment. He reports it from his Lord.")),
            .figure("whatIsWritten"),
        ]),
        ArticleSection("NOT THE QURAN", [
            .text("Because Allah speaks in both, the hadith qudsī is sometimes confused with the Quran. The scholars kept them apart on every point that matters:"),
            .versus(ArticleVersus.Side("The Quran", caption: "Allah’s speech in **wording and meaning**, carried by **mass transmission** in every letter, **recited in the prayer**, worship in its very recitation, and a **challenge** no one has met."), ArticleVersus.Side("A hadith qudsī", caption: "Revelation **attributed to Allah**, carried like any hadith by **chains that are graded**, not recited as Quran in the prayer, **may be narrated by meaning**, and challenges no one."), quranic: false),
            .longOnly(.bullet("**Transmission.** Every letter of the Quran is mutawātir. Most qudsī reports are āḥād, carried by one or a few narrators at some level, and their chains must be examined.")),
            .longOnly(.bullet("**The challenge.** The Quran dares mankind and jinn to produce its like (17:88). No such challenge is made for any hadith qudsī.")),
            .longOnly(.bullet("**The prayer.** The prayer is valid only with Quran recited in it, and a hadith qudsī recited in its place would not count. Ibn Bāz (may Allah have mercy on him) put it plainly: in the prayer only the Quran is recited.")),
            .longOnly(.bullet("**Reward and rulings.** Reciting the Quran is worship letter by letter, and the rulings of the muṣḥaf, such as touching it only in a state of purity on the view of the four schools, belong to the Quran alone.")),
            .longOnly(.bullet("**Wording.** The Quran may only be recited in the words that came down. A hadith qudsī, like other hadith, may be conveyed by its meaning by a narrator who knows Arabic and what changes a meaning.")),
            .longOnly(.ayah("17:88")),
            .longOnly(.text("The two meet in one famous hadith qudsī. The worshipper recites al-Fātiḥah, which is Quran, and Allah answers each verse, and that answer is the hadith:")),
            .longOnly(.hadith("muslim:395a", cite: "Ṣaḥīḥ Muslim 395", arabic: 64...159, english: [58...248])),
            .longOnly(.text("The verses of al-Fātiḥah within it are the Quran, recited in every unit of every prayer. The words around them are Allah’s reply, reported by the Prophet (peace be upon him) and never recited as Quran. One text holds both kinds of revelation, side by side, and no Muslim has ever confused them.")),
            .figure("prayerHalves"),
        ]),
        ArticleSection("NOT AN ORDINARY HADITH EITHER", [
            .text("Every word of the Prophet (peace be upon him) in matters of religion rests on revelation, as the Quran says of him:"),
            .ayah("53:3-4"),
            .markdown("So the difference between a hadith qudsī and a **hadith nabawī (حَدِيث نَبَوِي)**, a prophetic hadith, is not that one is revealed and the other is not. It is in how each is attributed. In a prophetic hadith the meaning is from revelation and the words are the Prophet’s, and he speaks as himself: “I command you,” “do not do this.” In a hadith qudsī he attributes the words to Allah, and Allah is the one who speaks."),
            .versus(ArticleVersus.Side("A prophetic hadith", arabic: "حَدِيث نَبَوِي", caption: "The meaning is from revelation and **the words are the Prophet’s**. He speaks as himself: “I command you.”"), ArticleVersus.Side("A hadith qudsī", arabic: "حَدِيث قُدسِي", caption: "He **attributes the words to Allah**, and Allah is the one who speaks."), quranic: false),
            .longOnly(.text("The distinction shows even inside a single narration. In the hadith of fasting, the Prophet first reports what Allah said: every deed of the son of Ādam is for him except fasting, which is for Me, and I reward it. Then he continues in his own voice about the fasting person’s shield and his two joys (Ṣaḥīḥ al-Bukhārī 1904). The listener can hear where the words of the Lord end and the words of the Messenger begin.")),
            .longOnly(.hadith("bukhari:1904", cite: "Ṣaḥīḥ al-Bukhārī 1904, Ṣaḥīḥ Muslim 1151", arabic: 37...94, english: [4...142])),
        ]),
        ArticleSection("WHOSE WORDING?", [
            .text("Scholars on both sides agree that a hadith qudsī is revelation and that it is rightly introduced with “Allah said.” They differ over its wording."),
            .longOnly(.markdown("**The first view: its wording and its meaning are from Allah.** Az-Zarqānī called this the well-known view, and Ibn Bāz (may Allah have mercy on him) held it: the hadith qudsī is speech attributed to Allah, attributed to Him by the Prophet, and it is counted as Allah’s speech in wording and meaning, though it does not carry the rulings of the Quran. The Prophet said “Allah said,” and Allah speaks with real speech when He wills, as He spoke to Mūsā (peace be upon him):")),
            .longOnly(.ayah("4:164", words: 10...13)),
            .longOnly(.markdown("**The second view: its meaning is from Allah and its wording is the Prophet’s.** Al-Jurjānī defined it this way in at-Taʿrīfāt, saying that Allah conveyed the meaning by inspiration or in a dream and the Prophet expressed it in his own words, and among the scholars of our time Ibn al-ʿUthaymīn (may Allah have mercy on him) preferred it (Majmūʿ Fatāwā wa-Rasāʾil Ibn al-ʿUthaymīn 9/59-62), while adding that the safest course is not to delve too far into the question.")),
            .longOnly(.text("The practical difference is small, and the facts on the ground are agreed. Narrators conveyed qudsī reports as they conveyed other hadith, so their wording often differs slightly from one chain to another. And on either view the hadith qudsī stands below the Quran, which alone is guarded letter by letter and recited as worship.")),
            .shortOnly(.markdown("**The first view: its wording and its meaning are from Allah.** Az-Zarqānī called this the well-known view, and Ibn Bāz (may Allah have mercy on him) held it.")),
            .shortOnly(.markdown("**The second view: its meaning is from Allah and its wording is the Prophet’s.** Al-Jurjānī defined it this way, and Ibn al-ʿUthaymīn (may Allah have mercy on him) preferred it, while adding that the safest course is not to delve too far into the question.")),
            .tree("The wording of a hadith qudsī", note: "Both views are held within the Sunnah", branches: [
                ArticleBranch("From Allah", "Its wording and its meaning are from Allah. Ibn Bāz held it."),
                ArticleBranch("The Prophet’s", "Its meaning is from Allah and its wording is the Prophet’s. Ibn al-ʿUthaymīn preferred it."),
            ]),
            .callout("Neither view denies that Allah speaks. The Ahl as-Sunnah affirm that Allah speaks with real speech, heard by whom He wills, and that the Quran is His uncreated speech. The difference over the hadith qudsī is only about how its words reached us, and both views are held within the Sunnah.", title: "A Difference Within the Sunnah", icon: "scalemass.fill"),
        ]),
        ArticleSection("HOW IT REACHED HIM", only: .long, [
            .text("The Quran names the ways Allah speaks to a human being:"),
            .ayah("42:51"),
            .text("Ibn Ḥajar notes that a hadith qudsī may have come to the Prophet (peace be upon him) directly or through the angel. Some came in a dream, and the dreams of prophets are revelation. Muʿādh ibn Jabal (may Allah be pleased with him) reports that the Prophet was late for the dawn prayer one morning, prayed it briefly, and then explained:"),
            .hadith("tirmidhi:3235", cite: "Jāmiʿ at-Tirmidhī 3235; graded Ṣaḥīḥ by al-Albānī", arabic: 140...177, english: [104...179]),
            .text("The hadith goes on to teach the deeds that expiate sins and a supplication the Prophet told his Companions to study and learn. At-Tirmidhī records that he asked al-Bukhārī about it and al-Bukhārī called it ḥasan Ṣaḥīḥ, and the Ḥanbalī Ḥāfiẓ Ibn Rajab (d. 795 AH) wrote a whole book on it. Its own words place the vision in sleep, and the Ahl as-Sunnah affirm what it says of Allah as it came, without likening Him to His creation."),
        ]),
        ArticleSection("GRADED LIKE ANY HADITH", [
            .longOnly(.text("A hadith qudsī has no protection that other hadiths lack. The most famous are in al-Bukhārī and Muslim, but many are in the Sunan, and there the graders weigh them chain by chain. This one closes an-Nawawī’s Forty Hadith:")),
            .longOnly(.hadith("tirmidhi:3540", cite: "Jāmiʿ at-Tirmidhī 3540; graded Ṣaḥīḥ by al-Albānī and Aḥmad Shākir", arabic: 41...89, english: [0...106])),
            .longOnly(.text("At-Tirmidhī himself notes that he knows it through this one route only, and its chain contains Kathīr ibn Fāʾid, of whom little is known. Yet Aḥmad Shākir and al-Albānī grade it Ṣaḥīḥ and others ḥasan, and its meaning is carried by other sound reports, among them Abū Dharr’s hadith in Ṣaḥīḥ Muslim: whoever meets Allah with an earth full of sins, associating nothing with Him, Allah meets with as much forgiveness (Ṣaḥīḥ Muslim 2687). That is the science at work on a qudsī text exactly as on any other.")),
            .longOnly(.hadith("muslim:2687a", cite: "Ṣaḥīḥ Muslim 2687", arabic: 65...76, english: [99...130])),
            .shortOnly(.text("A hadith qudsī has no protection that other hadiths lack. The most famous are in al-Bukhārī and Muslim, but many are in the Sunan, and there the graders weigh them chain by chain.")),
            .text("The same science rejects qudsī sayings that have no chain at all. Two are widely quoted, especially in Ṣūfī writing:"),
            .markdown("**“I was a hidden treasure, and I wished to be known, so I created creation.”** Ibn Taymiyyah (may Allah have mercy on him) said it is not the speech of the Prophet, and that he knew no chain for it, sound or weak."),
            .markdown("**“My heavens and My earth do not contain Me, but the heart of My believing servant contains Me.”** Ibn Taymiyyah said it is found among the reports of the People of the Book and has no known chain from the Prophet."),
            .table("Quoted as qudsī, with no chain", columns: ["The saying", "Ibn Taymiyyah’s verdict"], rows: [
                ["“I was a hidden treasure, and I wished to be known, so I created creation.”", "Not the speech of the Prophet ﷺ; he knew no chain for it, sound or weak"],
                ["“My heavens and My earth do not contain Me, but the heart of My believing servant contains Me.”", "Found among the reports of the People of the Book, with no known chain from the Prophet ﷺ"],
            ]),
            .text("A saying does not become revelation because it begins with “Allah says.” If anything, that opening calls for more care, because whoever forges it lies about Allah as well as His Messenger."),
            .door(.article("HadithScienceFabricationView")),
        ]),
        ArticleSection("WORDS THAT SHAPE A LIFE", [
            .text("The authentic qudsī hadiths are few compared with the whole Sunnah, but they reach the centre of a believer’s life. A few, with what the scholars drew from them:"),
            .markdown("**Sincerity.** Allah does not share a deed with a partner:"),
            .hadith("muslim:2985", cite: "Ṣaḥīḥ Muslim 2985", arabic: 34...51, english: [0...36]),
            .markdown("**Need.** The long hadith of Abū Dharr reminds every servant that he is astray until guided, hungry until fed, and answerable only for what he did:"),
            .hadith("muslim:2577a", cite: "Ṣaḥīḥ Muslim 2577", arabic: 182...204, english: [296...334]),
            .longOnly(.markdown("**Drawing near.** The friend of Allah (walī) is the one who does the obligations first and then keeps adding voluntary deeds:")),
            .longOnly(.hadith("bukhari:6502", cite: "Ṣaḥīḥ al-Bukhārī 6502", arabic: 35...102, english: [4...152])),
            .longOnly(.text("“I become his hearing” does not mean that Allah dwells in the servant, as the pantheists claim. The same hadith keeps the two apart: the servant asks and Allah gives, the servant seeks refuge and Allah protects. Ibn al-ʿUthaymīn explains that the meaning is that Allah guides his hearing, sight, hand and foot, so that he hears, sees, acts and walks only in what pleases Allah.")),
            .longOnly(.markdown("**Mercy toward people.** On the Day of Resurrection Allah will say, “I was sick and you did not visit Me”:")),
            .longOnly(.hadith("muslim:2569", cite: "Ṣaḥīḥ Muslim 2569", arabic: 30...68, english: [0...86])),
            .longOnly(.text("The hadith explains itself: the one who was sick was a servant, and Allah is never sick. This is not a reading forced onto the text from outside, which is why the scholars of the Sunnah who refuse to twist the attributes accept it: the words of the hadith give the meaning.")),
            .markdown("**The last third of the night.** The Prophet (peace be upon him) reports Allah’s call in the hour before dawn:"),
            .hadith("bukhari:1145", cite: "Ṣaḥīḥ al-Bukhārī 1145", arabic: 35...60, english: [5...68]),
            .text("The Salaf passed this hadith on as it came, affirming a real descent that befits Allah’s majesty, without asking how and without likening it to the movement of creatures; Ibn Taymiyyah devoted a whole treatise to it. Its lesson is an invitation: the night has an hour when the door is open."),
            .longOnly(.table("Five qudsī hadiths and their lessons", columns: ["Lesson", "The hadith"], rows: [
                ["Sincerity", "Allah does not share a deed with a partner (Ṣaḥīḥ Muslim 2985)"],
                ["Need", "Every servant is astray until guided and hungry until fed (Ṣaḥīḥ Muslim 2577)"],
                ["Drawing near", "The friend of Allah does the obligations first, then keeps adding voluntary deeds (Ṣaḥīḥ al-Bukhārī 6502)"],
                ["Mercy toward people", "“I was sick and you did not visit Me”: the one who was sick was a servant (Ṣaḥīḥ Muslim 2569)"],
                ["The last third of the night", "Allah’s call in the hour before dawn (Ṣaḥīḥ al-Bukhārī 1145)"],
            ])),
        ]),
        ArticleSection("THE COLLECTIONS", only: .long, [
            .text("The great collections do not set the qudsī hadiths apart: they sit in the Ṣaḥīḥs, the Sunan and the Musnads under their subjects, and some are among the oldest written hadith we have: the hadith that Allah has prepared for His righteous servants what no eye has seen is in the first-century Ṣaḥīfah of Hammām ibn Munabbih (Ṣaḥīḥ al-Bukhārī 7498)."),
            .hadith("bukhari:7498", cite: "Ṣaḥīḥ al-Bukhārī 7498", arabic: 30...46, english: [4...35]),
            .text("Later scholars gathered them:"),
            .bullet("**Al-Itḥāfāt as-Saniyyah,** the title of two collections, one by ʿAbd ar-Raʾūf al-Munāwī (d. 1031 AH) and one by Muḥammad al-Madanī (d. 1200 AH). They gathered generously, and their contents still need checking."),
            .bullet("**Aṣ-Ṣaḥīḥ al-Musnad min al-Aḥādīth al-Qudsiyyah,** by the Egyptian scholar Muṣṭafā al-ʿAdawī, which keeps only the authentic."),
            .bullet("**Forty Hadith Qudsī,** a selection by Ezzeddin Ibrāhīm and Denys Johnson-Davies, each hadith given with its source, most from al-Bukhārī and Muslim. It is the collection most English readers meet first."),
            .text("An-Nawawī’s Forty Hadith includes several, among them three: the hadith of injustice (its 24th), of the friend of Allah (its 38th) and of forgiveness (its 42nd and last). A reader who knows those three already holds much of what the qudsī hadiths teach."),
        ]),
        ArticleSection("COMMON QUESTIONS", [
            .markdown("**Is a hadith qudsī greater than the Quran, since Allah is speaking?**"),
            .text("No. The Quran is the highest of all speech: preserved in every letter, inimitable, recited in the prayer and in worship. Allah speaks in the Quran on every page, and the hadith qudsī stands below it on either view of its wording."),
            .longOnly(.markdown("**Can I recite a hadith qudsī in my prayer?**")),
            .longOnly(.text("Not in place of the Quran: the recitation of the prayer is Quran only, and al-Fātiḥah is required. A Muslim may of course remember a hadith qudsī and act on it, and a supplication taught in one may be used like any authentic supplication.")),
            .longOnly(.markdown("**Is every “Allah says” in a book a hadith qudsī?**")),
            .longOnly(.text("No. Some are verses of the Quran, some are authentic qudsī hadiths, and some are sayings of the People of the Book or of preachers with no chain at all. The test is the same as for any hadith: which book, which chain, and what grade.")),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("A hadith qudsī is the Prophet (peace and blessings be upon him) relating what his Lord said. It is revelation, but it is not the Quran: it is not recited in the prayer, poses no challenge, may be narrated by meaning, and is graded through its chains like every other hadith. Scholars of the Sunnah differ over whether its wording is Allah’s or the Prophet’s, while agreeing that its meaning is from Allah. Its authentic texts, on sincerity, need, nearness and mercy, are among the most precious words a Muslim can carry."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .term("Hadith Qudsī", arabic: "حَدِيث قُدسِي", meaning: "A hadith in which the Prophet ﷺ relates words from **Allah**, who speaks in the first person. Also called the divine (ilāhī) or lordly (rabbānī) hadith."),
            .term("Hadith Nabawī", arabic: "حَدِيث نَبَوِي", meaning: "A **prophetic** hadith: the Prophet’s own words, deeds or approval. Revelation in meaning, attributed to him rather than to Allah."),
            .term("Taḥaddī", arabic: "تَحَدِّي", meaning: "The **challenge** to produce the like of the Quran (17:88). It belongs to the Quran alone and marks one of the clearest differences from the hadith qudsī."),
            .term("Ar-Riwāyah bi-l-Maʿnā", arabic: "الرِّوَايَةُ بِالمَعنَى", meaning: "**Narrating by meaning**: conveying a report in one’s own words while keeping its sense exactly. Allowed for hadith, including the qudsī, and never for the Quran."),
        ]),
    ]
}

struct HadithScienceGradesView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "HadithScienceGradesView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("How to Read a Hadith’s Grade")
        .englishArticle().selectableArticleList(article: "HadithScienceGradesView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: a line like “Sunan Abī Dāwūd 4607; graded Ṣaḥīḥ by al-Albānī” says which book holds a report, where in it, and which scholar judged it. Reading it well means knowing what the words of the verdict mean (Ṣaḥīḥ and ḥasan in themselves or by support, a sound chain as against a sound hadith, at-Tirmidhī’s “ḥasan Ṣaḥīḥ”), why careful graders sometimes disagree, where the two Ṣaḥīḥs and the Sunan stand, what the scholars said about weak hadith in matters of virtue, and what a Muslim who is not a specialist should do with all of it."),
            .hadith("abudawud:4607", cite: "Sunan Abī Dāwūd 4607; graded Ṣaḥīḥ by al-Albānī", arabic: 112...132, english: [159...192]),
            .root("sahih"),
        ]),
        ArticleSection("READING THE LINE", [
            .text("A citation has three parts. The book: Ṣaḥīḥ al-Bukhārī, Sunan Abī Dāwūd, Jāmiʿ at-Tirmidhī, and so on. The number: its place in that book. And, outside the two Ṣaḥīḥs, the verdict with the name of the one who gave it."),
            .tree("A hadith citation", note: "“Sunan Abī Dāwūd 4607; graded Ṣaḥīḥ by al-Albānī”", branches: [
                ArticleBranch("Book", "Sunan Abī Dāwūd: the book that holds it."),
                ArticleBranch("Number", "4607: its place in that book."),
                ArticleBranch("Verdict", "Ṣaḥīḥ, and the scholar who judged it."),
            ]),
            .longOnly(.text("The number belongs to an edition, not to the author. Al-Bukhārī and Muslim did not number their hadiths; the numbers most people use for Ṣaḥīḥ Muslim and Sunan Ibn Mājah, for example, were given by the Egyptian editor Muḥammad Fuʾād ʿAbd al-Bāqī in the twentieth century. Other editions count differently, which is why the same hadith can carry two numbers in two books, and why a citation should say which numbering it follows when it matters.")),
            .longOnly(.text("The verdict is the part that needs the most care. Here is a hadith from at-Tirmidhī with his own grading still attached at the end of the Arabic, where he gives it after nearly every report:")),
            .longOnly(.hadith("tirmidhi:3926", cite: "Jāmiʿ at-Tirmidhī 3926; graded Ṣaḥīḥ by al-Albānī and Aḥmad Shākir", arabic: 38...64, english: [9...43])),
            .longOnly(.markdown("The Prophet Muḥammad (peace and blessings be upon him) said it to Makkah as he left it. At-Tirmidhī’s own words follow: **hādhā ḥadīthun ḥasanun ṣaḥīḥun gharībun min hādhā l-wajh (هَذَا حَدِيثٌ حَسَنٌ صَحِيحٌ غَرِيبٌ مِن هَذَا الوَجهِ)**, “this hadith is ḥasan Ṣaḥīḥ, gharīb from this route.” Five modern graders have also weighed it: Aḥmad Shākir and al-Albānī (may Allah have mercy on them) call it Ṣaḥīḥ, Bashshār ʿAwwād Maʿrūf ḥasan Ṣaḥīḥ, and the Darussalam editors and Zubayr ʿAlī Zaʾī ḥasan. Every one of them accepts it. What they differ over is the degree, and the rest of this page explains why.")),
            .shortOnly(.text("The number belongs to an edition, not to the author, which is why the same hadith can carry two numbers in two books.")),
            .shortOnly(.text("The verdict is the part that needs the most care. When several graders weigh the same report, they often all accept it and differ only over its degree, and the rest of this page explains why.")),
        ]),
        ArticleSection("THE WORDS OF THE VERDICT", [
            .text("The grades run from Ṣaḥīḥ at the top to mawḍūʿ at the bottom:"),
            .gradeLadder,
            .longOnly(.text("Each of the two accepted grades has two kinds. A report that meets the conditions through its own chain is Ṣaḥīḥ or ḥasan li-dhātihi, “in itself.” A report whose own chain falls a little short, but which is lifted by other routes or supporting reports, is Ṣaḥīḥ or ḥasan li-ghayrihi, “by virtue of others.” Below them the weak grades also have degrees: Ḍaʿīf (weak), Ḍaʿīf jiddan (very weak), munkar (a weak narrator contradicting stronger ones), and mawḍūʿ (forged). Only the mild kind of weakness can ever be lifted by support; a liar’s report stays a lie however many times it is copied.")),
            .longOnly(.text("One short hadith shows the whole vocabulary at work:")),
            .longOnly(.hadith("abudawud:2", cite: "Sunan Abī Dāwūd 2; graded Ṣaḥīḥ by al-Albānī", arabic: 27...35, english: [0...19])),
            .longOnly(.text("Four graders give four verdicts on it. Muḥammad Muḥyī ad-Dīn ʿAbd al-Ḥamīd and al-Albānī say Ṣaḥīḥ. Shuʿayb al-Arnāʾūṭ says Ṣaḥīḥ li-ghayrihi. Zubayr ʿAlī Zaʾī says Ḍaʿīf. They are not disagreeing about the facts. Its chain runs through Ismāʿīl ibn ʿAbd al-Malik, whom Ibn Ḥajar describes as truthful but given to many mistakes, and through Abū az-Zubayr, who sometimes concealed whom he heard from, and here says only “from Jābir.” Taken alone, that chain is weak, which is Zubayr ʿAlī Zaʾī’s verdict on it. But the hadith just before it in the same book reports the same practice from al-Mughīrah ibn Shuʿbah (may Allah be pleased with him) through a better chain (Sunan Abī Dāwūd 1), and with that support the meaning is established, which is what “Ṣaḥīḥ li-ghayrihi” says outright and what al-Albānī’s “Ṣaḥīḥ” means as a verdict on the hadith rather than on one chain.")),
            .longOnly(.hadith("abudawud:1", cite: "Sunan Abī Dāwūd 1; graded ḥasan ṣaḥīḥ by al-Albānī", arabic: 30...40, english: [0...14])),
            .longOnly(.table("One hadith, four graders", columns: ["Grader", "Verdict"], rows: [
                ["Muḥammad Muḥyī ad-Dīn ʿAbd al-Ḥamīd", "Ṣaḥīḥ"],
                ["Al-Albānī", "Ṣaḥīḥ"],
                ["Shuʿayb al-Arnāʾūṭ", "Ṣaḥīḥ li-ghayrihi"],
                ["Zubayr ʿAlī Zaʾī", "Ḍaʿīf"],
            ], note: "Sunan Abī Dāwūd 2. Taken alone, its chain is weak. The hadith before it reports the same practice through a better chain, and with that support the meaning is established.")),
            .longOnly(.callout("A grade of Ḍaʿīf on one chain is not always a verdict that the Prophet never said it. Sometimes it means only: this chain alone does not prove it. Read the other graders, and look for the supporting reports before concluding anything.", title: "One Chain or the Whole Hadith?", icon: "magnifyingglass")),
            .shortOnly(.text("Each of the two accepted grades has two kinds: Ṣaḥīḥ or ḥasan li-dhātihi, “in itself,” when its own chain meets the conditions, and li-ghayrihi, “by virtue of others,” when a chain a little short is lifted by other routes or supporting reports. Only the mild kind of weakness can ever be lifted by support; a liar’s report stays a lie however many times it is copied.")),
        ]),
        ArticleSection("A SOUND CHAIN IS NOT YET A SOUND HADITH", [
            .markdown("Some verdicts speak only about the chain. **Isnāduhu Ṣaḥīḥ (إِسنَادُهُ صَحِيحٌ)**, “its chain is sound,” is a step short of **Ṣaḥīḥ**. Ibn aṣ-Ṣalāh explains why: a chain of trustworthy men can still carry a report that is shādh, contradicting stronger narrators, or that has a hidden defect, so a critic who says only that the chain is sound has not yet vouched for the hadith. He adds that when a reliable Ḥāfiẓ says it and mentions no defect, the apparent meaning is that he judges the hadith sound as well."),
            .longOnly(.markdown("A related phrase is easier to misread. In Majmaʿ az-Zawāʾid, al-Haythamī often writes **rijāluhu rijāl aṣ-Ṣaḥīḥ (رِجَالُهُ رِجَالُ الصَّحِيحِ)**, “its men are the men of the Ṣaḥīḥ”: every narrator is one al-Bukhārī or Muslim used. That says nothing about whether each heard from the next, whether a mudallis concealed a link, or whether the report has a hidden defect. It is a description of the narrators, not a grade.")),
            .longOnly(.markdown("The same caution applies to al-Ḥākim’s **Ṣaḥīḥ ʿalā sharṭ ash-shaykhayn**, “sound on the condition of the two shaykhs,” in his Mustadrak. It means he judged that its narrators meet the standard of al-Bukhārī and Muslim, not that either of them narrated it, and adh-Dhahabī’s summary of the Mustadrak often agrees with him and often does not. In modern editions, Zubayr ʿAlī Zaʾī’s “isnād ḥasan” and Shuʿayb al-Arnāʾūṭ’s “its chain is weak, and the hadith is ḥasan by its supports” draw the same line between the chain and the hadith in a single sentence.")),
            .shortOnly(.text("In the same way, al-Haythamī’s “its men are the men of the Ṣaḥīḥ” describes the narrators, not the grade: it says nothing about whether each heard from the next. And al-Ḥākim’s “sound on the condition of the two shaykhs” means only that he judged its narrators to meet the standard of al-Bukhārī and Muslim, not that either of them narrated it.")),
            .table("Phrases that stop short of “Ṣaḥīḥ”", columns: ["The phrase", "What it says, and what it does not"], rows: [
                ["“Its chain is sound”", "A verdict on the chain: the report can still be shādh or have a hidden defect"],
                ["“Its men are the men of the Ṣaḥīḥ”", "Al-Haythamī’s phrase describes the narrators, not whether each heard from the next"],
                ["“Sound on the condition of the two shaykhs”", "Al-Ḥākim judged its narrators to meet the standard of al-Bukhārī and Muslim, not that either narrated it"],
            ]),
            .figure("sahihTests"),
        ]),
        ArticleSection("AT-TIRMIDHĪ'S ḤASAN ṢAḤĪḤ", [
            .longOnly(.text("At-Tirmidhī (d. 279 AH) made ḥasan a common grade, and he defined what he meant by it at the end of his book:")),
            .longOnly(.quote(text: "“Every hadith that is narrated with no one in its chain accused of lying, that is not shādh, and that is narrated by more than one route in the like of it: that is, with us, a ḥasan hadith.” (at-Tirmidhī, al-ʿIlal aṣ-Ṣaghīr at the end of his Jāmiʿ, 5/758)", arabic: "كُلُّ حَدِيثٍ يُروَى لَا يَكُونُ فِي إِسنَادِهِ مَن يُتَّهَمُ بِالكَذِبِ، وَلَا يَكُونُ الحَدِيثُ شَاذًّا، وَيُروَى مِن غَيرِ وَجهٍ نَحوَ ذَاكَ، فَهُوَ عِندَنَا حَدِيثٌ حَسَنٌ", dimmed: true)),
            .longOnly(.text("His ḥasan, in other words, is close to what later scholars call ḥasan li-ghayrihi: a chain free of liars and supported by other routes. But he also often joins two grades, “ḥasan Ṣaḥīḥ,” which puzzled later scholars, since a hadith cannot be both a little below Ṣaḥīḥ and Ṣaḥīḥ at once. Ibn Ḥajar gave the answer most have followed:")),
            .longOnly(.quote(text: "“If the two are joined, it is because of hesitation over the narrator where he is alone in it; otherwise it is with regard to two chains.” (Ibn Ḥajar, Nukhbat al-Fikar, p. 53)", arabic: "فَإِن جُمِعَا فَلِلتَّرَدُّدِ فِي النَّاقِلِ حَيثُ التَّفَرُّدُ، وَإِلَّا فَبِاعتِبَارِ إِسنَادَينِ", dimmed: true)),
            .longOnly(.text("So when a hadith has one chain, “ḥasan Ṣaḥīḥ” means: Ṣaḥīḥ on one critic’s view of its narrator and ḥasan on another’s, and at-Tirmidhī leaves both in place. When it has two chains, one is ḥasan and the other Ṣaḥīḥ. Either way, “ḥasan Ṣaḥīḥ” is stronger than ḥasan alone. The phrase was not his invention: he records that he asked al-Bukhārī about a hadith and al-Bukhārī answered that it is ḥasan ṣaḥīḥ (Jāmiʿ at-Tirmidhī 3235). And when he adds “gharīb,” as he did above, he is saying that the report comes through a single line at some point, which does not by itself weaken it.")),
            .longOnly(.hadith("tirmidhi:3235", cite: "Jāmiʿ at-Tirmidhī 3235; graded Ṣaḥīḥ by al-Albānī", arabic: 302...313, text: "“I asked Muḥammad ibn Ismāʿīl about this hadith, and he said: This hadith is ḥasan Ṣaḥīḥ.”")),
            .longOnly(.text("Later critics such as adh-Dhahabī observed that at-Tirmidhī was at times generous in his gradings, so his verdict is weighed beside the others rather than taken alone, as the modern graders do.")),
            .shortOnly(.text("At-Tirmidhī (d. 279 AH) made ḥasan a common grade, and by it he meant a chain with no one accused of lying, a report that is not shādh, narrated by more than one route. He also often joins two grades, “ḥasan Ṣaḥīḥ,” and Ibn Ḥajar gave the answer most have followed: when a hadith has one chain, the phrase means Ṣaḥīḥ on one critic’s view of its narrator and ḥasan on another’s; when it has two, one is ḥasan and the other Ṣaḥīḥ. Either way, “ḥasan Ṣaḥīḥ” is stronger than ḥasan alone, and “gharīb” beside it says only that the report comes through a single line at some point.")),
        ]),
        ArticleSection("WHY GRADERS DIFFER", [
            .longOnly(.text("The rules are shared; applying them to particular men and routes is expert judgment. Careful scholars part ways for a few recurring reasons:")),
            .longOnly(.step("1. **A narrator is judged differently.** One early critic calls a man trustworthy and another weak, and a later grader must decide whose words carry more weight, especially when the criticism is explained.")),
            .longOnly(.step("2. **Support is counted differently.** Whether several weak routes lift one another depends on how weak each is and whether they are truly independent. Al-Albānī was readier than some to lift a report by its routes; Zubayr ʿAlī Zaʾī often graded the chain before him on its own.")),
            .longOnly(.step("3. **A hidden defect is seen or not seen.** One grader finds that a trusted narrator erred in this particular report; another does not.")),
            .longOnly(.step("4. **Scholars revise.** Al-Albānī changed a number of his own verdicts over the decades as he found new routes, and his revisions have been gathered in a book. A grade should be checked against a scholar’s later works where it can be.")),
            .longOnly(.text("The graders whose names appear most often beside the Sunan today:")),
            .longOnly(.bullet("**Aḥmad Muḥammad Shākir (1892–1958),** the Egyptian judge and Ḥāfiẓ who edited part of at-Tirmidhī and a large part of the Musnad of Aḥmad.")),
            .longOnly(.bullet("**Muḥammad Nāṣir ad-Dīn al-Albānī (1914–1999),** whose Ṣaḥīḥ and Ḍaʿīf editions of the four Sunan, Irwāʾ al-Ghalīl and two Silsilahs grade tens of thousands of reports.")),
            .longOnly(.bullet("**Shuʿayb al-Arnāʾūṭ (1928–2016),** who led the editing of the Musnad of Aḥmad and of the Sunan with full notes on every chain.")),
            .longOnly(.bullet("**Bashshār ʿAwwād Maʿrūf,** the Iraqi editor of at-Tirmidhī, Ibn Mājah and Tahdhīb al-Kamāl.")),
            .longOnly(.bullet("**Zubayr ʿAlī Zaʾī (1957–2013),** the Pakistani hadith scholar whose gradings accompany several Urdu and English editions.")),
            .longOnly(.bullet("**The Darussalam editors,** whose verdicts are printed with the publisher’s English translations of the Sunan.")),
            .shortOnly(.text("The rules are shared; applying them to particular men and routes is expert judgment, and careful scholars part ways for a few recurring reasons. A narrator is judged differently by the early critics. Support is counted differently, al-Albānī being readier than some to lift a report by its routes. A hidden defect is seen by one grader and not by another. And scholars revise: al-Albānī changed a number of his own verdicts over the decades as he found new routes.")),
            .text("When they agree, a reader can be at ease. When they differ, the difference is itself information: it tells him the report is debated, and that a scholar who gives reasons deserves more attention than one who gives only a word."),
            .figure("graderLives"),
        ]),
        ArticleSection("THE TWO ṢAḤĪḤS AND THE SUNAN", [
            .longOnly(.text("Not every book stands at the same height, and a citation’s book already says something about its grade.")),
            .longOnly(.markdown("**Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim.** Both authors set out to include only sound hadith, and the Ummah received their books with acceptance, which is why their hadiths are cited without a grade. A small number of their reports were questioned by critics such as ad-Dāraquṭnī, and those discussions are known and answered in detail; they do not touch the standing of the books.")),
            .longOnly(.markdown("**Sunan Abī Dāwūd.** In his letter to the people of Makkah, Abū Dāwūd wrote that he gathered the Ṣaḥīḥ and what resembles and approaches it, that he pointed out any report with serious weakness, and that what he left without comment is fit (Ṣāliḥ), some sounder than others. The later graders read that silence carefully: “fit” includes reports that are only good enough to support others.")),
            .longOnly(.markdown("**Jāmiʿ at-Tirmidhī.** At-Tirmidhī grades as he goes, names the Companions who narrate the same meaning, and records the practice of the jurists, so his book teaches the science while it narrates.")),
            .longOnly(.markdown("**Sunan an-Nasāʾī.** The smaller Sunan, al-Mujtabā, is counted among the most careful of the four in its choice of narrators.")),
            .longOnly(.markdown("**Sunan Ibn Mājah.** It holds the most weak reports of the six, and a few forged ones, among them a hadith praising the author’s own city of Qazwīn. Ibn Ṭāhir al-Maqdisī (d. 507 AH) was among the first to count it the sixth book, and some scholars preferred the Muwaṭṭaʾ of Mālik or the Sunan of ad-Dārimī in its place.")),
            .longOnly(.text("Outside the six, the Musnad of Aḥmad is vast and mostly sound, the Mustadrak of al-Ḥākim is lenient, and every report in them is graded on its own.")),
            .longOnly(.table("Where each book stands", columns: ["Book", "Its standing"], rows: [
                ["The two Ṣaḥīḥs", "Compiled to hold only sound hadith, and cited without a grade"],
                ["Sunan Abī Dāwūd", "The Ṣaḥīḥ and what approaches it, with serious weakness pointed out"],
                ["Jāmiʿ at-Tirmidhī", "Grades as it goes"],
                ["Sunan an-Nasāʾī", "Among the most careful of the four in its choice of narrators"],
                ["Sunan Ibn Mājah", "The most weak reports of the six, and a few forged ones"],
                ["Musnad of Aḥmad", "Vast and mostly sound"],
                ["Mustadrak of al-Ḥākim", "Lenient"],
            ], note: "Outside the two Ṣaḥīḥs, a citation carries the verdict and the name of the one who gave it.")),
            .shortOnly(.text("Not every book stands at the same height. The hadiths of al-Bukhārī and Muslim are cited without a grade, because both authors set out to include only sound hadith and the Ummah received their books with acceptance. In the Sunan of Abū Dāwūd, at-Tirmidhī, an-Nasāʾī and Ibn Mājah, every report is graded on its own, and the Sunan of Ibn Mājah holds the most weak reports of the six, and a few forged ones.")),
            .figure("hadithBooks"),
            .door(.article("HadithPreservationView")),
        ]),
        ArticleSection("WEAK HADITH AND DEEDS OF VIRTUE", [
            .root("daif"),
            .longOnly(.text("Some early imāms spoke of being stricter with reports on the lawful and the unlawful than with reports on virtues. Imām Aḥmad and ʿAbd ar-Raḥmān ibn Mahdī are reported, by al-Khaṭīb al-Baghdādī in al-Kifāyah, to have said that when they narrated on the lawful and unlawful they were strict about the chains, and when they narrated on virtues and the like they were lenient. Later scholars turned that leniency into conditions, and Ibn Ḥajar’s three, recorded by his student as-Sakhāwī, became the best known:")),
            .longOnly(.step("1. **The weakness is not severe.** No report from a liar, from one accused of lying, or from one whose mistakes are gross.")),
            .longOnly(.step("2. **The deed falls under a principle already established** by sound evidence, so the report adds encouragement, not a new practice.")),
            .longOnly(.step("3. **The one who acts on it does not believe it is established** from the Prophet (peace be upon him), but acts out of caution.")),
            .longOnly(.text("Ibn Taymiyyah (may Allah have mercy on him) explained what the early imāms had meant. A weak hadith cannot make anything recommended, because declaring a deed recommended is a ruling of the Sharīʿah and needs sound proof. What they allowed was narrating a report not known to be a lie about the reward of a deed whose worth was already proven, in hope of that reward. He also pointed out that the “weak” of the early imāms included much of what later scholars call ḥasan.")),
            .longOnly(.text("Other scholars did not act on weak hadith even in virtues. Aḥmad Shākir wrote in al-Bāʿith al-Ḥathīth that rulings and virtues are alike in this, and that the only proof is what is Ṣaḥīḥ or ḥasan; al-Albānī argued the same at length in the introduction to his Ṣaḥīḥ at-Targhīb wa-t-Tarhīb. Their reasons were practical as well as principled: the sound Sunnah already holds more virtue than a lifetime can exhaust; the conditions are seldom kept, so weak reports end up quoted as if they were established; and a weak report yields only a faint presumption, while the Quran warns that conjecture avails nothing against the truth (53:28).")),
            .longOnly(.ayah("53:28")),
            .shortOnly(.text("Some early imāms, Aḥmad and ʿAbd ar-Raḥmān ibn Mahdī among them, are reported to have been strict about the chains of reports on the lawful and the unlawful and lenient with reports on virtues. Later scholars turned that leniency into conditions: the weakness is not severe, the deed falls under a principle already established by sound evidence, and the one who acts on it does not believe it is established from the Prophet (peace be upon him). Other scholars, Aḥmad Shākir and al-Albānī among them, did not act on weak hadith even in virtues: the sound Sunnah already holds more virtue than a lifetime can exhaust.")),
            .versus(ArticleVersus.Side("Allowed on conditions", caption: "Later scholars: the weakness is **not severe**, the deed falls under **a principle already established**, and the report is not believed to be established."), ArticleVersus.Side("Not acted on", caption: "Aḥmad Shākir and al-Albānī: not **even in virtues**. What the sound Sunnah gives is enough."), quranic: false),
            .callout("Every scholar who allowed it forbade presenting a weak report as the Prophet’s established word, forbade using what is severely weak, and forbade building a new act of worship on it. The safest course is al-Albānī’s: what the sound Sunnah gives is enough.", title: "Where Both Sides Agree", icon: "checkmark.seal.fill"),
        ]),
        ArticleSection("WHAT THE NON-SPECIALIST SHOULD DO", [
            .text("Grading is a craft that takes a lifetime, and the Quran does not ask every Muslim to master every craft. It asks him to turn to those who know:"),
            .ayah("16:43", words: 8...14),
            .longOnly(.text("For hadith, that means relying on the verdicts of trustworthy graders and not on one’s own taste. Ibn aṣ-Ṣalāh held that in later centuries a scholar should rely on the gradings of the earlier imāms rather than grade anew; an-Nawawī held that a qualified scholar may still grade, and the later scholars followed an-Nawawī, but no one held that an unqualified reader may. In practice:")),
            .shortOnly(.text("For hadith, that means relying on the verdicts of trustworthy graders and not on one’s own taste. In practice:")),
            .step("1. **In al-Bukhārī or Muslim?** Then it is established. Read it in context and with the explanation of the scholars."),
            .step("2. **Outside them?** Look for the grade and the grader. Prefer a verdict that gives its reasons."),
            .step("3. **Graders differ?** Follow the one whose knowledge and method you trust most, and say honestly that the report is disputed. Do not pick whichever verdict suits what you already wanted."),
            .step("4. **No source at all?** Do not attribute it to the Prophet (peace be upon him). Ask someone who knows, or leave it."),
            .longOnly(.text("Reliable places to look include the grade lines that sunnah.com prints with each grader’s name, the hadith encyclopedia of ad-Durar as-Saniyyah, which gathers the classical and modern verdicts on a report, al-Albānī’s editions of the Sunan, and the answers of scholars at IslamQA.")),
            .figure("beforeYouShare"),
            .door(.link("https://sunnah.com", title: "Sunnah.com", subtitle: "The collections in Arabic and English, with graders’ verdicts")),
            .door(.link("https://dorar.net/hadith", title: "Ad-Durar as-Saniyyah", subtitle: "Hadith encyclopedia: search in Arabic, read the verdicts")),
            .door(.article("HadithScienceTermsView")),
        ]),
        ArticleSection("COMMON QUESTIONS", only: .long, [
            .markdown("**Does “graded Ṣaḥīḥ by al-Albānī” mean only al-Albānī thinks so?**"),
            .text("No. It names the grader the citation relies on, usually because his verdict is the most widely available. Others may agree, as Aḥmad Shākir does on many reports, and some may differ. A citation that names its grader is being honest about where the verdict came from."),
            .markdown("**If scholars disagree, can I use the hadith at all?**"),
            .text("A Muslim who follows a trustworthy scholar’s grading in good faith is excused, even where others disagree, just as in questions of law. What he should not do is hide the disagreement, or treat a disputed report as if it were as certain as a hadith of al-Bukhārī."),
            .markdown("**Why are hadiths of al-Bukhārī and Muslim cited without a grade?**"),
            .text("Because the books themselves are the grade. Their authors applied the strictest conditions, generations of critics examined their chains, and the Ummah accepted them. Adding “graded Ṣaḥīḥ by” to a hadith of al-Bukhārī would add nothing."),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("A hadith’s citation names its book, its place in a particular edition, and, outside the two Ṣaḥīḥs, the scholar whose verdict it relies on. Ṣaḥīḥ and ḥasan come in themselves or by support; a sound chain is not yet a sound hadith; at-Tirmidhī’s ḥasan Ṣaḥīḥ is a mark of strength, not confusion. Graders differ over narrators, supports and hidden defects, and the difference is itself worth knowing. Weak reports were never the foundation of anything in the religion, and the safest course is the one al-Albānī took: to leave them aside. For the Muslim who is not a specialist, the Quran’s instruction is enough: ask those who know, and follow the verdicts they give with their reasons."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .term("Ṣaḥīḥ li-Ghayrihi", arabic: "صَحِيح لِغَيرِه", meaning: "“**Sound by virtue of others**”: a report whose own chain is ḥasan, lifted to Ṣaḥīḥ by other routes or supporting reports."),
            .term("Ḥasan li-Ghayrihi", arabic: "حَسَن لِغَيرِه", meaning: "“**Good by virtue of others**”: a report whose own chain is mildly weak, lifted to ḥasan by support. Severe weakness, such as a liar in the chain, cannot be lifted."),
            .term("Isnāduhu Ṣaḥīḥ", arabic: "إِسنَادُهُ صَحِيحٌ", meaning: "“**Its chain is sound**”: a verdict on the chain alone, one step short of declaring the hadith itself Ṣaḥīḥ, since the text may still be shādh or defective."),
            .term("Taṣḥīḥ and Taḍʿīf", arabic: "تَصحِيح وَتَضعِيف", meaning: "**Grading as sound** and **grading as weak**: the critic’s two verdicts. Taṣḥīḥ is a judgment on evidence, not a compliment."),
        ]),
    ]
}

struct HadithScienceOrientalistsView: View {
    var body: some View {
        List {
            Group {
                ArticleSectionsView(sections: Self.sections)

                ArticleSourcesSection(article: "HadithScienceOrientalistsView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Goldziher, Schacht and the Western Critics")
        .englishArticle().selectableArticleList(article: "HadithScienceOrientalistsView")
    }

    static let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [
            .text("In short: from the late nineteenth century, European scholars argued that most hadith were not the words of the Prophet Muḥammad (peace and blessings be upon him) but the products of later disputes, projected back onto him with invented chains. Ignaz Goldziher made the case in 1890; Joseph Schacht sharpened it for legal hadith in 1950 with his theories of chains that grew backwards, the “common link” and the argument from silence; G. H. A. Juynboll carried it further. They were answered from the sources by Muṣṭafā as-Sibāʿī and Muḥammad Muṣṭafā al-Aʿẓamī, from the early documents by Fuat Sezgin and Nabia Abbott, and from within Western method itself by Harald Motzki and Gregor Schoeler, whose work traced reports back into the first century. The documents, above all the Ṣaḥīfah of Hammām ibn Munabbih, now stand against the sceptics’ central claim."),
            .figure("orientalistYears"),
        ]),
        ArticleSection("THE QUESTION THEY ASKED", [
            .longOnly(.markdown("The **orientalists (المُستَشرِقُون)** were European scholars of the languages and history of the East. The best of them read the Arabic sources with great learning, and their work on hadith deserves to be stated fairly before it is answered. They approached the hadith as historians who do not accept prophethood, using the methods of source criticism developed for the Bible and the classics, and their question was a historian’s question: when can a given report first be shown to exist, and who put it into circulation?")),
            .shortOnly(.markdown("The **orientalists (المُستَشرِقُون)** were European scholars of the languages and history of the East. They approached the hadith as historians who do not accept prophethood, and their question was a historian’s question: when can a given report first be shown to exist, and who put it into circulation?")),
            .text("Their answers matter to Muslims for a simple reason. Most modern doubts about the Sunnah, including those of the Quran-only movements, repeat their arguments in simpler form: the hadith were written two centuries later, the chains were invented, the reports reflect the politics of the Umayyads and Abbasids. Knowing where these claims came from, and how they fared, is the best protection against them."),
            .door(.article("HadithRejectorsView")),
        ]),
        ArticleSection("GOLDZIHER: HADITH AS A MIRROR", [
            .longOnly(.text("Ignaz Goldziher (1850–1921) was a Hungarian Jewish scholar who had studied in Cairo, including at al-Azhar, as a young man in 1873–74. The second volume of his Muhammedanische Studien (Halle, 1890), translated into English as Muslim Studies (1967–71), contains his study of the development of hadith. His thesis was that the great mass of hadith does not record the Prophet’s time but mirrors the religious, political and legal struggles of the first two centuries of Islam: each party, he argued, put its views in the Prophet’s mouth, and pious men forged in good conscience for causes they thought right.")),
            .shortOnly(.text("Ignaz Goldziher (1850–1921), a Hungarian Jewish scholar who had studied at al-Azhar as a young man, argued in his Muhammedanische Studien (1890) that the great mass of hadith does not record the Prophet’s time but mirrors the religious, political and legal struggles of the first two centuries of Islam, each party putting its views in the Prophet’s mouth.")),
            .text("Goldziher used the Muslim critics’ own lists of forgers as evidence. But that evidence cuts both ways: the critics could expose forgeries only because they had standards that forgeries failed, and the forgeries they exposed are exactly the reports the Sunnah never relied on."),
            .longOnly(.text("His best-known example concerns Ibn Shihāb az-Zuhrī (may Allah have mercy on him), the great Madinan scholar who died in 124 AH. Goldziher claimed that the Umayyad caliph ʿAbd al-Malik, while ʿAbdullāh ibn az-Zubayr (may Allah be pleased with him) held Makkah, had az-Zuhrī spread the hadith on the three mosques so that pilgrims would go to Jerusalem instead. Muṣṭafā as-Sibāʿī (1915–1964) answered him in as-Sunnah wa-Makānatuhā fī t-Tashrīʿ al-Islāmī, and al-Aʿẓamī, Nabia Abbott and Harald Motzki also rejected the story. The answers are checkable:")),
            .longOnly(.step("1. **The source.** The story comes from al-Yaʿqūbī, a Shīʿah historian of the third century hostile to the Umayyads, not from the hadith literature.")),
            .longOnly(.step("2. **The dates.** Az-Zuhrī was then a young man without standing, and his own association with ʿAbd al-Malik is reported from around 82 AH, years after Ibn az-Zubayr was killed in 73 AH.")),
            .longOnly(.step("3. **The other routes.** The hadith does not depend on az-Zuhrī. Al-Bukhārī and Muslim both have it from Abū Saʿīd al-Khudrī (may Allah be pleased with him) through Qazaʿah, and Muslim from Abū Hurayrah (may Allah be pleased with him) through Salmān al-Agharr (Ṣaḥīḥ Muslim 1397), none of them through az-Zuhrī.")),
            .longOnly(.hadith("muslim:1397c", cite: "Ṣaḥīḥ Muslim 1397", arabic: 38...47, english: [0...20])),
            .longOnly(.text("In Qazaʿah’s version the Successor even asks the Companion whether he heard it himself:")),
            .longOnly(.hadith("muslim:827d", cite: "Ṣaḥīḥ Muslim 827, Ṣaḥīḥ al-Bukhārī 1197", arabic: 30...81, english: [0...88])),
            .longOnly(.step("4. **The text.** It names the Sacred Mosque among the three and says nothing about replacing the Ḥajj, which the Quran ties to the House in Makkah (3:97).")),
            .longOnly(.ayah("3:97", words: 9...17)),
            .longOnly(.checklist([
                "**The source**: al-Yaʿqūbī, a Shīʿah historian of the third century hostile to the Umayyads, not the hadith literature",
                "**The dates**: az-Zuhrī’s association with ʿAbd al-Malik is reported from around 82 AH, years after Ibn az-Zubayr was killed in 73 AH",
                "**The other routes**: al-Bukhārī and Muslim have the hadith through other narrators, none of them through az-Zuhrī",
                "**The text**: it names the Sacred Mosque among the three and says nothing about replacing the Ḥajj",
            ], title: "Goldziher’s claim about az-Zuhrī and the hadith on the three mosques: four answers")),
            .longOnly(.text("Goldziher also read a saying of az-Zuhrī, that the rulers had compelled the scholars, as a confession of forgery. The report as Ibn Saʿd and al-Khaṭīb al-Baghdādī give it says that the scholars had disliked writing knowledge down until the rulers pressed them to, and that they then resolved not to withhold it from any Muslim. It is a statement about writing hadith down, which is exactly what the caliph ʿUmar ibn ʿAbd al-ʿAzīz (may Allah have mercy on him) had ordered.")),
            .door(.article("HadithPreservationView")),
        ]),
        ArticleSection("SCHACHT: THE LAWYER'S CASE", [
            .longOnly(.text("Joseph Schacht (1902–1969), a German scholar of Islamic law who later taught at Oxford, Leiden and Columbia, published The Origins of Muḥammadan Jurisprudence (Oxford, 1950). He studied the legal works of the second century, the Muwaṭṭaʾ of Mālik and the writings of ash-Shāfiʿī above all, and drew four conclusions:")),
            .longOnly(.step("1. **Late origin.** Legal hadith from the Prophet mostly came into circulation in the second century, in the generation before ash-Shāfiʿī, as the schools of law projected their own “living tradition” back onto him. Every such tradition, he wrote, should be taken, until the contrary is proved, as “the fictitious expression of a legal doctrine formulated at a later date” (p. 149).")),
            .longOnly(.step("2. **Chains that grew backwards.** A doctrine was first attributed to a Successor, then to a Companion, and finally to the Prophet, the chain growing longer and more impressive over time.")),
            .longOnly(.step("3. **The common link.** Where the chains of one hadith converge on a single narrator of the second century, that narrator is the likely point at which the report was put into circulation.")),
            .longOnly(.step("4. **The argument from silence.** In his words, the best way of proving that a tradition did not exist at a certain time is to show that it was not used in a discussion that would have made reference to it imperative (p. 140).")),
            .shortOnly(.text("Joseph Schacht (1902–1969), in The Origins of Muḥammadan Jurisprudence (Oxford, 1950), argued from the legal works of the second century that legal hadith were mostly put into circulation then, their chains growing backwards from a Successor to a Companion to the Prophet; that the narrator on whom a hadith’s chains converge, its “common link,” was where it began; and that a report not cited where an argument needed it did not yet exist.")),
            .text("Schacht’s book shaped Western study of Islamic law for half a century. His critics found its weakness in its foundations: it drew mostly on works of law, not on the hadith collections, and it treated the absence of a report from an argument as proof that the report did not exist."),
        ]),
        ArticleSection("JUYNBOLL AND THE COMMON LINK", [
            .longOnly(.text("The Dutch scholar G. H. A. Juynboll (1935–2010) built Schacht’s common link into a method. In Muslim Tradition (Cambridge, 1983) and later in his Encyclopedia of Canonical Hadith (Leiden, 2007), he drew the chains of each hadith as a bundle and identified the narrator where they converge as its probable originator. Single strands that reached past the common link to earlier authorities he treated as later inventions.")),
            .longOnly(.text("Pushed to its end, the method doubted even figures every biographer of the period knows. In an article in Der Islam (1993), Juynboll questioned whether Nāfiʿ, the freedman of ʿAbdullāh ibn ʿUmar and teacher of Mālik, had been a historical person at all. Harald Motzki replied at length in the same journal (1996), defending Nāfiʿ as a real teacher and criticising the method that had led to the doubt.")),
            .longOnly(.markdown("The muḥaddithūn knew the phenomenon long before Schacht. They called the narrator on whom the routes of a report converge its **madār (مَدَار)**, its pivot, and said “this hadith turns on so-and-so.” They knew too that a report could be singular at one level, and that a Companion’s own words could be mistakenly raised to the Prophet; whole books of hidden defects decide, case by case, whether the raised or the stopped version is right. The difference lies in the question. The critic asks whether the man at the pivot was trustworthy and precise. The sceptic assumes that the man at the pivot made it up.")),
            .shortOnly(.text("The Dutch scholar G. H. A. Juynboll (1935–2010) built Schacht’s common link into a method, treating the narrator where a hadith’s chains converge as its probable originator.")),
            .shortOnly(.markdown("The muḥaddithūn knew the phenomenon long before Schacht. They called the narrator on whom the routes of a report converge its **madār (مَدَار)**, its pivot, and said “this hadith turns on so-and-so.” The difference lies in the question. The critic asks whether the man at the pivot was trustworthy and precise. The sceptic assumes that the man at the pivot made it up.")),
            .versus(ArticleVersus.Side("The sceptic’s common link", caption: "He assumes that the man on whom the routes converge **made the report up**."), ArticleVersus.Side("The critic’s madār", caption: "He asks whether the man at the pivot was **trustworthy and precise**."), quranic: false, correct: .right),
            .figure("pivotTree"),
        ]),
        ArticleSection("THE ANSWER FROM THE SOURCES", [
            .longOnly(.text("Muḥammad Muṣṭafā al-Aʿẓamī (1930–2017), born in India and trained at al-Azhar and Cambridge, wrote the most thorough replies. His Cambridge thesis, published as Studies in Early Hadith Literature (1968), gathered the evidence for written collections kept by Companions and Successors, and he received the King Faisal International Prize for Islamic Studies in 1980. In On Schacht’s Origins of Muḥammadan Jurisprudence (Riyadh, 1985) he went through Schacht’s own examples. His main points:")),
            .shortOnly(.text("Muḥammad Muṣṭafā al-Aʿẓamī (1930–2017), trained at al-Azhar and Cambridge, wrote the most thorough replies: he gathered the evidence for written collections kept by Companions and Successors, and went through Schacht’s own examples. His main points:")),
            .bullet("**The wrong books.** Works of law cite only what an argument needs. Ash-Shāfiʿī himself wrote in ar-Risālah that no single scholar knows the whole Sunnah, though the scholars together do, so a jurist’s silence about a hadith proves nothing about its existence."),
            .bullet("**The common link explained.** In the second century the number of students multiplied, and a teacher with many students is exactly where the routes of his hadiths will meet. The pivot is the natural shape of teaching, not a sign of forgery."),
            .longOnly(.bullet("**Chains read in full.** Followed through all their routes, many of the chains Schacht cited spread across cities and generations in ways that no single forger could have arranged.")),
            .longOnly(.bullet("**Wording that agrees.** In a study of the notebook of hadith that Suhayl ibn Abī Ṣāliḥ (d. 138 AH) received from his father from Abū Hurayrah, he traced its reports through students in distant cities whose versions largely agree, which a forger in one place could not have produced.")),
            .longOnly(.text("Others answered in Arabic for a Muslim readership. As-Sibāʿī’s book, written as his al-Azhar doctorate, took up Goldziher point by point, and the Yemeni scholar ʿAbd ar-Raḥmān al-Muʿallimī (d. 1386 AH) wrote al-Anwār al-Kāshifah against Maḥmūd Abū Rayyah, an Egyptian writer who had brought the orientalists’ doubts, and their attack on Abū Hurayrah (may Allah be pleased with him), into Arabic in 1958.")),
            .door(.article("CompanionAbuHurayrahView")),
        ]),
        ArticleSection("THE ANSWER FROM THE DOCUMENTS", [
            .text("The second answer came from manuscripts and papyri, which can be dated independently of any chain."),
            .longOnly(.markdown("**Fuat Sezgin (1924–2018),** the Turkish historian of Arabic science and letters, argued in his study of al-Bukhārī’s sources (Istanbul, 1956) that al-Bukhārī drew on written books whose authors appear in his chains, and that the terms of transmission often refer to the use of such books. The first volume of his Geschichte des arabischen Schrifttums (1967) catalogued the surviving early works.")),
            .longOnly(.markdown("**Nabia Abbott (1897–1981),** a papyrologist at the Oriental Institute of the University of Chicago, published early hadith papyri in Studies in Arabic Literary Papyri II: Quranic Commentary and Tradition (1967). She concluded that hadith were transmitted in writing continuously from the earliest period, and that the vast growth in the number of hadiths in the later collections was mostly a growth in the number of chains, as each generation of students multiplied the routes of the same texts, not a growth in the texts themselves.")),
            .shortOnly(.text("Fuat Sezgin showed that al-Bukhārī drew on written books whose authors appear in his chains, and Nabia Abbott, from early papyri, that hadith were written down continuously from the earliest period.")),
            .markdown("**The Ṣaḥīfah of Hammām ibn Munabbih** is the plainest witness. Hammām wrote it from Abū Hurayrah (may Allah be pleased with him), who died around 58 AH, so the collection was in writing within the first half century after the Prophet. Its hadiths reached al-Bukhārī and Muslim through Maʿmar and his students, and they match the surviving manuscripts of the Ṣaḥīfah. One of them is a hadith qudsī:"),
            .hadith("bukhari:7498", cite: "Ṣaḥīḥ al-Bukhārī 7498", arabic: 30...46, english: [4...35]),
            .text("Its chain in al-Bukhārī runs through ʿAbdullāh ibn al-Mubārak from Maʿmar from Hammām from Abū Hurayrah. A text written in the first century, quoted word for word in the third, is the opposite of a chain that grew backwards."),
            .chain([
                ArticleChainLink("Al-Bukhārī", "Quotes the hadith in the third century AH (9th century CE)"),
                ArticleChainLink("ʿAbdullāh ibn al-Mubārak"),
                ArticleChainLink("Maʿmar"),
                ArticleChainLink("Hammām ibn Munabbih", "Wrote it in his Ṣaḥīfah, in the first century AH (7th century CE)"),
                ArticleChainLink("Abū Hurayrah", "Died around 58 AH (678 CE)"),
            ], caption: "Ṣaḥīḥ al-Bukhārī 7498: a text written in the first century, quoted word for word in the third"),
            .figure("writtenAges"),
        ]),
        ArticleSection("THE ANSWER FROM THEIR OWN METHOD", [
            .longOnly(.text("The most telling replies came from Western scholars who accepted the historian’s rules and applied them more carefully.")),
            .longOnly(.markdown("**Harald Motzki (1948–2019)** studied the Muṣannaf of ʿAbd ar-Razzāq of Ṣanʿāʾ (d. 211 AH) in Die Anfänge der islamischen Jurisprudenz (1991), translated as The Origins of Islamic Jurisprudence: Meccan Fiqh before the Classical Schools (2002). He found that the material ʿAbd ar-Razzāq received from Ibn Jurayj (d. 150 AH) has a profile no forger had reason to create: Ibn Jurayj separates what he heard from his teacher ʿAṭāʾ ibn Abī Rabāḥ from his own opinions, records ʿAṭāʾ’s hesitations and changes of mind, and draws on his various sources in proportions that look like real transmission, not invention. Motzki concluded that this material genuinely reaches back to ʿAṭāʾ, who taught in Makkah in the late first century.")),
            .longOnly(.markdown("Motzki also refined a method called **isnād-cum-matn analysis**: comparing all the versions of a report together with their chains. If the small differences in wording follow the branches of the chain, so that the students of one teacher share his variants, then the report really passed down those branches, and the common link is at least the man who taught it, not a forger who invented it.")),
            .longOnly(.markdown("**Gregor Schoeler (b. 1944),** of the University of Basel, showed in The Oral and the Written in Early Islam and The Genesis of Literature in Islam that the supposed choice between memory and writing is false: early scholars kept written notes for teaching and taught from them aloud, long before books were published in the later sense. Applying the same comparative method to the account of the beginning of revelation (Ṣaḥīḥ al-Bukhārī 3), he traced it back to ʿUrwah ibn az-Zubayr (d. 94 AH), the nephew of ʿĀʾishah (may Allah be pleased with her), from whom it is narrated.")),
            .longOnly(.hadith("bukhari:3", cite: "Ṣaḥīḥ al-Bukhārī 3", arabic: 20...68, english: [0...61])),
            .longOnly(.text("These scholars did not become advocates of the Muslim view, and they were cautious about what history alone can prove. But their findings dismantled the central claim of Schacht’s school: that the chains as a whole are a late fiction and that nothing can be traced into the first century.")),
            .shortOnly(.text("The most telling replies came from Western scholars who applied the historians’ rules more carefully. Harald Motzki (1948–2019) showed that the material ʿAbd ar-Razzāq received from Ibn Jurayj has a profile no forger had reason to create, and traced it to ʿAṭāʾ ibn Abī Rabāḥ, who taught in Makkah in the late first century. Gregor Schoeler traced the account of the beginning of revelation in the same way to ʿUrwah ibn az-Zubayr (d. 94 AH). These scholars did not become advocates of the Muslim view, but their findings dismantled the claim that nothing can be traced into the first century.")),
        ]),
        ArticleSection("WHAT THE DEBATE SHOWS", [
            .text("A century of argument leaves a few clear lessons."),
            .step("1. **The critics were there first.** Forgery, singular reports, the pivot of a chain, a Companion’s words raised to the Prophet: every phenomenon the sceptics built a theory on had been named, studied and judged by the muḥaddithūn, report by report."),
            .step("2. **Assumptions decide much.** If prophethood is ruled out and every chain presumed false until proven true, very little can ever be proven. Schacht’s rule that each legal tradition is fictitious “until the contrary is proved” is a starting assumption, not a finding."),
            .step("3. **The evidence moved one way.** Each new document and each more careful method pushed the dates earlier: to Hammām’s Ṣaḥīfah, to ʿAṭāʾ in Makkah, to ʿUrwah in Madinah."),
            .step("4. **The Sunnah does not wait on Western approval.** Muslims accept a sound report because of the science that tested it, which the Salaf held to be proof in belief and in law, not because a historian has dated it."),
            .table("Schacht’s four claims, answered", columns: ["Schacht’s claim", "The answer"], rows: [
                ["Legal hadith mostly date from the second century", "Reports were traced into the first: Hammām’s Ṣaḥīfah, ʿAṭāʾ in Makkah, ʿUrwah in Madinah"],
                ["Chains grew backwards", "A text written in the first century is quoted word for word in the third"],
                ["The common link is where a report began", "A teacher with many students is where the routes of his hadiths meet"],
                ["A report not cited did not yet exist", "A jurist’s silence proves nothing: works of law cite only what an argument needs"],
            ]),
            .longOnly(.timeline([
                ArticleMoment("1890", "**Goldziher**, Muhammedanische Studien", "Hadith as a mirror of the struggles of the first two centuries."),
                ArticleMoment("1950", "**Schacht**, The Origins of Muḥammadan Jurisprudence", "Chains that grew backwards, the common link, the argument from silence."),
                ArticleMoment("1956", "**Sezgin** on al-Bukhārī’s sources", "Al-Bukhārī drew on written books whose authors appear in his chains."),
                ArticleMoment("1967", "**Abbott** publishes early hadith papyri", "Hadith were transmitted in writing continuously from the earliest period."),
                ArticleMoment("1968", "**Al-Aʿẓamī**, Studies in Early Hadith Literature", "The evidence for written collections kept by Companions and Successors."),
                ArticleMoment("1983", "**Juynboll**, Muslim Tradition", "Schacht’s common link built into a method."),
                ArticleMoment("1985", "**Al-Aʿẓamī**, On Schacht’s Origins of Muḥammadan Jurisprudence", "He goes through Schacht’s own examples."),
                ArticleMoment("1991", "**Motzki**, Die Anfänge der islamischen Jurisprudenz", "Material traced back to ʿAṭāʾ, who taught in Makkah in the late first century."),
            ], title: "A century of argument")),
            .door(.article("HadithScienceAhadView")),
        ]),
        ArticleSection("COMMON QUESTIONS", only: .long, [
            .markdown("**Were the orientalists simply enemies of Islam?**"),
            .text("Some wrote with hostility and some with real respect, and many were superb philologists whose editions Muslims still use. The fairest judgment is on their arguments, not their motives, and their arguments rested on assumptions a Muslim does not share and on evidence that later research has overturned. Islam asks for justice even toward those one disagrees with (5:8)."),
            .ayah("5:8", words: 8...18),
            .markdown("**Do Western scholars now accept the hadith as authentic?**"),
            .text("There is no consensus. Some still follow Schacht closely; others, following Motzki and Schoeler, date a great deal of material to the first century and treat the chains as real evidence. Few hold Goldziher’s view in its old form. But the Muslim’s confidence never rested on their verdict: it rests on the Quran’s command to obey the Messenger and on the science that kept his words."),
            .markdown("**Does any of this touch the Quran?**"),
            .text("The Quran was transmitted differently: by mass recitation and in writing from the start, and its preservation has its own library. Some revisionist writers have made parallel claims about it, and they are answered there."),
            .door(.article("PreservationClaimsView")),
        ]),
        ArticleSection("IN SUMMARY", [
            .text("Goldziher saw in the hadith a mirror of later struggles, Schacht a projection of second-century law, and Juynboll the work of the men at the pivot of each chain. Their case rested on legal books that cite only what they need, on silence read as absence, and on the assumption that a chain is false until proven true. Al-Aʿẓamī and as-Sibāʿī answered from the sources, Sezgin and Abbott from the documents, and Motzki and Schoeler from a stricter use of the historians’ own method, and the Ṣaḥīfah of Hammām ibn Munabbih stands as written proof from the first century. The muḥaddithūn had already named and weighed every phenomenon the sceptics relied on, and their science stands."),
        ]),
        ArticleSection("KEY TERMS", only: .long, [
            .term("Mustashriq", arabic: "مُستَشرِق", meaning: "An **orientalist**: a Western scholar of the languages, religions and history of the East, plural mustashriqūn. Used of the European tradition of Islamic studies from the eighteenth century on."),
            .term("Madār", arabic: "مَدَار", meaning: "The **pivot** of a hadith: the narrator on whom its routes converge, as the critics said, “this hadith turns on so-and-so.” Schacht called the same point the common link."),
            .term("Rafʿ and Waqf", arabic: "الرَّفع وَالوَقف", meaning: "**Raising** a report to the Prophet ﷺ and **stopping** it at a Companion. When narrators differ on this, the critics decide which is correct, case by case: the phenomenon Schacht called backward growth."),
            .term("Isnād-cum-Matn", arabic: "الإِسنَاد وَالمَتن", meaning: "A modern **comparative method**: studying a report’s chains and its wording together, so that the variants of the text can show whether the transmission along each branch was real."),
        ]),
    ]
}
