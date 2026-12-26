import SwiftUI

/// One page per prophet named in the Quran, opened from the list on `ProphetsView` (Belief in the
/// Prophets). Each page is a full article in the same shape as the pillars around it: a SUMMARY line,
/// an OVERVIEW naming him and the people he was sent to, HIS STORY from the Quran's own account, the
/// LESSONS the Quran draws from it, and an IN SUMMARY close, then its own SOURCES section.
///
/// Every ayah here is a `ScriptureQuote(quran:)` reference and every hadith a `ScriptureQuote(hadith:)`
/// one, never a copy: the words come from the app's own Quran text and hadith shelf as the page renders
/// (Scripts/verify_islam_corpus.py refuses to ship a literal copy or a reference the app cannot render).
///
/// The stories keep to what the Quran and the authentic Sunnah state. Where the well-known detail is
/// Isra'iliyyat (the Torah-and-Talmud material the Salaf neither confirmed nor denied) the page either
/// leaves it out or says plainly that it is not established, because a prophet's story is creed and not
/// folklore. Names, order and the people each was sent to follow the article's own list of the 25.

/// The row that opens a prophet's page from the list on `ProphetsView`: his name in English, his name
/// in Arabic on the trailing side, and the people he was sent to underneath.
struct ProphetLinkRow: View {
    @Environment(\.appearance) private var appearance

    let name: String
    let arabic: String
    let sentTo: String

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(.body)
                    .foregroundColor(.primary)

                Text(sentTo)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer(minLength: 8)

            Text(arabic.shownTashkeel)
                .arabicName(.body)
                .foregroundColor(appearance.accent)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - 1. Adam

struct ProphetAdamView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Ādam (peace be upon him) is the first man and the first prophet, whom Allah created with His own hand and taught the names of all things.")
                    #if os(iOS)
                    ArticleFigureCard("adamSteps").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "adam")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Ādam (آدَم)** is the father of mankind and the first of the prophets. Allah created him from clay, breathed into him of His spirit, and commanded the angels to prostrate to him. He is mentioned by name 25 times in the Quran.")

                        ArticleParagraph(verbatim: "Allah announced his creation before it happened, and the angels asked about it:")
                        ScriptureQuote(quran: "2:30-31")

                        ArticleParagraph(verbatim: "The prostration Allah commanded was one of honour to Ādam, not of worship: worship belongs to Allah alone. Iblīs alone refused out of arrogance, and that refusal is the beginning of his enmity to the children of Ādam.")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "Allah settled Ādam and his wife in the Garden and permitted them everything in it but one tree:")
                        ScriptureQuote(quran: "2:35")

                        ArticleParagraph(verbatim: "Shayṭān whispered to them until they ate from it. The Quran does not blame the woman for it, as other accounts do: it says they both ate, and in Sūrah Ṭā-Hā it is Ādam who is addressed.")
                        ScriptureQuote(quran: "20:115")

                        ArticleParagraph(verbatim: "What follows is the point of the whole story. Ādam did not argue or persist. He turned back to his Lord, and Allah taught him the very words with which to do it:")
                        ScriptureQuote(quran: "2:37")

                        ArticleParagraph(verbatim: "Allah then sent them down to the earth, and He did not send them down abandoned. He promised guidance, and made the response to it the dividing line:")
                        ScriptureQuote(quran: "20:123-124")

                        ArticleTimelineCard([
                            ArticleMoment("The Garden", "Settled there with his wife", "Allah permitted them everything in it but one tree."),
                            ArticleMoment("The tree", "Shayṭān whispered until they ate from it", "The Quran says they both ate, and does not blame the woman for it."),
                            ArticleMoment("The return", "Ādam turned back to his Lord", "He did not argue or persist, and Allah taught him the very words with which to do it."),
                            ArticleMoment("The earth", "Sent down, but not abandoned", "Allah promised guidance, and made the response to it the dividing line."),
                        ], title: "From the Garden to the earth")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Repentance is the way back.** Ādam's sin did not end him; his repentance restored him. The difference between Ādam and Iblīs is not that one sinned and the other did not, it is that one repented and the other refused.")

                        ArticleStep("2. **Knowledge is an honour Allah gave man.** The angels' rank did not include the names Ādam was taught. Allah honoured the son of Ādam with knowledge before He honoured him with anything else.")

                        ArticleStep("3. **The enmity of Shayṭān is old and personal.** He refused to prostrate to your father and swore to mislead you. Knowing this is half of guarding against it.")

                        ArticleParagraph(verbatim: "The Prophet (peace and blessings be upon him) said of the sons of Ādam:")
                        ScriptureQuote(hadith: "ibnmajah:4251", cite: "Sunan Ibn Mājah 4251; graded ḥasan by al-Albānī, Ḍaʿīf by Shuʿayb al-Arnāʾūṭ", arabic: 29...35, english: 0...17)

                        ArticleParagraph(verbatim: "The scholars differ over the chain of that narration, so what it means is established here by one whose authenticity no one disputes:")
                        ScriptureQuote(hadith: "muslim:2749", cite: "Ṣaḥīḥ Muslim 2749", english: 8...44)

                        ArticleVersus(ArticleVersus.Side("Iblīs", caption: "He sinned, and refused to repent."),
                                      ArticleVersus.Side("Ādam", caption: "He sinned, and he repented. His repentance restored him."), quranic: false, correct: .right)
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Ādam (آدَم)** is the father of mankind and the first of the prophets. Allah created him from clay, breathed into him of His spirit, and commanded the angels to prostrate to him. He is mentioned by name 25 times in the Quran.")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "Allah settled Ādam and his wife in the Garden and permitted them everything in it but one tree. Shayṭān whispered to them until they ate from it, and the Quran does not blame the woman for it, as other accounts do: it says they both ate.")

                        ArticleParagraph(verbatim: "What follows is the point of the whole story. Ādam did not argue or persist. He turned back to his Lord, and Allah taught him the very words with which to do it:")
                        ScriptureQuote(quran: "2:37")

                        ArticleParagraph(verbatim: "Allah then sent them down to the earth, and He did not send them down abandoned: He promised guidance, and made the response to it the dividing line.")

                        ArticleTimelineCard([
                            ArticleMoment("The Garden", "Settled there with his wife", "Allah permitted them everything in it but one tree."),
                            ArticleMoment("The tree", "Shayṭān whispered until they ate from it", "The Quran says they both ate, and does not blame the woman for it."),
                            ArticleMoment("The return", "Ādam turned back to his Lord", "He did not argue or persist, and Allah taught him the very words with which to do it."),
                            ArticleMoment("The earth", "Sent down, but not abandoned", "Allah promised guidance, and made the response to it the dividing line."),
                        ], title: "From the Garden to the earth")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Repentance is the way back.** Ādam's sin did not end him; his repentance restored him. The difference between Ādam and Iblīs is not that one sinned and the other did not, it is that one repented and the other refused.")

                        ArticleVersus(ArticleVersus.Side("Iblīs", caption: "He sinned, and refused to repent."),
                                      ArticleVersus.Side("Ādam", caption: "He sinned, and he repented. His repentance restored him."), quranic: false, correct: .right)
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("The first man was also the first to sin, the first to repent, and the first to be forgiven: the pattern every one of his children lives by.")
                }

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "adam")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryAdamView"))
                }

                ArticleSourcesSection(article: "ProphetAdamView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetAdamView")
        .prophetMiraclesHost()
        .navigationTitle(AppLanguage.article("Ādam"))
    }
}

// MARK: - 2. Idris

struct ProphetIdrisView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Idrīs (peace be upon him) is praised in the Quran as a man of truth and a prophet whom Allah raised to a high station.")
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "idris")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Idrīs (إِدرِيس)** is named twice in the Quran, and both mentions are praise. Nothing of his story is given in detail, which is itself the lesson: Allah tells us what we need, and what He left out is not needed.")

                        ScriptureQuote(quran: "19:56-57")

                        ArticleParagraph(verbatim: "And Allah names him among those who were patient and righteous:")
                        ScriptureQuote(quran: "21:85-86")

                        ArticleTableCard("Two mentions, both praise", columns: ["Where", "What Allah says of him"], rows: [
                            ["Quran 19:56-57", "A man of truth and a prophet, raised to a high station"],
                            ["Quran 21:85-86", "Among those who were patient and righteous"],
                        ])
                    }

                    Section(header: ArticleHeader("WHAT IS AND IS NOT ESTABLISHED")) {
                        ArticleParagraph(verbatim: "Idrīs is commonly identified with Enoch, and he is often said to have been the first to write with the pen, the first to sew garments, and to have been raised alive to the heavens. None of that is established from the Quran or from an authentic narration. It comes from the reports of the People of the Scripture, and the position of the Salaf toward such reports is neither to affirm nor to deny them. What is authentic is that the Prophet ﷺ met him in the fourth heaven on the night of the Miʿrāj (Ṣaḥīḥ Muslim 162).")

                        ArticleVersus(ArticleVersus.Side("Not established", caption: "That he is Enoch, that he was the first to write with the pen and the first to sew garments, and that he was raised alive to the heavens."),
                                      ArticleVersus.Side("Authentic", caption: "The Prophet ﷺ met him in the fourth heaven on the night of the Miʿrāj (Ṣaḥīḥ Muslim 162)."), quranic: false, correct: .right)

                        ArticleParagraph(verbatim: "The Prophet (peace and blessings be upon him) said about these reports:")
                        ScriptureQuote(hadith: "bukhari:7362", cite: "Ṣaḥīḥ al-Bukhārī 7362", english: 28...56)

                        ArticleParagraph(articleMarkdown: "Scholars also differ on whether Idrīs came **before** Nūḥ (peace be upon them), as most held, or after him among the Children of Israel. The order in this app's list follows the majority.")
                        #if os(iOS)
                        ArticleFigureCard("idrisVoices")
                        #endif
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Allah's praise is enough.** Two short mentions, and in them Allah calls him truthful, a prophet, patient, and righteous, and says He raised him high. A man needs no longer record than that.")

                        ArticleStep("2. **Silence in revelation is deliberate.** Where the Quran is brief, adding detail from elsewhere and teaching it as religion is exactly what the Salaf refused to do.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Idrīs (إِدرِيس)** is named twice in the Quran, and both mentions are praise. Nothing of his story is given in detail, which is itself the lesson: Allah tells us what we need, and what He left out is not needed.")

                        ScriptureQuote(quran: "19:56-57")
                    }

                    Section(header: ArticleHeader("WHAT IS AND IS NOT ESTABLISHED")) {
                        ArticleParagraph(verbatim: "Idrīs is commonly identified with Enoch and said to have been raised alive to the heavens. None of that is established from the Quran or from an authentic narration; it comes from the reports of the People of the Scripture.")
                        #if os(iOS)
                        ArticleFigureCard("idrisVoices")
                        #endif
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Idrīs is named for his truthfulness, his patience, and the high station Allah raised him to, and the rest of his story was not given to us.")
                }

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "idris")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryIdrisView"))
                }

                ArticleSourcesSection(article: "ProphetIdrisView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetIdrisView")
        .prophetMiraclesHost()
        // Its own key: the catalog's "Idris" is the qiraat narrator, who keeps the Latin spelling in Turkish
        // (like Warsh and Qalun) where the prophet is İdris.
        .navigationTitle(String(localized: "prophet.idris", defaultValue: "Idris"))
    }
}

// MARK: - 3. Nuh

