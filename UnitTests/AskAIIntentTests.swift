import XCTest
@testable import iPhone

/// `AskAIQuestion.analyze`: what is a follow-up (needs the previous turn) and what is a question
/// about today's prayer schedule, against the questions the 2026-11-05 review saw misrouted.
final class AskAIIntentTests: XCTestCase {
    private func q(_ text: String, topic: String? = "zina punishment", history: Bool = true) -> AskAIQuestion {
        AskAIQuestion.analyze(text, previousTopic: topic, hasHistory: history)
    }

    func testQuestionsWithTheirOwnAntecedentAreNotFollowUps() {
        for text in ["Can a man hit his wife?", "Is it haram to dye my hair?", "Is this game allowed?",
                     "Is it true that the Prophet fasted on Mondays?", "What did the Prophet say about his neighbours?"] {
            XCTAssertFalse(q(text).isFollowUp, text)
        }
    }

    /// A small-talk phrase counts only when it is all the message says. "What should I do when I
    /// feel sad?" was answered as chit-chat, with no search at all, and so was every question that
    /// happened to hold one of the phrases ("How do you pray Witr?", 2026-12-22).
    func testAQuestionHoldingASmallTalkPhraseIsStillSearched() {
        for text in ["What should I do when I feel sad?", "I feel sad", "How do you pray Witr?", "How do you pray for the dead?",
                     "Can Allah help me with my debt?", "What dua can help me sleep?", "Which verse will help me be patient?",
                     "Can you help me understand Surah Al-Mulk?", "What is this surah about?", "I'm tired of being tested",
                     "Do you pray sunnah before Maghrib?"] {
            XCTAssertTrue(q(text, topic: nil, history: false).intent.retrieves, text)
        }
        for text in ["How are you?", "How are you today?", "Do you pray?", "Are you a Muslim?", "Tell me a joke", "lol", "I'm bored"] {
            XCTAssertEqual(q(text, topic: nil, history: false).intent, .smallTalk, text)
        }
        for text in ["What can you do?", "Who are you?", "Help me", "Can you help me?", "What is this app?", "What can I ask you about Islam?",
                     "Hi, what can you do?"] {
            XCTAssertEqual(q(text, topic: nil, history: false).intent, .capabilities, text)
        }
    }

    func testRealFollowUpsStayFollowUps() {
        for text in ["why?", "and zakat?", "tell me more", "who narrated that?", "is it sahih?", "what about fasting",
                     "explain this", "who was his father?", "is that hadith authentic?"] {
            XCTAssertTrue(q(text).isFollowUp, text)
        }
    }

    /// "Why ..." with nothing but everyday words in it is still a question of its own: this one was
    /// answered with the sources of the question before it (2026-12-23).
    func testAWholeQuestionInEverydayWordsIsNotAFollowUp() {
        XCTAssertFalse(q("Why do bad things happen to good people?").isFollowUp)
        XCTAssertTrue(q("why is that?").isFollowUp)
        XCTAssertTrue(q("why did he do that to them then?").isFollowUp)
    }

    func testTheRulingOnSomethingIsARuling() {
        for text in ["What is the ruling on interest?", "ruling on music", "What is the hukm of combining prayers?"] {
            XCTAssertEqual(q(text, topic: nil, history: false).intent, .ruling, text)
        }
        XCTAssertEqual(q("What is tawhid?", topic: nil, history: false).intent, .define)
    }

    @MainActor func testADuaForTheOccasionLeadsOneThatOnlySaysItsWord() {
        let found = AskAIRetriever.duaSources(for: q("What should I say when someone dies?", topic: nil, history: false), limit: 4,
                                              hisn: HisnDuasStore.shared.loaded())
        XCTAssertFalse(found.isEmpty)
        XCTAssertFalse(found.contains { $0.reference.contains("I turn my face towards Thee") }, "\(found.map(\.reference))")
    }

    func testFiqhQuestionsAboutPrayerAreNotPrayerTimes() {
        for text in ["Can I combine prayers when traveling?", "What is the best time to pray?", "When should I pray Witr?",
                     "Can I shorten my prayers on a journey?", "I missed Fajr, what do I do?"] {
            XCTAssertNotEqual(q(text, history: false).intent, .prayerTimes, text)
        }
        XCTAssertEqual(q("Can I combine prayers when traveling?", history: false).intent, .ruling)
    }

