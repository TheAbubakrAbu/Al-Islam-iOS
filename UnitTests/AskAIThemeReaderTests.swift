import XCTest
@testable import iPhone

/// Which questions are about a theme as a whole (AskAIThemeReader.swift). No model and no view: the
/// questions are read as the app reads them, against the shipped Atlas.
final class AskAIThemeReaderTests: XCTestCase {
    private func theme(_ text: String, scope: AskAIScope = .everything, history: Bool = false) -> String? {
        let question = AskAIQuestion.analyze(text, previousTopic: history ? "patience" : nil, hasHistory: history)
        return AskAIThemeReader.wholeTheme(of: question, resolution: ThemeAtlas.shared.resolve(text), scope: scope)
            .flatMap { ThemeAtlas.shared.shelf($0)?.key }
    }

    func testABroadQuestionIsAboutItsTheme() {
        for (question, key) in [
            ("What does Islam say about mercy?", "mercy"),
            ("What does the Quran say about patience?", "patience"),
            ("Tell me about gratitude in Islam", "gratitude"),
            ("What does Islam say about envy?", "envy"),
            ("What does Islam teach about humility?", "humility"),
        ] {
            XCTAssertEqual(theme(question), key, question)
        }
    }

    /// A person, a prophet or a battle asked for by name is that theme from its opening.
    func testAStoryAskedForByNameIsAboutItsTheme() {
        for (question, key) in [
            ("Who was Khadijah?", "khadijah"), ("Tell me the story of Yusuf", "yusuf"), ("tell me about the battle of uhud", "battle-of-uhud"),
            ("The story of Nuh", "nuh-and-the-flood"), ("Who was Umar ibn al-Khattab?", "umar"), ("What happened at Hudaybiyah?", "hudaybiyah"),
            ("Story of Maryam", "maryam"), ("battle of badr", "battle-of-badr"), ("Who was Aisha?", "aishah"),
        ] {
            XCTAssertEqual(theme(question), key, question)
        }
        for question in ["Who was the first king of England?", "How did Khadijah meet the Prophet?", "Who was Salahuddin?"] {
            XCTAssertNil(theme(question), question)
        }
    }

    /// A question that wants a yes, a no, a step or a word to the person asking is not about a whole
    /// theme.
    func testAQuestionThatWantsAnAnswerIsNotAboutAWholeTheme() {
        for question in [
            "Can women go to the mosque?", "Do I have to take a bath on Friday?", "Is music haram?", "Am I allowed to lie to my wife?",
            "I feel far from Allah lately", "How should I treat my mom and dad?", "I did something really bad, will Allah forgive me?",
            "How do I pray Witr?", "Which hadith mentions the woman and the cat?", "Explain 2:255", "hello", "What is the best way to do it?",
        ] {
            XCTAssertNil(theme(question), question)
        }
        // A question that leans on the one before it stays inside the conversation.
        XCTAssertNil(theme("and patience?", history: true))
    }

    /// Someone who may be in distress is spoken to: a theme marked to stand alone is never laid out
    /// from its opening because its name was said.
    func testAThemeOfDistressIsNeverLaidOutWhole() {
        for question in ["I feel like giving up on everything", "What does Islam say about suicide?", "What does Islam say about domestic violence?"] {
            let resolution = ThemeAtlas.shared.resolve(question)
            guard let first = resolution.matches.first, ThemeAtlas.shared.shelf(first.shelf)?.standsAlone == true else { continue }
            XCTAssertNil(theme(question), question)
        }
    }

    func testOnlyTheLibrariesAThemeIsMadeOf() {
        XCTAssertEqual(theme("What does Islam say about mercy?", scope: .hadith), "mercy")
        XCTAssertNil(theme("What does Islam say about mercy?", scope: .articles))
        XCTAssertNil(theme("What does Islam say about mercy?", scope: .duas))
    }
}