struct ProphetNuhView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Nūḥ (peace be upon him) called his people to Allah alone for 950 years, and when they refused, Allah saved him and the believers in the ark and drowned the rest.")
                    #if os(iOS)
                    ArticleFigureCard("nuhMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "nuh")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Nūḥ (نُوح)**, Noah, is the first messenger Allah sent to the people of the earth after they fell into idolatry, and one of the five messengers of firm resolve, **Ulul-ʿAzm (أُولُو العَزم)**. A whole sūrah of the Quran carries his name.")

                        ScriptureQuote(quran: "7:59")

                        ArticleParagraph(verbatim: "He was sent with the same message every prophet was sent with, and he gave it for longer than any of them:")
                        ScriptureQuote(quran: "71:1")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(articleMarkdown: "He called them for **950 years**, and Nūḥ himself describes the answer he got:")
                        ScriptureQuote(quran: "71:7")

                        ArticleParagraph(verbatim: "They clung to the idols of their fathers, and Allah names those idols in the Quran. They were the names of righteous men whose images were made after them until they were worshipped:")
                        ScriptureQuote(quran: "71:23")

                        ArticleChainDiagram([
                            ArticleChainLink("Righteous men", "the idols carried their names"),
                            ArticleChainLink("Their images", "made after them"),
                            ArticleChainLink("Idols", "the images came to be worshipped"),
                        ], caption: "How the idols of Nūḥ's people began")

                        ArticleParagraph(verbatim: "Only at the end, after every approach had failed, did he pray against them:")
                        ScriptureQuote(quran: "71:26-28")

                        ArticleParagraph(verbatim: "Allah commanded him to build the ark, and he built it while his people passed by and laughed:")
                        ScriptureQuote(quran: "23:27")

                        ArticleParagraph(verbatim: "When the command came, the water rose from the earth and fell from the sky, and he called to his own son:")
                        ScriptureQuote(quran: "11:42-43")

                        ArticleParagraph(verbatim: "His son drowned. This is the hardest and most important part of the story: prophethood in a father does not save a son who rejects. Nūḥ asked his Lord about him, and Allah corrected him plainly, telling him not to ask about what he had no knowledge of.")

                        ArticleParagraph(verbatim: "Allah made his descendants the ones who remained on the earth (Quran 37:77), and those who believed with him and boarded the ark were few:")
                        ScriptureQuote(quran: "11:40")

                        ArticleTimelineCard([
                            ArticleMoment("950 years", "He called his people", "They clung to the idols of their fathers."),
                            ArticleMoment("At the end", "He prayed against them", "Only after every approach had failed."),
                            ArticleMoment("The ark", "Allah commanded him to build it", "He built it while his people passed by and laughed."),
                            ArticleMoment("The flood", "The water rose from the earth and fell from the sky", "He called to his own son, and his son drowned."),
                            ArticleMoment("After the flood", "His descendants remained on the earth", "Those who believed with him and boarded the ark were few."),
                        ], title: "The call, the ark, the flood")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Shirk begins with exaggerating the righteous.** The idols of Nūḥ's people started as memorials to good men. This is why Islam closes every door to venerating graves and images of the pious.")

                        ArticleStep("2. **Success is not measured in numbers.** After 950 years he had a handful of followers, and he is among the greatest of the messengers. The messenger is asked to convey, not to be accepted.")

                        ArticleStep("3. **Faith is not inherited.** His own son drowned with the disbelievers. No lineage, not even a prophet's, stands in place of belief.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Nūḥ (نُوح)**, Noah, is the first messenger Allah sent to the people of the earth after they fell into idolatry, and one of the five messengers of firm resolve, **Ulul-ʿAzm (أُولُو العَزم)**. A whole sūrah of the Quran carries his name.")

                        ScriptureQuote(quran: "7:59")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(articleMarkdown: "He called them for **950 years**, and Nūḥ himself describes the answer he got:")
                        ScriptureQuote(quran: "71:7")

                        ArticleParagraph(verbatim: "They clung to the idols of their fathers, the names of righteous men whose images were made after them until they were worshipped. Only after every approach had failed did he pray against them, and Allah commanded him to build the ark. When the water came, his own son refused to board and drowned: prophethood in a father does not save a son who rejects.")

                        ArticleChainDiagram([
                            ArticleChainLink("Righteous men", "the idols carried their names"),
                            ArticleChainLink("Their images", "made after them"),
                            ArticleChainLink("Idols", "the images came to be worshipped"),
                        ], caption: "How the idols of Nūḥ's people began")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Nine and a half centuries of patient calling, a handful of believers, and a son lost to disbelief: Nūḥ's story is the measure of what a caller owes and what he does not control.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`). This file compiles for
                // the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetNuhView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "nuh")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryNuhView"))
                }

                ArticleSourcesSection(article: "ProphetNuhView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetNuhView")
        .prophetMiraclesHost()
        .navigationTitle(AppLanguage.article("Nūḥ"))
    }
}

// MARK: - 4. Hud

struct ProphetHudView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Hūd (peace be upon him) was sent to the people of ʿĀd, who were the strongest of their age, and their strength is what destroyed them.")
                    #if os(iOS)
                    ArticleFigureCard("hudMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "hud")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Hūd (هُود)** was sent to **ʿĀd (عَاد)**, an Arab people of the sand dunes of al-Aḥqāf in the south of the Arabian peninsula. A sūrah of the Quran carries his name. He was one of their own, which is how Allah describes almost every messenger: their brother, from among them.")

                    ScriptureQuote(quran: "7:65-66")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "ʿĀd were given a physique and a power no people before them had. Hūd reminded them whose gift it was:")
                        ScriptureQuote(quran: "7:69")

                        ArticleParagraph(verbatim: "He warned them in the valleys of al-Aḥqāf:")
                        ScriptureQuote(quran: "46:21")

                        ArticleParagraph(verbatim: "They answered with the one argument that has never changed: our fathers did this. And they dared him to bring the punishment he warned them of. When it came, it came in the form of the thing they had been waiting for:")
                        ScriptureQuote(quran: "46:24-25")

                        ArticleParagraph(verbatim: "They saw a cloud coming toward their valleys and said it was rain. It was a wind Allah loosed against them for seven nights and eight days, and it left them fallen as though they were hollow trunks of palm trees. Hud and those who believed with him were saved.")

                        ArticleVersus(ArticleVersus.Side("What they saw", caption: "A cloud coming toward their valleys. They said it was rain."),
                                      ArticleVersus.Side("What it was", caption: "A wind Allah loosed against them for seven nights and eight days."), quranic: false, correct: .right)

                        ArticleChainDiagram([
                            ArticleChainLink("Their strength", "a physique and a power no people before them had"),
                            ArticleChainLink("Hūd's warning", "he reminded them whose gift it was, and warned them in the valleys of al-Aḥqāf"),
                            ArticleChainLink("Their answer", "they said their fathers did this, and dared him to bring the punishment"),
                            ArticleChainLink("The wind", "it left them fallen as though they were hollow trunks of palm trees"),
                        ], caption: "The story of ʿĀd in four steps")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Strength is a test, not a proof.** ʿĀd measured themselves by what they could build and lift, and asked who was stronger than them. The wind answered.")

                        ArticleStep("2. **“Our fathers did it” is not a reason.** The Quran records this answer from nation after nation. Inheriting a practice does not make it true.")

                        ArticleStep("3. **What you long for can be what ruins you.** They welcomed the cloud as rain. Not everything a person hopes for is good for him.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "ʿĀd were given a power no people before them had. They answered Hūd that their fathers did this, and dared him to bring the punishment. When they saw a cloud coming toward their valleys they said it was rain; it was a wind Allah loosed against them for seven nights and eight days, and Hud and those who believed with him were saved.")

                        ArticleVersus(ArticleVersus.Side("What they saw", caption: "A cloud coming toward their valleys. They said it was rain."),
                                      ArticleVersus.Side("What it was", caption: "A wind Allah loosed against them for seven nights and eight days."), quranic: false, correct: .right)
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("ʿĀd were the strongest people of their time and the Quran remembers them only as a warning: power without submission is nothing before Allah.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`). This file compiles for
                // the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetHudView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "hud")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryHudView"))
                }

                ArticleSourcesSection(article: "ProphetHudView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetHudView")
        .prophetMiraclesHost()
        .navigationTitle("Hud")
    }
}

// MARK: - 5. Salih

struct ProphetSalihView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Ṣāliḥ (peace be upon him) was sent to Thamūd with a she-camel as a clear sign, and when they hamstrung her the punishment came.")
                    #if os(iOS)
                    ArticleFigureCard("salihMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "salih")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Ṣāliḥ (صَالِح)** was sent to **Thamūd (ثَمُود)**, the people who came after ʿĀd and who carved their homes out of the mountains at al-Ḥijr, in the north-west of the Arabian peninsula. ")

                    ScriptureQuote(quran: "11:61")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "They asked him for a sign, and Allah sent them one as a trial (Quran 54:27): a she-camel, with a share of the water on a known day that was hers alone. Ṣāliḥ warned them what touching her would mean:")
                        ScriptureQuote(quran: "7:73")

                        ArticleParagraph(verbatim: "The Quran does not give his name; it describes one man whom the people called on to do it, acting for all of them:")
                        ScriptureQuote(quran: "54:29")

                        ArticleVersus(ArticleVersus.Side("Who did it", caption: "One man, whom the people called on to do it. He acted for all of them."),
                                      ArticleVersus.Side("What the Quran says", caption: "“They” hamstrung her, because they were pleased with it."), quranic: false)

                        ArticleParagraph(verbatim: "The wretched one among them was roused to it, and they hamstrung her. Ṣāliḥ gave them three days, and on the third the cry seized them and they lay lifeless in their homes:")
                        ScriptureQuote(quran: "11:67")

                        ArticleTimelineCard([
                            ArticleMoment("The demand", "They asked for a sign"),
                            ArticleMoment("The sign", "Allah sent them a she-camel as a trial", "A share of the water was hers alone."),
                            ArticleMoment("The hamstringing", "The wretched one among them was roused to it", "And they hamstrung her."),
                            ArticleMoment("Three days", "The time Ṣāliḥ gave them"),
                            ArticleMoment("The third day", "The cry seized them", "They lay lifeless in their homes."),
                        ], title: "From the sign to the cry")

                        ArticleParagraph(verbatim: "Their dwellings still stand in the rock. When the Prophet (peace and blessings be upon him) passed them with his army on the way to Tabūk, he did not let his companions treat them as a sight to see:")
                        ScriptureQuote(hadith: "bukhari:433", cite: "Ṣaḥīḥ al-Bukhārī 433", arabic: 33...52, english: 4...21)
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **A people carries what its worst member does when it consents to it.** One man hamstrung the camel; the Quran says “they” hamstrung her, because they were pleased with it.")

                        ArticleStep("2. **Signs do not create faith.** They asked for a sign, were given one, and killed it. Whoever has decided not to believe will not be argued into it.")

                        ArticleStep("3. **The ruins of the punished are not tourist sites.** The Sunnah is to pass them weeping, in fear of Allah, not to wander them taking in the view.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "They asked for a sign, and Allah sent them a she-camel as a trial, with a share of the water that was hers alone. The wretched one among them was roused to it and they hamstrung her; Ṣāliḥ gave them three days, and on the third the cry seized them and they lay lifeless in their homes.")

                        ArticleTimelineCard([
                            ArticleMoment("The demand", "They asked for a sign"),
                            ArticleMoment("The sign", "Allah sent them a she-camel as a trial", "A share of the water was hers alone."),
                            ArticleMoment("The hamstringing", "The wretched one among them was roused to it", "And they hamstrung her."),
                            ArticleMoment("Three days", "The time Ṣāliḥ gave them"),
                            ArticleMoment("The third day", "The cry seized them", "They lay lifeless in their homes."),
                        ], title: "From the sign to the cry")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Thamūd carved palaces from mountains and were destroyed over a camel: the sign they demanded became the proof against them.")
                }

                // The other half of the bridge: his signs, in Miracles of the Prophets
                // (`ProphetSignsIndex` is the one table both directions read). This file
                // compiles for the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetSalihView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "salih")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StorySalihView"))
                }

                ArticleSourcesSection(article: "ProphetSalihView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetSalihView")
        .prophetMiraclesHost()
        .navigationTitle("Salih")
    }
}

// MARK: - 6. Ibrahim