    func testReviewGapsAreInTheLexicon() {
        XCTAssertTrue(AskAILexicon.expand(["zina"]).contains("adultery"))
        XCTAssertTrue(AskAILexicon.expand(["mahr"]).contains("dowry") || AskAILexicon.expand(["mahr"]).contains("dower"))
        XCTAssertTrue(AskAILexicon.expand(["apostasy"]).contains("riddah"))
        // 24:2 and 17:32 say "sexual intercourse" in the shipped Saheeh text, "adultery" only in Mustafa.
        XCTAssertEqual(Array(AskAILexicon.expand(["zina"]).prefix(3)), ["zina", "sexual intercourse", "adultery"])
        // One way: lawful intercourse ("Do I need ghusl after sexual intercourse?") must not search zina.
        XCTAssertFalse(AskAILexicon.expand(["sexual intercourse"]).contains("zina"))
        XCTAssertFalse(AskAILexicon.expand(["lashes"]).contains("zina"))
        XCTAssertNil(AskAILexicon.canonicalTopic(for: "sexual intercourse"))
        // A hint phrase matches whole: "show much" is not "how much".
        XCTAssertTrue(AskAILexicon.phraseHints(in: "how much is zakat").contains("amount"))
        XCTAssertFalse(AskAILexicon.phraseHints(in: "does the quran show much mercy").contains("amount"))
    }

    /// "this issue" points back the way "this verse" does; "is it the same" keeps "it" pointing back.
    func testDemonstrativesAndExpletivesTheReviewFlagged() {
        for text in ["What is the ruling on this issue?", "Is it the same for women?", "Is this practice from the Quran?"] {
            XCTAssertTrue(q(text).isFollowUp, text)
        }
        XCTAssertFalse(q("Is it haram for women to sing?").isFollowUp)
    }

    /// A clock question with a schedule word asks for the time even when "should" is in it; a
    /// fiqh word without that shape keeps the question out of the timetable.
    func testClockShapeWithAScheduleWordBeatsAFiqhWord() {
        #if HAS_ADHAN
        XCTAssertEqual(q("What time should I pray Fajr tomorrow?", history: false).intent, .prayerTimes)
        #endif
        for text in ["I missed Isha tonight, can I still pray it?", "Is it makruh to pray at sunrise?", "When should I pray Witr?"] {
            XCTAssertNotEqual(q(text, history: false).intent, .prayerTimes, text)
        }
    }

    /// Every way of asking about music reaches the key evidence (`AskAIRetriever.keyEvidence`), the
    /// ma'azif hadith first: on 2026-11-16 the search alone never found Bukhari 5590 for any of these.
    @MainActor func testMusicQuestionsReachTheKeyEvidence() {
        for text in ["musical instruments", "Is music haram?", "Is listening to music allowed in Islam?",
                     "What does Islam say about singing?"] {
            let topic = AskAILexicon.canonicalTopic(in: q(text, topic: nil, history: false).contentWords)
            XCTAssertEqual(topic, "music", text)
        }
        XCTAssertEqual(AskAIRetriever.keyEvidence["music"]?.first, .hadith(slug: "bukhari", number: 5590))
        XCTAssertNil(AskAILexicon.canonicalTopic(in: q("What does the Quran say about patience?", topic: nil, history: false).contentWords)
            .flatMap { AskAIRetriever.keyEvidence[$0] })
    }

    /// A question from an article or a search is for the whole library, and the reader's own choice is kept for
    /// Ask AI itself.
    @MainActor
    func testAVisitFromASearchKeepsTheReadersOwnChoice() {
        let chat = AskAIConversation.shared
        let before = chat.scope
        defer { chat.scope = before }
        chat.scope = .hadith
        chat.openScope(wholeLibrary: true)
        XCTAssertEqual(chat.scope, .everything)
        XCTAssertEqual(UserDefaults.standard.string(forKey: "askAIScope"), AskAIScope.hadith.rawValue)
        chat.openScope(wholeLibrary: false)
        XCTAssertEqual(chat.scope, .hadith)
        // Chosen by hand, it is remembered as before.
        chat.scope = .quran
        XCTAssertEqual(UserDefaults.standard.string(forKey: "askAIScope"), AskAIScope.quran.rawValue)
    }

    func testScheduleQuestionsArePrayerTimes() {
        #if HAS_ADHAN
        for text in ["When is Fajr?", "What time is Isha tonight?", "How long until Maghrib?", "Is it Asr yet?",
                     "What are today's prayer times?", "fajr", "next prayer"] {
            XCTAssertEqual(q(text, history: false).intent, .prayerTimes, text)
        }
        #endif
    }
}