struct ProphetIbrahimView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Ibrāhīm (peace be upon him) is the friend of Allah and the father of the prophets, who broke his people's idols, was thrown into the fire, and was ready to sacrifice his son.")
                    ArticleRootCard("khalil")
                    #if os(iOS)
                    ArticleFigureCard("ibrahimMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "ibrahim")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Ibrāhīm (إِبرَاهِيم)**, Abraham, is named more often in the Quran than any prophet but Mūsā. He is one of the five messengers of firm resolve, and Allah took him as **Khalīl (خَلِيل)**, an intimate friend, a station given to him and to Muḥammad (peace be upon them) alone.")

                        ScriptureQuote(quran: "19:41-42")

                        ArticleParagraph(verbatim: "The prophets who came after him from his line include Ismāʿīl, Isḥāq, Yaʿqūb, Yūsuf, Mūsā, Hārūn, Dāwūd, Sulaymān, Zakariyyā, Yaḥyā, ʿĪsā, and Muḥammad (peace be upon them all), which is why he is called the father of the prophets.")
                    }

                    Section(header: ArticleHeader("THE IDOLS AND THE FIRE")) {
                        ArticleParagraph(verbatim: "His people, and his own father Āzar, carved and worshipped idols. Ibrāhīm reasoned with them, and when reasoning failed he acted:")
                        ScriptureQuote(quran: "21:51-52")

                        ArticleParagraph(verbatim: "He broke them all but the largest. When they accused him, he said the largest had done it and told them to ask the idols, and they were forced to admit that idols do not speak. Their answer was to build a fire:")
                        ScriptureQuote(quran: "21:68-69")

                        ArticleParagraph(verbatim: "He was thrown in, and the fire was commanded to be cool and safe for him. This is the sign of what tawakkul means: he had no way out and did not need one.")

                        ArticleChainDiagram([
                            ArticleChainLink("He reasoned with them", "his people, and his own father Āzar, carved and worshipped idols"),
                            ArticleChainLink("He broke the idols", "all but the largest"),
                            ArticleChainLink("He told them to ask the idols", "he said the largest had done it, and they were forced to admit that idols do not speak"),
                            ArticleChainLink("They built a fire", "and he was thrown in"),
                            ArticleChainLink("Cool and safe", "the fire was commanded to be so for him"),
                        ], caption: "From the idols to the fire")
                    }

                    Section(header: ArticleHeader("THE SACRIFICE")) {
                        ArticleParagraph(verbatim: "In old age Allah gave him a son, and then commanded him in a dream to sacrifice him. He did not hide it from the boy; he asked him:")
                        ScriptureQuote(quran: "37:100-103")

                        ArticleParagraph(verbatim: "The son answered that he would be found, by Allah's will, among the patient. When both had submitted and he had laid him down, Allah called out and ransomed the boy with a great sacrifice:")
                        ScriptureQuote(quran: "37:104-107")

                        ArticleParagraph(articleMarkdown: "This is what Muslims commemorate every year at **ʿĪd al-Aḍḥā**. The Quran does not name the son in this passage, and the position of the scholars of the Sunnah, and the stronger view, is that he was **Ismāʿīl**: the good news of Isḥāq comes after the account is finished.")

                        ArticleTimelineCard([
                            ArticleMoment("In old age", "Allah gave him a son", "The Quran does not name him in this passage. The stronger view is that he was **Ismāʿīl**."),
                            ArticleMoment("The dream", "He was commanded to sacrifice him", "He did not hide it from the boy. He asked him."),
                            ArticleMoment("The reply", "The son would be found among the patient", "By Allah's will, he said."),
                            ArticleMoment("The submission", "Both submitted, and he laid him down"),
                            ArticleMoment("The ransom", "Allah called out", "He ransomed the boy with a great sacrifice. Muslims commemorate this every year at **ʿĪd al-Aḍḥā**."),
                        ], title: "The sacrifice, step by step")
                        #if os(iOS)
                        ArticleFigureCard("onlySon")
                        #endif
                    }

                    Section(header: ArticleHeader("THE KAʿBAH AND THE CALL")) {
                        ArticleParagraph(verbatim: "Allah showed him the site of the House and commanded him to purify it and proclaim the pilgrimage:")
                        ScriptureQuote(quran: "22:26-27")

                        ArticleParagraph(verbatim: "He left his wife Hājar and the infant Ismāʿīl in a barren valley with no crop and no water, and turned back saying:")
                        ScriptureQuote(quran: "14:37")

                        ArticleParagraph(verbatim: "Zamzam sprang there, and the valley he left them in is Makkah. Allah also made him an example in tests, and He tested him and he fulfilled them:")
                        ScriptureQuote(quran: "2:124")

                        ArticleVersus(ArticleVersus.Side("What he left", caption: "His wife Hājar and the infant Ismāʿīl, in a barren valley with no crop and no water."),
                                      ArticleVersus.Side("What came of it", caption: "Zamzam sprang there, and the valley he left them in is Makkah."), quranic: false)
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Tawḥīd is worth standing alone for.** He stood against his father, his people and his king, by himself, and Allah calls him a nation in himself.")

                        ArticleStep("2. **Submission is tested in what you love most.** The command was not about the knife; it was about whether anything competed with Allah in his heart.")

                        ArticleStep("3. **Leave what you love in Allah's care.** He left a wife and a nursing child in an empty valley because he was commanded to, and Allah built a city and a pilgrimage there.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Ibrāhīm (إِبرَاهِيم)**, Abraham, is named more often in the Quran than any prophet but Mūsā. He is one of the five messengers of firm resolve, and Allah took him as **Khalīl (خَلِيل)**, an intimate friend, a station given to him and to Muḥammad (peace be upon them) alone.")
                    }

                    Section(header: ArticleHeader("THE IDOLS AND THE FIRE")) {
                        ArticleParagraph(verbatim: "His people, and his own father Āzar, carved and worshipped idols. Ibrāhīm reasoned with them, and when reasoning failed he broke them all but the largest. Their answer was to build a fire:")
                        ScriptureQuote(quran: "21:68-69")

                        ArticleParagraph(verbatim: "He was thrown in, and the fire was commanded to be cool and safe for him.")
                    }

                    Section(header: ArticleHeader("THE SACRIFICE")) {
                        ArticleParagraph(verbatim: "In old age Allah gave him a son, and then commanded him in a dream to sacrifice him. When both had submitted and he had laid him down, Allah called out and ransomed the boy with a great sacrifice:")
                        ScriptureQuote(quran: "37:104-107")

                        ArticleParagraph(articleMarkdown: "This is what Muslims commemorate every year at **ʿĪd al-Aḍḥā**. The stronger view, and the position of the scholars of the Sunnah, is that the son was **Ismāʿīl**.")
                        #if os(iOS)
                        ArticleFigureCard("onlySon")
                        #endif
                    }

                    Section(header: ArticleHeader("THE KAʿBAH AND THE CALL")) {
                        ArticleParagraph(verbatim: "He left his wife Hājar and the infant Ismāʿīl in a barren valley with no crop and no water. Zamzam sprang there, and the valley he left them in is Makkah, where Allah showed him the site of the House and commanded him to purify it and proclaim the pilgrimage.")

                        ArticleVersus(ArticleVersus.Side("What he left", caption: "His wife Hājar and the infant Ismāʿīl, in a barren valley with no crop and no water."),
                                      ArticleVersus.Side("What came of it", caption: "Zamzam sprang there, and the valley he left them in is Makkah."), quranic: false)
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("The friend of Allah broke the idols, walked into the fire, and raised the knife: every test asked him for what he loved, and he gave it.")
                }

                // The other half of the bridge: his signs, in Miracles of the Prophets
                // (`ProphetSignsIndex` is the one table both directions read). This file
                // compiles for the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetIbrahimView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "ibrahim")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryIbrahimView"))
                }

                ArticleSourcesSection(article: "ProphetIbrahimView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetIbrahimView")
        .prophetMiraclesHost()
        .navigationTitle(AppLanguage.article("Ibrāhīm"))
    }
}

// MARK: - 7. Lut

struct ProphetLutView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Lūṭ (peace be upon him) was sent to a people who invented an obscenity no nation had committed before, and they were destroyed for it.")
                    #if os(iOS)
                    ArticleFigureCard("lutMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "lut")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Lūṭ (لُوط)**, Lot, believed in Ibrāhīm early (Quran 29:26), and the historians report that he was his **nephew**, the son of his brother Haran. He is named 27 times in the Quran. Allah sent him to the people of Sodom, in the cities of the plain.")

                        ArticleParagraph(verbatim: "He named their sin to them plainly, and the Quran records that no people had done it before them:")
                        ScriptureQuote(quran: "7:80-81")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "He called them for years, and their answer was to threaten to expel him for the crime of wanting to stay clean. The angels came to him as guests, in the form of young men, and his people came running to the house. He offered every appeal he had, and said:")
                        ScriptureQuote(quran: "11:78-80")

                        ArticleParagraph(verbatim: "That night the angels told him to leave with his family before dawn, and not to look back. His wife was not with him in faith and stayed behind with those who were destroyed:")
                        ScriptureQuote(quran: "11:81")

                        ArticleParagraph(verbatim: "At sunrise the cities were overturned and stones of baked clay rained down on them:")
                        ScriptureQuote(quran: "11:82-83")

                        ArticleParagraph(verbatim: "And Allah left their ruin as a clear sign for people who reason:")
                        ScriptureQuote(quran: "29:35")

                        ArticleTimelineCard([
                            ArticleMoment("For years", "He called his people", "Their answer was to threaten to expel him."),
                            ArticleMoment("The guests", "The angels came in the form of young men", "His people came running to the house."),
                            ArticleMoment("That night", "The angels told him to leave before dawn", "With his family. His wife was not with him in faith and stayed behind."),
                            ArticleMoment("At sunrise", "The cities were overturned", "Stones of baked clay rained down on them."),
                            ArticleMoment("Afterwards", "Allah left their ruin as a sign"),
                        ], title: "The call, the night, the sunrise")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **A sin can become a people's identity, and that is when it destroys them.** What was condemned was not only the act but the public, defended, organised practice of it.")

                        ArticleStep("2. **Marriage does not transfer faith.** Lūṭ's wife lived in a prophet's house and was destroyed with her people. The Quran gives her and Nūḥ's wife as the example for this.")

                        ArticleStep("3. **Standing alone is not failure.** He said, if only I had against you some power. Allah records the wish, and He sent the angels the same night.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Lūṭ (لُوط)**, Lot, was sent to the people of Sodom, in the cities of the plain. He named their sin to them plainly, and the Quran records that no people had done it before them:")
                        ScriptureQuote(quran: "7:80-81")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "He called them for years, and their answer was to threaten to expel him. The angels came to him as guests, in the form of young men, and his people came running to the house. That night the angels told him to leave with his family before dawn; his wife was not with him in faith and stayed behind, and at sunrise the cities were overturned and stones of baked clay rained down on them.")

                        ArticleTimelineCard([
                            ArticleMoment("For years", "He called his people", "Their answer was to threaten to expel him."),
                            ArticleMoment("The guests", "The angels came in the form of young men", "His people came running to the house."),
                            ArticleMoment("That night", "The angels told him to leave before dawn", "With his family. His wife was not with him in faith and stayed behind."),
                            ArticleMoment("At sunrise", "The cities were overturned", "Stones of baked clay rained down on them."),
                            ArticleMoment("Afterwards", "Allah left their ruin as a sign"),
                        ], title: "The call, the night, the sunrise")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Lūṭ warned a people who had made a sin into a public custom, and Allah overturned their cities and left the ruins as a sign.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`). This file compiles for
                // the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetLutView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "lut")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryLutView"))
                }

                ArticleSourcesSection(article: "ProphetLutView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetLutView")
        .prophetMiraclesHost()
        .navigationTitle(AppLanguage.article("Lūṭ"))
    }
}

// MARK: - 8. Ismail

struct ProphetIsmailView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Ismāʿīl (peace be upon him) is the son Ibrāhīm was commanded to sacrifice, who helped him raise the Kaʿbah, and the forefather of Prophet Muḥammad.")
                    #if os(iOS)
                    ArticleFigureCard("ibrahimTree").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "ismail")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Ismāʿīl (إِسمَاعِيل)**, Ishmael, is the elder son of Ibrāhīm, born to Ḥajar. The Arabs of the Ḥijāz descend from him, and through him, Prophet Muḥammad (peace and blessings be upon him).")

                        ArticleChainDiagram([
                            ArticleChainLink("Ibrāhīm", "his father"),
                            ArticleChainLink("Ismāʿīl", "the elder son, born to Ḥajar"),
                            ArticleChainLink("The Arabs of the Ḥijāz", "descend from him"),
                            ArticleChainLink("Prophet Muḥammad ﷺ", "through him"),
                        ], caption: "The line to the last of the prophets")

                        ArticleParagraph(verbatim: "Allah praises him for the one quality He mentions first about him:")
                        ScriptureQuote(quran: "19:54-55")

                        ArticleParagraph(verbatim: "He is named among the patient and the righteous:")
                        ScriptureQuote(quran: "21:85")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "As an infant he was left with his mother Hājar in the valley of Makkah, and Zamzam sprang for him there. As a boy he was the one his father saw in the dream, and his answer when told of it is the reason he is honoured:")
                        ScriptureQuote(quran: "37:102")

                        ArticleParagraph(verbatim: "And when he was grown he raised the foundations of the House with his father, and the two of them prayed while they built:")
                        ScriptureQuote(quran: "2:127")

                        ArticleTimelineCard([
                            ArticleMoment("As an infant", "Left with his mother Hājar in the valley of Makkah", "Zamzam sprang for him there."),
                            ArticleMoment("As a boy", "The one his father saw in the dream", "His answer when told of it is the reason he is honoured."),
                            ArticleMoment("When he was grown", "He raised the foundations of the House with his father", "The two of them prayed while they built."),
                        ], title: "Three stages of his life")

                        ArticleParagraph(verbatim: "The Prophet (peace and blessings be upon him) named his own descent from him:")
                        ScriptureQuote(hadith: "muslim:2276", cite: "Ṣaḥīḥ Muslim 2276", arabic: 45...64, english: 7...48)
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **He was true to his promise.** Of everything that could be said about him, Allah chose this. A man who keeps his word is rare enough that Allah praises it by name.")

                        ArticleStep("2. **Obedience is a young man's virtue too.** He was a boy when he told his father to do what he was commanded. Faith is not something that arrives with age.")

                        ArticleStep("3. **Build and ask for acceptance.** Father and son laid the stones of the Kaʿbah and asked Allah to accept it from them. Doing the work is not the same as having it accepted.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Ismāʿīl (إِسمَاعِيل)**, Ishmael, is the elder son of Ibrāhīm, born to Ḥajar. The Arabs of the Ḥijāz descend from him, and through him, Prophet Muḥammad (peace and blessings be upon him).")

                        ArticleChainDiagram([
                            ArticleChainLink("Ibrāhīm", "his father"),
                            ArticleChainLink("Ismāʿīl", "the elder son, born to Ḥajar"),
                            ArticleChainLink("The Arabs of the Ḥijāz", "descend from him"),
                            ArticleChainLink("Prophet Muḥammad ﷺ", "through him"),
                        ], caption: "The line to the last of the prophets")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "As a boy he was the one his father saw in the dream, and his answer when told of it is the reason he is honoured:")
                        ScriptureQuote(quran: "37:102")

                        ArticleParagraph(verbatim: "And when he was grown he raised the foundations of the House with his father.")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("The boy who offered his own neck grew into the man who built the House, and the last of the prophets came from his line.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`). This file compiles for
                // the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetIsmailView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "ismail")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryKabahView"))
                }

                ArticleSourcesSection(article: "ProphetIsmailView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetIsmailView")
        .prophetMiraclesHost()
        .navigationTitle("Isma‘il")
    }
}

// MARK: - 9. Ishaq

struct ProphetIshaqView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Isḥāq (peace be upon him) was the son given to Ibrāhīm and Sārah in old age as glad tidings, and a prophet from whose line came the prophets of the Children of Israel.")
                    #if os(iOS)
                    ArticleFigureCard("ibrahimTree").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "ishaq")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Isḥāq (إِسحَاق)**, Isaac, is the second son of Ibrāhīm, born to Sārah. From his son Yaʿqūb came the twelve tribes and almost every prophet sent to the Children of Israel.")

                    ArticleChainDiagram([
                        ArticleChainLink("Ibrāhīm and Sārah", "his parents"),
                        ArticleChainLink("Isḥāq", "the second son of Ibrāhīm"),
                        ArticleChainLink("Yaʿqūb", "his son"),
                        ArticleChainLink("The twelve tribes", "came from Yaʿqūb"),
                        ArticleChainLink("The prophets of the Children of Israel", "almost every prophet sent to them"),
                    ], caption: "What came through Isḥāq")

                    ArticleParagraph(verbatim: "Allah announced him to Ibrāhīm as glad tidings, and announced his prophethood in the same breath:")
                    ScriptureQuote(quran: "37:112-113")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "The angels who were sent to the people of Lūṭ passed by Ibrāhīm first, and gave the news to Sārah, who was old and barren and laughed in astonishment:")
                        ScriptureQuote(quran: "11:71-73")

                        ArticleVersus(ArticleVersus.Side("Sārah", caption: "Old and barren. She laughed in astonishment at the news."),
                                      ArticleVersus.Side("The news", caption: "A son, a prophet, and a line of prophets after him."), quranic: false)

                        ArticleParagraph(verbatim: "Allah names Isḥāq among those He guided, and joins him to his father and his son as a single line of favour:")
                        ScriptureQuote(quran: "6:84")

                        ArticleParagraph(articleMarkdown: "The Quran gives little of his life beyond this. His importance is in what came through him: **Yaʿqūb**, the twelve tribes, and the long chain of prophets to Banī Isrāʾīl ending with ʿĪsā (peace be upon them all).")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Allah's promise does not answer to age or circumstance.** A barren woman past childbearing was given a son, and a prophet, and a line of prophets after him.")

                        ArticleStep("2. **The glad tidings were of a righteous son, not merely a son.** What was announced was his prophethood. A child is a blessing in proportion to what he becomes.")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Isḥāq was the promise kept to an old man and a barren woman, and the door through which the prophets of Banī Isrāʾīl came.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`, 2026-10-26). This file
                // compiles for the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetIshaqView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "ishaq")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryIshaqView"))
                }

                ArticleSourcesSection(article: "ProphetIshaqView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetIshaqView")
        .prophetMiraclesHost()
        // Its own key: the catalog's "Ishaq" is the qiraat narrator (Latin in Turkish, where the prophet is İshak).
        .navigationTitle(String(localized: "prophet.ishaq", defaultValue: "Ishaq"))
    }
}

// MARK: - 10. Yaqub

struct ProphetYaqubView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Yaʿqūb (peace be upon him), also called Isrāʾīl, is the father of the twelve tribes, whose patience at losing Yūsuf the Quran holds up as beautiful patience.")
                    ArticleRootCard("sabr")
                    #if os(iOS)
                    ArticleFigureCard("yaqubMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "yaqub")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Yaʿqūb (يَعقُوب)**, Jacob, is the son of Isḥāq and grandson of Ibrāhīm. He is also called **Isrāʾīl (إِسرَائِيل)**, and his twelve sons are the twelve tribes: the **Children of Israel, Banī Isrāʾīl (بَنِي إِسرَائِيل)**, are his descendants. He is named 16 times in the Quran.")

                        ArticleParagraph(verbatim: "He was given to Ibrāhīm as an addition beyond what was asked, and made a prophet:")
                        ScriptureQuote(quran: "21:72")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "Most of what the Quran tells of him is inside the story of his son Yūsuf. When Yūsuf told him of the dream, he understood at once what it meant and what his brothers would do:")
                        ScriptureQuote(quran: "12:4-6")

                        ArticleParagraph(articleMarkdown: "When they brought his shirt stained with false blood, he did not scream or curse. He said what the Quran records as his answer, and the phrase in it, **Ṣabrun jamīl (صَبرٌ جَمِيل)**, beautiful patience, became the name for grief borne without complaint to anyone but Allah:")
                        ScriptureQuote(quran: "12:18")

                        ArticleTermCard("Ṣabrun jamīl", arabic: "صَبرٌ جَمِيل", meaning: "Beautiful patience: grief borne without complaint to anyone but Allah.")

                        ArticleParagraph(verbatim: "He wept until his eyes turned white from grief, and he lost his second son too, and still he did not despair:")
                        ScriptureQuote(quran: "12:86-87")

                        ArticleParagraph(verbatim: "At the end of his life his concern was not his wealth or his tribe. He gathered his sons and asked them one question:")
                        ScriptureQuote(quran: "2:133")

                        ArticleTimelineCard([
                            ArticleMoment("The dream", "Yūsuf told him of it", "He understood at once what it meant and what his brothers would do."),
                            ArticleMoment("The shirt", "They brought it stained with false blood", "He did not scream or curse. He answered with beautiful patience."),
                            ArticleMoment("His grief", "He wept until his eyes turned white", "He lost his second son too, and still he did not despair."),
                            ArticleMoment("On his deathbed", "He gathered his sons", "He asked them one question: what they would worship after him."),
                        ], title: "Four moments of his story")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Beautiful patience is not silence about pain.** He said his grief was severe and he wept until he lost his sight. He complained of it to Allah, and to no one else. That is the distinction.")

                        ArticleStep("2. **Despair of Allah's mercy is a disbelief of its own.** He sent his sons back to search after years, when everyone else had given up.")

                        ArticleStep("3. **A father's greatest concern is his children's faith.** On his deathbed he asked them what they would worship after him. Nothing else was worth the question.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Yaʿqūb (يَعقُوب)**, Jacob, is the son of Isḥāq and grandson of Ibrāhīm. He is also called **Isrāʾīl (إِسرَائِيل)**, and his twelve sons are the twelve tribes: the **Children of Israel, Banī Isrāʾīl (بَنِي إِسرَائِيل)**, are his descendants. He is named 16 times in the Quran.")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(articleMarkdown: "Most of what the Quran tells of him is inside the story of his son Yūsuf. When Yūsuf's brothers brought his shirt stained with false blood, he did not scream or curse, and the phrase in his answer, **Ṣabrun jamīl (صَبرٌ جَمِيل)**, beautiful patience, became the name for grief borne without complaint to anyone but Allah:")
                        ScriptureQuote(quran: "12:18")

                        ArticleTermCard("Ṣabrun jamīl", arabic: "صَبرٌ جَمِيل", meaning: "Beautiful patience: grief borne without complaint to anyone but Allah.")

                        ArticleParagraph(verbatim: "He wept until his eyes turned white from grief, and still he did not despair. At the end of his life he gathered his sons and asked them what they would worship after him.")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Yaʿqūb lost a son, went blind with weeping, never once despaired of Allah, and died asking his children only what they would worship.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`). This file compiles for
                // the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetYaqubView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "yaqub")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryYaqubView"))
                }

                ArticleSourcesSection(article: "ProphetYaqubView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetYaqubView")
        .prophetMiraclesHost()
        .navigationTitle("Ya‘qub / Isra’il")
    }
}

// MARK: - 11. Yusuf

struct ProphetYusufView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Yūsuf (peace be upon him) was thrown in a well by his brothers, sold as a slave, imprisoned though innocent, raised to authority over Egypt, and then forgave them all.")
                    #if os(iOS)
                    ArticleFigureCard("yusufSteps").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "yusuf")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Yūsuf (يُوسُف)**, Joseph, is the son of Yaʿqūb. Sūrah Yūsuf tells his life from beginning to end in one continuous account, which the Quran itself calls **the best of stories**, and it is the only story told this way. He is named 27 times.")

                        ScriptureQuote(quran: "12:3")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "It begins with a dream he told his father, and his father told him to keep it from his brothers. They took him out to play, threw him into the bottom of a well, and came back at nightfall weeping with a false-bloodied shirt.")

                        ArticleParagraph(verbatim: "A caravan drew him out and sold him in Egypt for a trifling price. He grew up in the house of a man of rank, and the man's wife sought to seduce him and locked the doors. His answer was one sentence:")
                        ScriptureQuote(quran: "12:23")

                        ArticleParagraph(verbatim: "He chose prison over her, and asked Allah for it plainly:")
                        ScriptureQuote(quran: "12:33")

                        ArticleParagraph(verbatim: "In prison he called two fellow prisoners to tawḥīd before he interpreted their dreams, and he remained there several years after the freed prisoner forgot to mention him (Quran 12:42). When the king's dream came and he was summoned, he refused to leave until his innocence was established. The women confessed:")
                        ScriptureQuote(quran: "12:51")

                        ArticleParagraph(verbatim: "He was given authority over the storehouses of Egypt. His brothers came seeking food and did not know him, and when he finally told them, he did not take a single thing back from them:")
                        ScriptureQuote(quran: "12:90-92")

                        ArticleTimelineCard([
                            ArticleMoment("The dream", "He told his father", "His father told him to keep it from his brothers."),
                            ArticleMoment("The well", "His brothers threw him into the bottom of it", "They came back at nightfall weeping, with a false-bloodied shirt."),
                            ArticleMoment("Sold in Egypt", "A caravan drew him out", "It sold him for a trifling price, and he grew up in the house of a man of rank."),
                            ArticleMoment("The locked doors", "The man's wife sought to seduce him", "His answer was one sentence, and he chose prison over her."),
                            ArticleMoment("Prison", "He remained there several years", "He called two fellow prisoners to tawḥīd before he interpreted their dreams."),
                            ArticleMoment("The king's dream", "Summoned, he refused to leave", "Not until his innocence was established. The women confessed."),
                            ArticleMoment("Authority", "Over the storehouses of Egypt"),
                            ArticleMoment("His brothers", "They came seeking food and did not know him", "When he finally told them, he did not take a single thing back from them."),
                        ], title: "From the well to the storehouses")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Fleeing sin can cost you, and it is still the cheaper price.** He preferred prison to disobedience, and Allah gave him Egypt.")

                        ArticleStep("2. **Clear your name before you accept a position.** He would not walk out of prison under a cloud. Reputation is a trust, not vanity.")

                        ArticleStep("3. **Forgiveness is the strongest thing a person in power can do.** He had every legal right and total authority, and he used neither.")

                        ArticleStep("4. **Whoever fears Allah and is patient, Allah does not waste his reward.** This is the sentence Yūsuf himself gives as the summary of his own life (Quran 12:90).")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Yūsuf (يُوسُف)**, Joseph, is the son of Yaʿqūb. Sūrah Yūsuf tells his life from beginning to end in one continuous account, and it is the only story told this way.")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "It begins with a dream he told his father. His brothers threw him into the bottom of a well, a caravan sold him in Egypt for a trifling price, and the wife of the man of rank in whose house he grew up sought to seduce him and locked the doors. His answer was one sentence:")
                        ScriptureQuote(quran: "12:23")

                        ArticleParagraph(verbatim: "He chose prison over her. When the king summoned him, he refused to leave until his innocence was established, and he was given authority over the storehouses of Egypt. His brothers came seeking food, and when he finally told them who he was, he did not take a single thing back from them.")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("A well, a slave market, a prison, and then a throne: Yūsuf's life is the proof that Allah's plan runs underneath what looks like ruin.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`). This file compiles for
                // the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetYusufView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "yusuf")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryYusufView"))
                }

                ArticleSourcesSection(article: "ProphetYusufView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetYusufView")
        .prophetMiraclesHost()
        .navigationTitle(AppLanguage.article("Yūsuf"))
    }
}

// MARK: - 12. Ayyub

struct ProphetAyyubView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Ayyūb (peace be upon him) lost his health, his wealth and his children, and the Quran names him the model of patience because he never complained of his Lord.")
                    ArticleRootCard("sabr")
                    #if os(iOS)
                    ArticleFigureCard("ayyubSteps").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "ayyub")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Ayyūb (أَيُّوب)**, Job, is named 4 times in the Quran. He was given wealth, family and health, and then all of it was taken, and he bore it for years. Allah's verdict on him is the shortest and highest praise in the matter of patience.")

                        ScriptureQuote(quran: "38:44")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "The Quran does not describe his illness in detail. It records the moment he finally called on his Lord, and the wording is the lesson: he did not ask for removal, he did not ask why, and he mentioned Allah's mercy before he mentioned his own need:")
                        ScriptureQuote(quran: "21:83-84")

                        ArticleChecklist([
                            "He did not ask for removal",
                            "He did not ask why",
                            "He mentioned Allah's mercy before he mentioned his own need",
                        ], title: "How Ayyūb called on his Lord")

                        ArticleParagraph(verbatim: "And Allah's answer came with relief for the body and the family both:")
                        ScriptureQuote(quran: "38:41-44")

                        ArticleParagraph(articleMarkdown: "The oath he had sworn (the commentators report that it concerned his wife; the Quran does not give the detail) ends in mercy: he was told to take a bundle of grass and strike once with it so as not to break his oath. The Quran preserves it as an easing, not a punishment.")

                        ArticleChainDiagram([
                            ArticleChainLink("Given", "wealth, family and health"),
                            ArticleChainLink("Taken", "all of it, and he bore it for years"),
                            ArticleChainLink("He called on his Lord", "and never complained of Him"),
                            ArticleChainLink("Relief", "for the body and the family both: his family back, and the like of them with them"),
                        ], caption: "From loss to relief")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Patience is not refusing to ask.** He did call on his Lord. Patience is in how you ask, and in never accusing Allah in your asking.")

                        ArticleStep("2. **Allah tests those He loves.** Illness is not a sign of Allah's anger. Ayyūb was a prophet through every year of it.")

                        ArticleStep("3. **Relief comes, and it comes complete.** He was given his family back and the like of them with them. Allah does not restore by halves.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Ayyūb (أَيُّوب)**, Job, lost his wealth, his family and his health, and bore it for years. Allah's verdict on him is the highest praise in the matter of patience:")
                        ScriptureQuote(quran: "38:44")

                        ArticleParagraph(verbatim: "When he called on his Lord, he mentioned Allah's mercy before he mentioned his own need:")
                        ScriptureQuote(quran: "21:83-84")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Ayyūb lost everything a man can lose and Allah called him an excellent servant, one who constantly turned back: the whole definition of patience in one verse.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`). This file compiles for
                // the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetAyyubView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "ayyub")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryAyyubView"))
                }

                ArticleSourcesSection(article: "ProphetAyyubView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetAyyubView")
        .prophetMiraclesHost()
        .navigationTitle("Ayyub")
    }
}

// MARK: - 13. Shu'ayb

struct ProphetShuaybView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Shuʿayb (peace be upon him) was sent to Madyan, a people who cheated in weights and measures, and he tied honest trade directly to faith.")
                    #if os(iOS)
                    ArticleFigureCard("shuaybMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "shuayb")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Shuʿayb (شُعَيب)** was sent to **Madyan (مَديَن)**, a trading people of the north-west of Arabia, and to the Companions of the Wood. He is named 11 times in the Quran. He is often called the orator of the prophets for the clarity with which he argued.")

                    ScriptureQuote(quran: "7:85")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "Their sin was not idolatry alone. They short-changed people in the scales, and Shuʿayb made the connection that the Quran keeps making: worship and honest dealing are one religion, not two.")
                        ScriptureQuote(quran: "26:181-183")

                        ArticleParagraph(verbatim: "They answered him with the argument of every people who want religion kept out of their business:")
                        ScriptureQuote(quran: "11:87")

                        ArticleVersus(ArticleVersus.Side("Madyan", caption: "They mocked him for thinking prayer had anything to do with their wealth."),
                                      ArticleVersus.Side("Shuʿayb", caption: "Worship and honest dealing are one religion, not two."), quranic: false, correct: .right)

                        ArticleParagraph(verbatim: "He told them plainly that he was not asking them for anything, and that he did not want to do himself what he forbade them from. When they refused, the punishment took them:")
                        ScriptureQuote(quran: "11:94")

                        ArticleParagraph(articleMarkdown: "Madyan is also where **Mūsā** (peace be upon him) fled after leaving Egypt, where he watered the flocks of two women and married one of them, and served their father ten years. The Quran does not name that father, and the common identification of him as Shuʿayb is not established.")
                        ScriptureQuote(quran: "28:27")

                        ArticleVersus(ArticleVersus.Side("Commonly said", caption: "That the father of the two women in Madyan, whom Mūsā served ten years, was Shuʿayb."),
                                      ArticleVersus.Side("What the Quran says", caption: "It does not name that father. The identification of him as Shuʿayb is not established."), quranic: false, correct: .right)
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Cheating in trade is a matter of creed.** A whole nation was destroyed over weights and measures. Islam does not separate the prayer mat from the marketplace.")

                        ArticleStep("2. **Practise before you preach.** He said he did not want to contradict himself by doing what he forbade. A caller is measured against his own words first.")

                        ArticleStep("3. **“Our wealth is our own business” is an old objection.** They mocked him for thinking prayer had anything to do with their money. It had everything to do with it.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "Their sin was not idolatry alone. They short-changed people in the scales, and Shuʿayb made the connection that the Quran keeps making: worship and honest dealing are one religion, not two. They mocked him for thinking prayer had anything to do with their wealth, and when they refused, the punishment took them.")

                        ArticleVersus(ArticleVersus.Side("Madyan", caption: "They mocked him for thinking prayer had anything to do with their wealth."),
                                      ArticleVersus.Side("Shuʿayb", caption: "Worship and honest dealing are one religion, not two."), quranic: false, correct: .right)
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Shuʿayb told a nation of traders that a crooked scale and a sound faith cannot live in the same man, and they refused to believe him.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`, 2026-10-26). This file
                // compiles for the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetShuaybView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "shuayb")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryShuaybView"))
                }

                ArticleSourcesSection(article: "ProphetShuaybView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetShuaybView")
        .prophetMiraclesHost()
        .navigationTitle("Shu‘ayb")
    }
}

// MARK: - 14. Musa

struct ProphetMusaView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Mūsā (peace be upon him) is the prophet Allah spoke to directly, who confronted Pharaoh, brought the Children of Israel out of Egypt, and received the Torah.")
                    ArticleRootCard("kalim")
                    #if os(iOS)
                    ArticleFigureCard("musaMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "musa")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Mūsā (مُوسَى)**, Moses, is named 136 times in the Quran, more than any other prophet. He is one of the five messengers of firm resolve, and Allah gave him a distinction He gave to no one else in the same way: He spoke to him directly, which is why he is called **Kalīmullāh (كَلِيمُ اللَّه)**.")

                    ScriptureQuote(quran: "4:164")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("EGYPT AND THE FLIGHT")) {
                        ArticleParagraph(verbatim: "He was born while Pharaoh was killing the newborn sons of the Children of Israel. His mother was inspired to put him in the river, and Allah returned him to her arms to be nursed, raised in Pharaoh's own house:")
                        ScriptureQuote(quran: "28:7-13")

                        ArticleParagraph(verbatim: "As a young man he struck an Egyptian in defence of an Israelite and the man died. He did not excuse it. He called it what it was and asked forgiveness:")
                        ScriptureQuote(quran: "28:15-16")

                        ArticleParagraph(verbatim: "He fled to Madyan, watered the flocks of two women, married, and served ten years. On the way back, at the mountain, he saw a fire.")

                        ArticleTimelineCard([
                            ArticleMoment("His birth", "Pharaoh was killing the newborn sons of the Children of Israel"),
                            ArticleMoment("The river", "His mother was inspired to put him in it", "Allah returned him to her arms to be nursed, and he was raised in Pharaoh's own house."),
                            ArticleMoment("As a young man", "He struck an Egyptian, and the man died", "It was in defence of an Israelite. He did not excuse it, and asked forgiveness."),
                            ArticleMoment("Madyan", "He fled there and served ten years", "He watered the flocks of two women, and married."),
                            ArticleMoment("The way back", "At the mountain, he saw a fire"),
                        ], title: "From the river to the fire")
                        #if os(iOS)
                        ArticleFigureCard("nurseRiver")
                        #endif
                    }

                    Section(header: ArticleHeader("THE CALL AND PHARAOH")) {
                        ArticleParagraph(verbatim: "At the valley of Ṭuwā, Allah spoke to him and appointed him:")
                        ScriptureQuote(quran: "20:9-14")

                        ArticleParagraph(verbatim: "He was afraid, and he asked for his brother Hārūn to be sent with him, and he asked for something else first, which is one of the most quoted duʿāʾs in the Quran:")
                        ScriptureQuote(quran: "20:25-28")

                        ArticleParagraph(verbatim: "Pharaoh had claimed divinity outright. Allah sent Mūsā to him with a specific instruction about how to speak to him:")
                        ScriptureQuote(quran: "20:43-44")

                        ArticleParagraph(verbatim: "The magicians were gathered and Mūsā's staff swallowed what they had made. They knew at once that it was not magic, and they believed on the spot. Pharaoh threatened to crucify them, and their answer is one of the great statements of faith in the Quran:")
                        ScriptureQuote(quran: "20:72-73")

                        ArticleChainDiagram([
                            ArticleChainLink("The magicians were gathered"),
                            ArticleChainLink("Mūsā's staff", "swallowed what they had made"),
                            ArticleChainLink("They knew at once", "that it was not magic"),
                            ArticleChainLink("They believed on the spot"),
                            ArticleChainLink("Their answer to Pharaoh", "he threatened to crucify them, and their answer is one of the great statements of faith in the Quran"),
                        ], caption: "The magicians and the staff")
                    }

                    Section(header: ArticleHeader("THE SEA AND THE TORAH")) {
                        ArticleParagraph(verbatim: "He led the Children of Israel out at night. With the sea ahead and Pharaoh's army behind, his people said they were caught, and he answered:")
                        ScriptureQuote(quran: "26:61-63")

                        ArticleParagraph(verbatim: "The sea parted, they crossed, and Pharaoh drowned in it. Allah says his body was preserved as a sign. Mūsā went to the mountain for forty nights and was given the Torah, and while he was away his people made the calf.")

                        ArticleTimelineCard([
                            ArticleMoment("At night", "He led the Children of Israel out"),
                            ArticleMoment("At the sea", "The sea ahead, Pharaoh's army behind", "His people said they were caught. He said his Lord was with him and would guide him."),
                            ArticleMoment("The crossing", "The sea parted and they crossed", "Pharaoh drowned in it. Allah says his body was preserved as a sign."),
                            ArticleMoment("Forty nights", "On the mountain, he was given the Torah", "While he was away, his people made the calf."),
                        ], title: "The sea and the Torah")

                        ArticleParagraph(verbatim: "He asked to see his Lord, and was answered:")
                        ScriptureQuote(quran: "7:143")

                        ArticleParagraph(articleMarkdown: "The Prophet (peace and blessings be upon him) fasted **ʿĀshūrāʾ** for the same deliverance, and claimed Mūsā as his own:")
                        ScriptureQuote(hadith: "bukhari:2004", cite: "Ṣaḥīḥ al-Bukhārī 2004", english: [48...55, 56...71])
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Speak gently, even to a tyrant.** The instruction to Mūsā and Hārūn before Pharaoh was to speak a gentle word. If that was the manner with Pharaoh, harshness has no excuse anywhere else.")

                        ArticleStep("2. **Ask Allah to open your chest before you ask Him for the task.** His duʿāʾ at Ṭuwā asked for ease in himself first, and for a helper, before anything else.")

                        ArticleStep("3. **Certainty is not the absence of a visible way out.** With the sea in front and the army behind, he said his Lord was with him and would guide him, and the sea was not yet open when he said it.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("EGYPT AND THE FLIGHT")) {
                        ArticleParagraph(verbatim: "He was born while Pharaoh was killing the newborn sons of the Children of Israel. His mother was inspired to put him in the river, and Allah returned him to her arms, to be raised in Pharaoh's own house. As a young man he struck an Egyptian in defence of an Israelite and the man died; he fled to Madyan, married, and served ten years.")
                        #if os(iOS)
                        ArticleFigureCard("nurseRiver")
                        #endif
                    }

                    Section(header: ArticleHeader("THE CALL AND PHARAOH")) {
                        ArticleParagraph(verbatim: "At the valley of Ṭuwā, Allah spoke to him and appointed him, and sent him with his brother Hārūn to Pharaoh, who had claimed divinity outright, with a specific instruction about how to speak to him:")
                        ScriptureQuote(quran: "20:43-44")

                        ArticleParagraph(verbatim: "The magicians were gathered, Mūsā's staff swallowed what they had made, and they believed on the spot.")
                    }

                    Section(header: ArticleHeader("THE SEA AND THE TORAH")) {
                        ArticleParagraph(verbatim: "He led the Children of Israel out at night. With the sea ahead and Pharaoh's army behind, his people said they were caught, and he answered:")
                        ScriptureQuote(quran: "26:61-63")

                        ArticleParagraph(verbatim: "The sea parted, they crossed, and Pharaoh drowned in it. Mūsā went to the mountain for forty nights and was given the Torah.")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Raised in the tyrant's house to bring down the tyrant, Mūsā was given the Torah, the sea, and the honour of being spoken to by Allah directly.")
                }

                // The other half of the bridge: his signs, in Miracles of the Prophets
                // (`ProphetSignsIndex` is the one table both directions read). This file
                // compiles for the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetMusaView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "musa")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryMusaEarlyView"))
                }

                ArticleSourcesSection(article: "ProphetMusaView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetMusaView")
        .prophetMiraclesHost()
        .navigationTitle(AppLanguage.article("Mūsā"))
    }
}

// MARK: - 15. Harun

struct ProphetHarunView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Hārūn (peace be upon him) was the brother Mūsā asked for, sent with him to Pharaoh, and left in charge when Mūsā went to the mountain.")
                    #if os(iOS)
                    ArticleFigureCard("twoImrans").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "harun")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Hārūn (هَارُون)**, Aaron, is the brother of Mūsā (the commentators report that he was the elder) and a prophet in his own right. He is the answer to a duʿāʾ: Mūsā asked for him by name, and Allah granted it.")

                        ScriptureQuote(quran: "20:29-32")

                        ArticleParagraph(verbatim: "Allah records the granting of that request as a mercy, and calls Hārūn a prophet in the same verse:")
                        ScriptureQuote(quran: "19:53")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "He was more eloquent than Mūsā, and Mūsā said so when he asked for him. The two went to Pharaoh together and were told together not to fear.")

                        ArticleParagraph(verbatim: "When Mūsā went to the mountain for forty nights he left Hārūn over his people, and in his absence as-Sāmirī made the calf. Hārūn warned them and they would not listen:")
                        ScriptureQuote(quran: "20:90-91")

                        ArticleParagraph(verbatim: "Mūsā returned in fury and seized his brother by the head and beard. Hārūn's answer shows what he had been weighing:")
                        ScriptureQuote(quran: "20:94")

                        ArticleParagraph(verbatim: "He had feared that acting against them would split the people, and he had chosen to hold them together and wait. Mūsā then prayed for them both.")

                        ArticleTimelineCard([
                            ArticleMoment("The request", "Mūsā asked for him by name", "He was more eloquent than Mūsā, and Mūsā said so."),
                            ArticleMoment("Before Pharaoh", "The two went together", "They were told together not to fear."),
                            ArticleMoment("Forty nights", "Mūsā left him over his people", "In his absence as-Sāmirī made the calf. Hārūn warned them and they would not listen."),
                            ArticleMoment("Mūsā's return", "He seized his brother by the head and beard", "Hārūn had feared that acting against them would split the people. Mūsā then prayed for them both."),
                        ], title: "Beside Mūsā")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Ask Allah for the help you need, by name.** Mūsā asked for his brother specifically, and Allah gave him a prophet as his helper.")

                        ArticleStep("2. **Unity is weighed against correction, and it is a real weight.** Hārūn feared dividing the people. The Quran records his reasoning without condemning it.")

                        ArticleStep("3. **A deputy is answerable.** He was left in charge and he was questioned about what happened on his watch, though he had warned them.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Hārūn (هَارُون)**, Aaron, is the brother of Mūsā and a prophet in his own right. He is the answer to a duʿāʾ: Mūsā asked for him by name, and Allah granted it.")

                        ScriptureQuote(quran: "20:29-32")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "When Mūsā went to the mountain for forty nights he left Hārūn over his people, and in his absence as-Sāmirī made the calf. Hārūn warned them, and chose to hold the people together rather than split them.")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Hārūn was given to Mūsā as an answered prayer, stood beside him before Pharaoh, and held a people together while they turned to a calf.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`). This file compiles for
                // the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetHarunView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "harun")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryHarunView"))
                }

                ArticleSourcesSection(article: "ProphetHarunView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetHarunView")
        .prophetMiraclesHost()
        .navigationTitle("Harun")
    }
}

// MARK: - 16. Dhul-Kifl

struct ProphetDhulKiflView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Dhul-Kifl (peace be upon him) is named twice in the Quran, both times among the patient and the excellent, and nothing more of his story is given.")
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "dhulkifl")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Dhul-Kifl (ذُو الكِفل)** is one of the briefest entries in the Quran. He is named twice, each time in a list of prophets Allah praises, and no episode of his life is related.")

                    ScriptureQuote(quran: "21:85-86")

                    ArticleParagraph(verbatim: "And again among the excellent:")
                    ScriptureQuote(quran: "38:48")
                    #if os(iOS)
                    ArticleFigureCard("kiflLists")
                    #endif
                }

                Section(header: ArticleHeader("WHAT IS AND IS NOT ESTABLISHED")) {
                    ArticleParagraph(articleMarkdown: "His name is often explained as “the one of the portion” or “the one who took on a guarantee,” from **kifl (كِفل)**, a share or a pledge, and he is commonly identified with Ezekiel. He is also said to have pledged to fast by day, stand by night and judge without anger, and to have kept it.")

                    ArticleParagraph(verbatim: "None of that is established from the Quran or from an authentic narration. Scholars even differed over whether he was a prophet at all or a righteous man, though the apparent meaning of the verses, since he is listed among prophets, is that he was one.")

                    ArticleVersus(ArticleVersus.Side("Not established", caption: "The explanations of his name, that he was Ezekiel, and the pledge to fast by day, stand by night and judge without anger."),
                                  ArticleVersus.Side("What the Quran gives", caption: "His name, twice, each time in a list of prophets Allah praises: among the patient and the excellent. No episode of his life is related."), quranic: false, correct: .right)

                    ArticleParagraph(verbatim: "The Prophet (peace and blessings be upon him) gave the rule for reports like these:")
                    ScriptureQuote(hadith: "bukhari:7362", cite: "Ṣaḥīḥ al-Bukhārī 7362", english: 28...56)
                }

                Section(header: ArticleHeader("LESSONS")) {
                    ArticleStep("1. **Allah's testimony is the whole record.** Patient, righteous, among the excellent: that is what Allah chose to preserve about him, and it is more than a biography.")

                    ArticleStep("2. **Do not fill Allah's silences.** The honest answer about his life is that we do not know, and saying so is part of knowledge.")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Two verses, both of them praise, and no story: Dhul-Kifl is remembered for his patience and for nothing we were told to add to it.")
                }

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "dhulkifl")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryDhulKiflView"))
                }

                ArticleSourcesSection(article: "ProphetDhulKiflView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetDhulKiflView")
        .prophetMiraclesHost()
        .navigationTitle("Dhul-Kifl")
    }
}

// MARK: - 17. Dawud

struct ProphetDawudView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Dāwūd (peace be upon him) killed Jālūt as a young man, was given kingship and the Zabūr, and the mountains and birds joined him when he praised Allah.")
                    #if os(iOS)
                    ArticleFigureCard("dawudNight").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "dawud")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Dāwūd (دَاوُود)**, David, is both a prophet and a king, which the Quran notes as a combined gift. He was given the **Zabūr (زَبُور)**, the Psalms. He is named 16 times.")

                    ScriptureQuote(quran: "2:251")

                    ArticleParagraph(verbatim: "He was in the army of Ṭālūt when he killed Jālūt, and Allah gave him kingship and wisdom afterwards.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("WHAT HE WAS GIVEN")) {
                        ArticleParagraph(verbatim: "Allah subjected the mountains and the birds to praise along with him, and softened iron in his hands:")
                        ScriptureQuote(quran: "34:10-11")

                        ArticleChecklist([
                            "**Kingship and wisdom**, after he killed Jālūt",
                            "**The Zabūr**, the Psalms",
                            "**The mountains and the birds**, subjected to praise along with him",
                            "**Iron**, softened in his hands",
                        ], title: "What Dāwūd was given")

                        ArticleParagraph(verbatim: "He made his own armour and ate from the work of his hands. The Prophet (peace and blessings be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:2073", cite: "Ṣaḥīḥ al-Bukhārī 2073", english: 4...19)

                        ArticleParagraph(verbatim: "His worship was the measure the Prophet (peace and blessings be upon him) held up as the best, precisely because it was sustainable:")
                        ScriptureQuote(hadith: "bukhari:1131", cite: "Ṣaḥīḥ al-Bukhārī 1131", english: 5...57)

                        ArticleTableCard("The worship of Dāwūd", columns: ["Worship", "His measure"], rows: [
                            ["The night", "He slept half of it, prayed a third, and slept its last sixth"],
                            ["Fasting", "Every other day"],
                        ], note: "The Prophet ﷺ called this the most beloved to Allah, not the most extreme.")

                        ArticleParagraph(verbatim: "He judged between people, and Allah taught him and his son in a case where they ruled differently and praised them both:")
                        ScriptureQuote(quran: "21:78-79")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Eat from the work of your own hands.** A prophet and a king made armour for a living. Work is not beneath anyone.")

                        ArticleStep("2. **The best worship is what you can keep up.** Sleeping half the night, praying a third of it and sleeping its last sixth, and fasting every other day: the Prophet called this the most beloved to Allah, not the most extreme.")

                        ArticleStep("3. **A sincere judge who errs is not condemned.** Allah gave understanding to Sulaymān in that case and praised both of them for judgement and knowledge.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("WHAT HE WAS GIVEN")) {
                        ArticleParagraph(verbatim: "Allah subjected the mountains and the birds to praise along with him, and softened iron in his hands, and he made his own armour.")

                        ArticleChecklist([
                            "**Kingship and wisdom**, after he killed Jālūt",
                            "**The Zabūr**, the Psalms",
                            "**The mountains and the birds**, subjected to praise along with him",
                            "**Iron**, softened in his hands",
                        ], title: "What Dāwūd was given")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Dāwūd was given a kingdom, a scripture, a voice the mountains answered, and a trade he lived from: worship and work in one life.")
                }

                // The other half of the bridge: his signs, in Miracles of the Prophets
                // (`ProphetSignsIndex` is the one table both directions read). This file
                // compiles for the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetDawudView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "dawud")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryDawudView"))
                }

                ArticleSourcesSection(article: "ProphetDawudView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetDawudView")
        .prophetMiraclesHost()
        .navigationTitle("Dawud")
    }
}

// MARK: - 18. Sulayman

struct ProphetSulaymanView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Sulaymān (peace be upon him) was given a kingdom like no one after him, understood the speech of birds and ants, and ruled over the jinn and the wind.")
                    #if os(iOS)
                    ArticleFigureCard("sulaymanMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "sulayman")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Sulaymān (سُلَيمَان)**, Solomon, is the son of Dāwūd and inherited his prophethood and his kingdom. He asked Allah for a kingdom that would belong to no one after him, and it was given:")

                    ScriptureQuote(quran: "38:35-36")

                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "He was taught the speech of the birds, and the Quran records him overhearing an ant warn her colony to get out of the way of his armies. His reaction was not pride at the power but gratitude for it:")
                        ScriptureQuote(quran: "27:16-19")

                        ArticleParagraph(verbatim: "The hoopoe brought him news of a queen in Sabaʾ whose people prostrated to the sun. He did not act on the report until he had checked it:")
                        ScriptureQuote(quran: "27:27-28")

                        ArticleParagraph(verbatim: "And the letter he sent called her to Islam, not to submission to himself:")
                        ScriptureQuote(quran: "27:30-31")

                        ArticleParagraph(verbatim: "Her throne was brought to him in the time it takes to blink, by one who had knowledge of the Scripture, and again his response was about himself and not about the marvel:")
                        ScriptureQuote(quran: "27:40")

                        ArticleTableCard("Four episodes of his story", columns: ["Episode", "What happened", "His response"], rows: [
                            ["The ant", "He overheard her warn her colony", "Gratitude for the power, not pride"],
                            ["The hoopoe", "It brought news of a queen in Sabaʾ", "He checked the report before acting"],
                            ["The letter", "He sent it to the queen", "It called her to Islam, not to himself"],
                            ["The throne", "Brought in the time it takes to blink", "About himself, not about the marvel"],
                        ])

                        ArticleParagraph(verbatim: "She came, saw, and declared her faith along with him. And when Sulaymān died, the jinn who had been made to labour for him did not know it until a worm ate through his staff and he fell, which the Quran gives as proof that they do not know the unseen:")
                        ScriptureQuote(quran: "34:14")

                        ArticleChainDiagram([
                            ArticleChainLink("Sulaymān died", "the jinn made to labour for him did not know it"),
                            ArticleChainLink("A worm ate through his staff", "and he fell"),
                            ArticleChainLink("The jinn do not know the unseen", "the Quran gives this as the proof"),
                        ], caption: "What his death proved")
                    }

                    Section(header: ArticleHeader("MAGIC IS NOT HIS")) {
                        ArticleParagraph(verbatim: "Sulaymān is falsely associated with magic and with talismans bearing his name. The Quran answers this charge directly and clears him of it:")
                        ScriptureQuote(quran: "2:102", words: 0...23)

                        ArticleParagraph(articleMarkdown: "Magic is **kufr**, disbelief, and Sulaymān did not disbelieve. Any amulet, seal or ring sold in his name is a lie against a prophet.")

                        ArticleVersus(ArticleVersus.Side("The false association", caption: "Magic, and talismans bearing his name."),
                                      ArticleVersus.Side("The truth", caption: "Magic is **kufr**, disbelief, and Sulaymān did not disbelieve. Any amulet, seal or ring sold in his name is a lie against a prophet."), quranic: false, correct: .right)
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **The greater the blessing, the greater the gratitude owed.** At every marvel in his story, Sulaymān's first words are about thanking Allah and about his own soul.")

                        ArticleStep("2. **Verify a report before you act on it.** He told the hoopoe he would see whether it had told the truth, and he checked before he acted.")

                        ArticleStep("3. **The jinn do not know the unseen.** They laboured on for a dead king leaning on a staff. This one verse closes the door on every claim built on their supposed knowledge.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "He was taught the speech of the birds, and when he overheard an ant warn her colony to get out of the way of his armies, his reaction was not pride at the power but gratitude for it. The hoopoe brought him news of a queen in Sabaʾ whose people prostrated to the sun. He did not act on the report until he had checked it, and the letter he sent called her to Islam, not to submission to himself:")
                        ScriptureQuote(quran: "27:30-31")

                        ArticleParagraph(verbatim: "She came, saw, and declared her faith along with him. And when Sulaymān died, the jinn who had been made to labour for him did not know it until a worm ate through his staff and he fell, which the Quran gives as proof that they do not know the unseen:")
                        ScriptureQuote(quran: "34:14")

                        ArticleChainDiagram([
                            ArticleChainLink("Sulaymān died", "the jinn made to labour for him did not know it"),
                            ArticleChainLink("A worm ate through his staff", "and he fell"),
                            ArticleChainLink("The jinn do not know the unseen", "the Quran gives this as the proof"),
                        ], caption: "What his death proved")
                    }

                    Section(header: ArticleHeader("MAGIC IS NOT HIS")) {
                        ArticleParagraph(articleMarkdown: "Sulaymān is falsely associated with magic and with talismans bearing his name. Magic is **kufr**, disbelief, and Sulaymān did not disbelieve: any amulet, seal or ring sold in his name is a lie against a prophet.")

                        ArticleVersus(ArticleVersus.Side("The false association", caption: "Magic, and talismans bearing his name."),
                                      ArticleVersus.Side("The truth", caption: "Magic is **kufr**, disbelief, and Sulaymān did not disbelieve. Any amulet, seal or ring sold in his name is a lie against a prophet."), quranic: false, correct: .right)
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Given wind, jinn, and the speech of animals, Sulaymān's recorded reaction to all of it was to ask Allah to let him be grateful.")
                }

                // The other half of the bridge: his signs, in Miracles of the Prophets
                // (`ProphetSignsIndex` is the one table both directions read). This file
                // compiles for the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetSulaymanView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "sulayman")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StorySulaymanView"))
                }

                ArticleSourcesSection(article: "ProphetSulaymanView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetSulaymanView")
        .prophetMiraclesHost()
        .navigationTitle("Sulayman")
    }
}

// MARK: - 19. Ilyas

struct ProphetIlyasView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Ilyās (peace be upon him) was sent to a people who worshipped an idol called Baʿl, and he called them back to Allah alone.")
                    #if os(iOS)
                    ArticleFigureCard("ilyasMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "ilyas")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Ilyās (إِليَاس)**, Elias, is named twice in the Quran. He was sent to a people of the Children of Israel who had taken an idol named **Baʿl (بَعل)** beside Allah.")

                    ScriptureQuote(quran: "37:123-126")
                }

                Section(header: ArticleHeader("HIS STORY")) {
                    ArticleParagraph(verbatim: "The Quran's account is short. He called them, they denied him, and Allah records the outcome and the reason for it:")
                    ScriptureQuote(quran: "37:127-132")

                    ArticleParagraph(verbatim: "Allah also names him among the guided, in the line of Ibrāhīm:")
                    ScriptureQuote(quran: "6:85")

                    ArticleParagraph(verbatim: "Beyond this the Quran and the authentic Sunnah give nothing. The many stories told of him, including that he is still alive, are not established.")

                    ArticleVersus(ArticleVersus.Side("Not established", caption: "The many stories told of him, including that he is still alive."),
                                  ArticleVersus.Side("What the Quran gives", caption: "He called a people who had taken the idol Baʿl beside Allah, and they denied him. Allah names him among the guided, in the line of Ibrāhīm."), quranic: false, correct: .right)
                }

                Section(header: ArticleHeader("LESSONS")) {
                    ArticleStep("1. **Every idol has a name, and naming it is part of the call.** He did not speak about shirk in the abstract. He asked them why they called on Baʿl.")

                    ArticleStep("2. **“Will you not fear Allah?” is the whole message.** His opening question is the same one Nūḥ, Hūd, Ṣāliḥ and Shuʿayb opened with.")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Ilyās asked a people worshipping an idol why they had left the best of creators, and Allah preserved his name among the believers.")
                }

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "ilyas")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryIlyasView"))
                }

                ArticleSourcesSection(article: "ProphetIlyasView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetIlyasView")
        .prophetMiraclesHost()
        .navigationTitle("Ilyas")
    }
}

// MARK: - 20. Alyasa

struct ProphetAlyasaView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Alyasaʿ (peace be upon him) is named twice in the Quran, both times among the chosen and the excellent, with no episode of his life related.")
                    #if os(iOS)
                    ArticleFigureCard("holyLandMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "alyasa")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Alyasaʿ (اليَسَع)**, Elisha, was a prophet of the Children of Israel. Like Dhul-Kifl and Idrīs, the Quran names him in praise and tells no story about him.")

                    ScriptureQuote(quran: "6:86")

                    ArticleParagraph(verbatim: "And among the excellent:")
                    ScriptureQuote(quran: "38:48")
                }

                Section(header: ArticleHeader("WHAT IS AND IS NOT ESTABLISHED")) {
                    ArticleParagraph(verbatim: "He is commonly said to have been the companion and successor of Ilyās. That comes from the reports of the People of the Scripture and is not established from the Quran or an authentic narration, so it is neither affirmed nor denied.")

                    ArticleParagraph(verbatim: "What Allah does state is his rank, and He states it twice: chosen above the worlds, and among the excellent.")

                    ArticleVersus(ArticleVersus.Side("Not established", caption: "That he was the companion and successor of Ilyās. It is neither affirmed nor denied."),
                                  ArticleVersus.Side("What Allah states", caption: "His rank, stated twice: chosen above the worlds, and among the excellent."), quranic: false, correct: .right)
                }

                Section(header: ArticleHeader("LESSONS")) {
                    ArticleStep("1. **Being counted among them is the honour.** Allah lists him beside Ismāʿīl and Yūnus and says He preferred them above the worlds. No further detail is needed for that to mean something.")

                    ArticleStep("2. **A believer accepts the limits of what was revealed.** Belief in the prophets includes believing in those whose names and stories we were never given at all.")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Alyasaʿ is named among those Allah chose above the worlds, and that is the entire record we were given of him.")
                }

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "alyasa")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryAlyasaView"))
                }

                ArticleSourcesSection(article: "ProphetAlyasaView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetAlyasaView")
        .prophetMiraclesHost()
        .navigationTitle("Alyasa")
    }
}

// MARK: - 21. Yunus

struct ProphetYunusView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Yūnus (peace be upon him) left his people without permission, was swallowed by the whale, and the duʿāʾ he made in that darkness is answered for anyone who says it.")
                    #if os(iOS)
                    ArticleFigureCard("yunusMap").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "yunus")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Yūnus (يُونُس)**, Jonah, was sent to the people of Nineveh. He is named 4 times and a sūrah carries his name. He is also called **Dhun-Nūn (ذُو النُّون)**, the one of the whale, and **Ṣāḥib al-Ḥūt**, the companion of the fish.")

                        ScriptureQuote(quran: "37:139-141")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "He called his people and they did not answer, and he left them in anger before he was given permission to. He boarded a ship, lots were drawn, and he was thrown into the sea and swallowed by the whale.")

                        ArticleParagraph(verbatim: "In three layers of darkness he called out, and the Quran preserves the exact words:")
                        ScriptureQuote(quran: "21:87-88")

                        ArticleParagraph(articleMarkdown: "This is the **Duʿāʾ of Yūnus**, and the Prophet (peace and blessings be upon him) said of it:")
                        ScriptureQuote(hadith: "tirmidhi:3505", cite: "Jāmiʿ at-Tirmidhī 3505; graded Ṣaḥīḥ by al-Albānī", english: 0...58)

                        ArticleChainDiagram([
                            ArticleChainLink("Allah's oneness and perfection", "his duʿāʾ declares these first"),
                            ArticleChainLink("His own wrong", "only then does he confess"),
                            ArticleChainLink("The answer", "that order is why it is answered"),
                        ], caption: "The order of the Duʿāʾ of Yūnus")

                        ArticleParagraph(verbatim: "Allah says that had he not been of those who exalt Him, he would have stayed in the whale's belly until the Day of Resurrection. He was cast onto the open shore, ill, and a gourd plant was made to grow over him.")

                        ArticleParagraph(verbatim: "And his people, alone among all the nations the Quran mentions, believed before the punishment fell:")
                        ScriptureQuote(quran: "10:98")

                        ArticleTimelineCard([
                            ArticleMoment("His people", "He called them and they did not answer", "He left them in anger, before he was given permission to."),
                            ArticleMoment("The ship", "Lots were drawn", "He was thrown into the sea and swallowed by the whale."),
                            ArticleMoment("In the whale", "He called out in three layers of darkness", "The Quran preserves the exact words."),
                            ArticleMoment("The shore", "He was cast onto it, ill", "A gourd plant was made to grow over him."),
                        ], title: "The leaving, the whale, the shore")

                        ArticleParagraph(verbatim: "The Prophet (peace and blessings be upon him) also forbade anyone to claim superiority over him:")
                        ScriptureQuote(hadith: "bukhari:3416", cite: "Ṣaḥīḥ al-Bukhārī 3416", english: 4...14)
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Begin with tawḥīd, then admit the wrong.** His duʿāʾ declares Allah's oneness and perfection first and only then confesses. That order is why it is answered.")

                        ArticleStep("2. **No darkness is outside Allah's reach.** Inside a whale, inside the sea, inside the night, and he was heard.")

                        ArticleStep("3. **A caller does not get to quit on his own timing.** His leaving was before permission, and the Quran never hides it.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Yūnus (يُونُس)**, Jonah, was sent to the people of Nineveh. He is named 4 times and a sūrah carries his name. He is also called **Dhun-Nūn (ذُو النُّون)**, the one of the whale, and **Ṣāḥib al-Ḥūt**, the companion of the fish.")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "He left his people in anger before he was given permission, was thrown from a ship into the sea, and was swallowed by the whale. In three layers of darkness he called out, and the Quran preserves the exact words:")
                        ScriptureQuote(quran: "21:87-88")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Yūnus walked away, was swallowed by the sea, and called on Allah in words that are answered for every Muslim who calls with them.")
                }

                // The other half of the bridge: his signs, in Miracles of the Prophets
                // (`ProphetSignsIndex` is the one table both directions read). This file
                // compiles for the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetYunusView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "yunus")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryYunusView"))
                }

                ArticleSourcesSection(article: "ProphetYunusView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetYunusView")
        .prophetMiraclesHost()
        .navigationTitle("Yunus")
    }
}

// MARK: - 22. Zakariya

struct ProphetZakariyaView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Zakariyyā (peace be upon him) was an old man with a barren wife who asked Allah for an heir in private, and was given Yaḥyā.")
                    #if os(iOS)
                    ArticleFigureCard("imranTree").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "zakariyya")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Zakariyyā (زَكَرِيَّا)**, Zachariah, was a prophet of the Children of Israel and the guardian of **Maryam**. He is named 7 times in the Quran. He worked as a carpenter, and the Prophet (peace and blessings be upon him) mentioned it:")
                        ScriptureQuote(hadith: "muslim:2379", cite: "Ṣaḥīḥ Muslim 2379", english: 0...7)

                        ArticleParagraph(verbatim: "He was appointed over Maryam, and what he saw in her chamber is what moved him to ask:")
                        ScriptureQuote(quran: "3:37")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "He was old, his bones had weakened, his head was aflame with grey, and his wife had been barren all her life. He did not ask loudly:")
                        ScriptureQuote(quran: "19:2-6")

                        ArticleParagraph(verbatim: "Allah answered him with the news of a son and even named the child Himself, and said He had given that name to no one before:")
                        ScriptureQuote(quran: "19:7")

                        ArticleVersus(ArticleVersus.Side("The impossibility", caption: "He was old, his bones had weakened, his head was aflame with grey, and his wife had been barren all her life."),
                                      ArticleVersus.Side("The answer", caption: "News of a son, and Allah named the child Himself: Yaḥyā."), quranic: false)

                        ArticleParagraph(verbatim: "He asked for a sign and was given one: he would not speak to people for three nights though he was sound. And the Quran sums up why such people are answered:")
                        ScriptureQuote(quran: "21:89-90")
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Call on Allah in secret.** The Quran points out that he called his Lord a private call. The best duʿāʾ has no audience.")

                        ArticleStep("2. **Nothing is too late to ask for.** An old man with a barren wife asked for a child, and the Quran preserves both the impossibility and the answer.")

                        ArticleStep("3. **Ask for what will outlast you.** He wanted an heir to the religion, not to an estate. He said he feared for what would come after him.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**Zakariyyā (زَكَرِيَّا)**, Zachariah, was a prophet of the Children of Israel and the guardian of **Maryam**. He is named 7 times in the Quran.")
                    }

                    Section(header: ArticleHeader("HIS STORY")) {
                        ArticleParagraph(verbatim: "He was old, his bones had weakened, his head was aflame with grey, and his wife had been barren all her life. He did not ask loudly:")
                        ScriptureQuote(quran: "19:2-6")

                        ArticleParagraph(verbatim: "Allah answered him with the news of a son, and named the child Himself: Yaḥyā.")

                        ArticleVersus(ArticleVersus.Side("The impossibility", caption: "He was old, his bones had weakened, his head was aflame with grey, and his wife had been barren all her life."),
                                      ArticleVersus.Side("The answer", caption: "News of a son, and Allah named the child Himself: Yaḥyā."), quranic: false)
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("A private prayer from an old man who had every reason not to bother, and Allah named the child before he was born.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`). This file compiles for
                // the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetZakariyaView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "zakariyya")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryZakariyyaView"))
                }

                ArticleSourcesSection(article: "ProphetZakariyaView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetZakariyaView")
        .prophetMiraclesHost()
        .navigationTitle("Zakariya")
    }
}

// MARK: - 23. Yahya

struct ProphetYahyaView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Yaḥyā (peace be upon him) was given wisdom as a child, and Allah greeted him with peace on the day he was born, the day he dies, and the day he is raised.")
                    #if os(iOS)
                    ArticleFigureCard("imranTree").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "yahya")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Yaḥyā (يَحيَى)**, John the Baptist, is the son of Zakariyyā, the answer to his father's private prayer. Allah named him Himself and gave him qualities in a single verse that few others are given.")

                    ScriptureQuote(quran: "19:12-15")
                }

                Section(header: ArticleHeader("HIS STORY")) {
                    ArticleParagraph(articleMarkdown: "He was given the Scripture and told to take it **with strength** while still a boy, and he was given wisdom as a child. Allah describes him as dutiful to his parents and says plainly that he was not arrogant or disobedient.")

                    ArticleChecklist([
                        "Allah named him Himself",
                        "Given the Scripture while still a boy, and told to take it **with strength**",
                        "Given wisdom as a child",
                        "Dutiful to his parents",
                        "Not arrogant or disobedient",
                    ], title: "What Allah says of Yaḥyā")

                    ArticleParagraph(verbatim: "He confirmed ʿĪsā (peace be upon him) and was among the first to do so:")
                    ScriptureQuote(quran: "3:39")

                    ArticleParagraph(verbatim: "He and his family are described as those who hurried to good deeds and called on Allah in hope and fear (Quran 21:90). The greeting of peace given to him is the same threefold greeting given to ʿĪsā.")

                    ArticleTimelineCard([
                        ArticleMoment("His birth", "Peace on the day he was born"),
                        ArticleMoment("His death", "Peace on the day he dies"),
                        ArticleMoment("His resurrection", "Peace on the day he is raised", "The same threefold greeting is given to ʿĪsā."),
                    ], title: "Allah's greeting of peace to Yaḥyā")
                }

                Section(header: ArticleHeader("LESSONS")) {
                    ArticleStep("1. **Take the Book with strength.** Not casually, not as decoration. The command to Yaḥyā was to hold it firmly, and it was given to him as a child.")

                    ArticleStep("2. **Youth is no excuse for shallowness.** Allah gave him judgement while he was still young. Age is not the qualification.")

                    ArticleStep("3. **Chastity and kindness to parents are named beside prophethood.** Allah lists them among his honours, which tells you what Allah counts as an honour.")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Named by Allah, given wisdom as a boy, dutiful to his parents, and greeted with peace at birth, at death, and at the resurrection.")
                }

                // His signs, in Miracles of the Prophets (`ProphetSignsIndex`). This file compiles for
                // the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetYahyaView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "yahya")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryYahyaView"))
                }

                ArticleSourcesSection(article: "ProphetYahyaView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetYahyaView")
        .prophetMiraclesHost()
        .navigationTitle("Yahya")
    }
}

// MARK: - 24. Isa

struct ProphetIsaView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: ʿĪsā (peace be upon him) was born to Maryam without a father, given the Injīl, raised up by Allah before he could be killed, and will return before the Hour. He is a servant of Allah, not His son.")
                    ArticleRootCard("masih")
                    #if os(iOS)
                    ArticleFigureCard("isaReturn").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "isa")

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**ʿĪsā ibn Maryam (عِيسَى ابنُ مَريَم)**, Jesus son of Mary, is one of the five messengers of firm resolve. He is named 25 times in the Quran, given the **Injīl (إِنجِيل)**, the Gospel, and is called the **Masīḥ (مَسِيح)**, the Messiah. His mother Maryam is the only woman named in the Quran, and a sūrah carries her name.")

                        ScriptureQuote(quran: "3:45-47")
                    }

                    Section(header: ArticleHeader("HIS BIRTH AND SIGNS")) {
                        ArticleParagraph(verbatim: "He was created without a father, and the Quran compares that creation to Ādam's, who had neither father nor mother:")
                        ScriptureQuote(quran: "3:59")

                        ArticleParagraph(verbatim: "Maryam withdrew to a remote place, and she bore him alone under a palm tree. When she brought him to her people and they accused her, she pointed to the infant, and he spoke from the cradle:")
                        ScriptureQuote(quran: "19:29-33")

                        ArticleParagraph(articleMarkdown: "His first recorded words are **“Indeed, I am the servant of Allah”** (Quran 19:30), which is the answer to everything later claimed about him. Allah gave him signs by His permission: he formed a bird from clay and breathed into it, healed the blind and the leper, and revived the dead, and the Quran attaches **by Allah's permission** to each one:")
                        ScriptureQuote(quran: "3:49")

                        ArticleParagraph(verbatim: "And he foretold the Messenger to come after him:")
                        ScriptureQuote(quran: "61:6")

                        ArticleTimelineCard([
                            ArticleMoment("His creation", "Created without a father", "The Quran compares it to the creation of Ādam, who had neither father nor mother."),
                            ArticleMoment("His birth", "Maryam bore him alone under a palm tree", "She had withdrawn to a remote place."),
                            ArticleMoment("In the cradle", "He spoke as an infant", "Her people had accused her. His first recorded words are **“Indeed, I am the servant of Allah”** (Quran 19:30)."),
                            ArticleMoment("His signs", "A bird from clay, healing, reviving the dead", "He healed the blind and the leper. The Quran attaches **by Allah's permission** to each one."),
                            ArticleMoment("His foretelling", "He foretold the Messenger to come after him"),
                        ], title: "His birth and his signs")
                    }

                    Section(header: ArticleHeader("HE WAS NOT CRUCIFIED")) {
                        ArticleParagraph(verbatim: "The Quran states directly that he was neither killed nor crucified, and that Allah raised him to Himself:")
                        ScriptureQuote(quran: "4:157-158")

                        ArticleParagraph(verbatim: "He will return before the Day of Judgement, break the cross, and rule by the Sharīʿah of Muḥammad (peace and blessings be upon them both). The Prophet (peace and blessings be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:3448", cite: "Ṣaḥīḥ al-Bukhārī 3448", english: 4...46)

                        ArticleChainDiagram([
                            ArticleChainLink("Neither killed nor crucified", "the Quran states it directly"),
                            ArticleChainLink("Raised", "Allah raised him to Himself"),
                            ArticleChainLink("He will return", "before the Day of Judgement"),
                            ArticleChainLink("He will break the cross", "and rule by the Sharīʿah of Muḥammad ﷺ"),
                        ], caption: "What happened to ʿĪsā, and what is to come")
                    }

                    Section(header: ArticleHeader("WHAT MUSLIMS DO NOT BELIEVE")) {
                        ArticleParagraph(articleMarkdown: "Loving and honouring ʿĪsā is part of Islam. Claiming he is Allah, or the son of Allah, or one of three, is **shirk**, and the Quran answers it explicitly:")
                        ScriptureQuote(quran: "4:171")

                        ArticleVersus(ArticleVersus.Side("What Muslims reject", caption: "That he is Allah, or the son of Allah, or one of three. To claim it is **shirk**."),
                                      ArticleVersus.Side("What Muslims hold", caption: "He is a servant of Allah, not His son. Loving and honouring him is part of Islam."), quranic: false, correct: .right)

                        ArticleParagraph(verbatim: "And Allah will ask him on the Day of Judgement, and his answer clears him of all of it:")
                        ScriptureQuote(quran: "5:116")

                        ArticleParagraph(verbatim: "The Prophet (peace and blessings be upon him) forbade his own followers the excess the Christians committed over ʿĪsā:")
                        ScriptureQuote(hadith: "bukhari:3445", cite: "Ṣaḥīḥ al-Bukhārī 3445", english: 6...35)
                        #if os(iOS)
                        ArticleFigureCard("isaMiddle")
                        #endif
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **Every miracle was by Allah's permission.** The Quran repeats the phrase each time. The one who performs a sign is not the one who owns it.")

                        ArticleStep("2. **Love without exaggeration.** A Muslim who denies ʿĪsā is not a Muslim, and a Muslim who deifies him is not either. The Sunnah is the middle.")

                        ArticleStep("3. **He called to the same thing every prophet called to.** Worship Allah, my Lord and your Lord. That sentence is in his mouth in the Quran twice.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("OVERVIEW")) {
                        ArticleParagraph(articleMarkdown: "**ʿĪsā ibn Maryam (عِيسَى ابنُ مَريَم)**, Jesus son of Mary, is one of the five messengers of firm resolve. He is named 25 times in the Quran, given the **Injīl (إِنجِيل)**, the Gospel, and is called the **Masīḥ (مَسِيح)**, the Messiah. His mother Maryam is the only woman named in the Quran, and a sūrah carries her name.")
                    }

                    Section(header: ArticleHeader("HIS BIRTH AND SIGNS")) {
                        ArticleParagraph(verbatim: "He was created without a father, and the Quran compares that creation to Ādam's, who had neither father nor mother:")
                        ScriptureQuote(quran: "3:59")

                        ArticleParagraph(verbatim: "Maryam bore him alone under a palm tree, and when her people accused her, he spoke from the cradle and declared that he was the servant of Allah. Allah gave him signs by His permission: he healed the blind and the leper and revived the dead.")
                    }

                    Section(header: ArticleHeader("HE WAS NOT CRUCIFIED")) {
                        ArticleParagraph(verbatim: "The Quran states directly that he was neither killed nor crucified, and that Allah raised him to Himself:")
                        ScriptureQuote(quran: "4:157-158")

                        ArticleParagraph(verbatim: "He will return before the Day of Judgement, break the cross, and rule by the Sharīʿah of Muḥammad (peace and blessings be upon them both). The Prophet (peace and blessings be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:3448", cite: "Ṣaḥīḥ al-Bukhārī 3448", english: 4...46)

                        ArticleChainDiagram([
                            ArticleChainLink("Neither killed nor crucified", "the Quran states it directly"),
                            ArticleChainLink("Raised", "Allah raised him to Himself"),
                            ArticleChainLink("He will return", "before the Day of Judgement"),
                            ArticleChainLink("He will break the cross", "and rule by the Sharīʿah of Muḥammad ﷺ"),
                        ], caption: "What happened to ʿĪsā, and what is to come")
                    }

                    Section(header: ArticleHeader("WHAT MUSLIMS DO NOT BELIEVE")) {
                        ArticleParagraph(articleMarkdown: "Loving and honouring ʿĪsā is part of Islam. Claiming he is Allah, or the son of Allah, or one of three, is **shirk**.")

                        ArticleVersus(ArticleVersus.Side("What Muslims reject", caption: "That he is Allah, or the son of Allah, or one of three. To claim it is **shirk**."),
                                      ArticleVersus.Side("What Muslims hold", caption: "He is a servant of Allah, not His son. Loving and honouring him is part of Islam."), quranic: false, correct: .right)
                        #if os(iOS)
                        ArticleFigureCard("isaMiddle")
                        #endif
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Born of a virgin, speaking in the cradle, raising the dead by Allah's leave, and saying of himself only that he was the servant of Allah.")
                }

                // The other half of the bridge: his signs, in Miracles of the Prophets
                // (`ProphetSignsIndex` is the one table both directions read). This file
                // compiles for the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetIsaView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "isa")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryIsaView"))
                }

                ArticleSourcesSection(article: "ProphetIsaView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetIsaView")
        .prophetMiraclesHost()
        .navigationTitle(AppLanguage.article("ʿĪsā"))
    }
}

// MARK: - 25. Muhammad

struct ProphetMuhammadView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Muḥammad (peace and blessings be upon him) is the final Messenger, sent to all of humanity, given the Quran, and the example every Muslim follows.")
                    ArticleRootCard("muhammad")
                    #if os(iOS)
                    ArticleFigureCard("seerahYears").articleCardRow()
                    #endif
                }

                // His tags and Arabic name (`ProphetFacts`, 2026-11-24).
                ProphetFactsSection(prophet: "muhammad")

                Section(header: ArticleHeader("OVERVIEW")) {
                    ArticleParagraph(articleMarkdown: "**Muḥammad (مُحَمَّد)** is the last of the prophets and the only one sent to all people rather than to one nation. He was born in Makkah in the Year of the Elephant, around 570 CE, received revelation at forty, and died in Madinah in 11 AH. He is named 4 times in the Quran by this name.")

                    ScriptureQuote(quran: "33:40", words: 0...11)

                    ArticleTimelineCard([
                        ArticleMoment("Around 570 CE", "Born in Makkah", "In the Year of the Elephant."),
                        ArticleMoment("At forty", "Received revelation"),
                        ArticleMoment("11 AH", "Died in Madinah"),
                    ], title: "Three moments of his life")

                    ArticleParagraph(verbatim: "After him there is no prophet. Anyone claiming prophethood after him is a liar, and this is a matter of creed, not opinion.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("WHAT ALLAH SAYS OF HIM")) {
                        ArticleParagraph(verbatim: "Allah describes his character in a single verse:")
                        ScriptureQuote(quran: "68:4")

                        ArticleParagraph(verbatim: "And names the purpose he was sent for:")
                        ScriptureQuote(quran: "21:107")

                        ArticleParagraph(verbatim: "And makes him the standard to follow:")
                        ScriptureQuote(quran: "33:21")

                        ArticleParagraph(verbatim: "And states that he does not speak from himself:")
                        ScriptureQuote(quran: "53:3-4")
                    }

                    Section(header: ArticleHeader("LOVE WITHOUT EXCESS")) {
                        ArticleParagraph(verbatim: "A Muslim must love him more than his parents, his children and all people, and even more than himself (Ṣaḥīḥ al-Bukhārī 6632). The Prophet (peace and blessings be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:15", cite: "Ṣaḥīḥ al-Bukhārī 15", english: 4...22)

                        ArticleParagraph(articleMarkdown: "And that love is shown by **following him**, not by exceeding the bounds in praising him. He forbade that himself, in the clearest terms:")
                        ScriptureQuote(hadith: "bukhari:3445", cite: "Ṣaḥīḥ al-Bukhārī 3445", english: 6...35)

                        ArticleParagraph(verbatim: "So he is never called upon, never asked for help, and never sought for rescue: those belong to Allah alone. He is loved, obeyed, and sent blessings upon, and Allah commands that:")
                        ScriptureQuote(quran: "33:56")

                        ArticleVersus(ArticleVersus.Side("Not for him", caption: "He is never called upon, never asked for help, and never sought for rescue. Those belong to Allah alone."),
                                      ArticleVersus.Side("For him", caption: "He is loved, obeyed, and sent blessings upon, and Allah commands that."), quranic: false, correct: .right)
                    }

                    Section(header: ArticleHeader("LESSONS")) {
                        ArticleStep("1. **He is the seal.** Belief in his finality is part of the Shahādah. No revelation, no prophet, and no new law comes after him.")

                        ArticleStep("2. **Following is the proof of loving.** Allah tied His own love to it: say, if you love Allah, then follow me, and Allah will love you (Quran 3:31).")

                        ArticleStep("3. **Honour him as Allah honoured him, and no further.** Servant and Messenger. He chose those two words for himself, and so should we.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("WHAT ALLAH SAYS OF HIM")) {
                        ArticleParagraph(verbatim: "Allah describes his character in a single verse:")
                        ScriptureQuote(quran: "68:4")

                        ArticleParagraph(verbatim: "And names the purpose he was sent for:")
                        ScriptureQuote(quran: "21:107")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("The last Messenger, sent as a mercy to all the worlds, whose example is the way and whose finality is part of the creed.")
                }

                // The other half of the bridge: his signs, in Miracles of the Prophets
                // (`ProphetSignsIndex` is the one table both directions read). This file
                // compiles for the Watch too, where the miracles library does not exist.
                #if os(iOS)
                ProphetMiraclesLink(article: "ProphetMuhammadView")
                #endif

                // Every ayah that names him, and his full story in Stories of the Prophets (2026-11-24).
                ProphetMentionsSection(prophet: "muhammad")

                Section(header: ArticleHeader("HIS FULL STORY")) {
                    ArticleParagraph(verbatim: "Told in full, with his name, his family and the people he was sent to, in Stories of the Prophets.")
                    ArticleDoorRow(door: .article("StoryMuhammadView"))
                }

                ArticleSourcesSection(article: "ProphetMuhammadView")
            }
            .themedListRowBackground()
        }
        .englishArticle().selectableArticleList(article: "ProphetMuhammadView")
        .prophetMiraclesHost()
        .navigationTitle("Muhammad")
    }
}

extension View {
    /// Hosts the "HIS MIRACLES" door of a prophet page on its List (`ProphetMiraclesHost`, G2). The
    /// miracles library is iOS only; on the watch this is the page unchanged.
    @ViewBuilder
    func prophetMiraclesHost() -> some View {
        #if os(iOS)
        modifier(ProphetMiraclesHost())
        #else
        self
        #endif
    }
}
