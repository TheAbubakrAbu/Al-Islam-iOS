import XCTest
@testable import iPhone

/// The broad answer's plan (AskAIThemeReader.swift): which questions open a whole theme, and which
/// of its passages the answer shows. No model and no view: the questions are read as the app reads
/// them, against the shipped Atlas.
final class AskAIThemeReaderTests: XCTestCase {
    private func reading(_ text: String, scope: AskAIScope = .everything, history: Bool = false) -> AskAIThemeReader.Reading? {
        let question = AskAIQuestion.analyze(text, previousTopic: history ? "patience" : nil, hasHistory: history)
        return AskAIThemeReader.reading(of: question, resolution: ThemeAtlas.shared.resolve(text), scope: scope)
    }

    func testABroadQuestionOpensItsTheme() throws {
        let cases: [(String, String)] = [
            ("What does Islam say about mercy?", "mercy"),
            ("What does the Quran say about patience?", "patience"),
            ("Tell me about gratitude in Islam", "gratitude"),
            ("What does Islam say about envy?", "envy"),
            ("What does Islam teach about humility?", "humility"),
        ]
        for (question, key) in cases {
            let found = try XCTUnwrap(reading(question), question)
            XCTAssertEqual(found.key, key, question)
            XCTAssertFalse(found.title.isEmpty)
            XCTAssertGreaterThanOrEqual(found.sections.count, 2, question)
            XCTAssertLessThanOrEqual(found.opening.count, AskAIThemeReader.sectionsAtOnce)
            for section in found.sections {
                XCTAssertFalse(section.label.isEmpty)
                XCTAssertFalse(section.passages.isEmpty)
            }
        }
    }

    /// A question that wants a yes, a no, a step or a word to the person asking is answered, not
    /// laid out as a subject.
    func testAQuestionThatWantsAnAnswerIsNotLaidOutAsASubject() {
        for question in [
            "Can women go to the mosque?", "Do I have to take a bath on Friday?", "Is music haram?", "Am I allowed to lie to my wife?",
            "I feel far from Allah lately", "How should I treat my mom and dad?", "I did something really bad, will Allah forgive me?",
            "How do I pray Witr?", "Which hadith mentions the woman and the cat?", "Explain 2:255", "hello", "What is the best way to do it?",
        ] {
            XCTAssertNil(reading(question), question)
        }
        // A question that leans on the one before it stays inside the conversation.
        XCTAssertNil(reading("and patience?", history: true))
    }

    /// Someone who may be in distress is spoken to: a theme marked to stand alone is never a table.
    func testAThemeOfDistressIsNeverLaidOut() {
        for question in ["I feel like giving up on everything", "What does Islam say about suicide?", "What does Islam say about domestic violence?"] {
            let resolution = ThemeAtlas.shared.resolve(question)
            guard let first = resolution.matches.first, ThemeAtlas.shared.shelf(first.shelf)?.standsAlone == true else { continue }
            XCTAssertNil(reading(question), question)
        }
    }

    func testTheReaderGetsTheBookTheyAskedFor() throws {
        func kinds(_ found: AskAIThemeReader.Reading) -> (verses: Int, narrations: Int) {
            let all = found.sections.flatMap(\.passages)
            let verses = all.filter { if case .verse = $0.passage { return true } else { return false } }.count
            return (verses, all.count - verses)
        }
        let quran = kinds(try XCTUnwrap(reading("What does the Quran say about patience?")))
        XCTAssertGreaterThan(quran.verses, 0); XCTAssertEqual(quran.narrations, 0)
        let hadith = kinds(try XCTUnwrap(reading("What did the Prophet say about kindness to parents?")))
        XCTAssertGreaterThan(hadith.narrations, 0); XCTAssertEqual(hadith.verses, 0)
        let both = kinds(try XCTUnwrap(reading("What does Islam say about mercy?")))
        XCTAssertGreaterThan(both.verses, 0); XCTAssertGreaterThan(both.narrations, 0)
        // The library chosen above the composer wins over the question's own words.
        let chosen = kinds(try XCTUnwrap(reading("What does Islam say about mercy?", scope: .hadith)))
        XCTAssertEqual(chosen.verses, 0)
        XCTAssertNil(reading("What does Islam say about mercy?", scope: .articles))
        XCTAssertNil(reading("What does Islam say about mercy?", scope: .duas))
    }

    func testNoPassageIsShownTwice() throws {
        for question in ["What does Islam say about mercy?", "What does the Quran say about patience?", "What does Islam say about death?"] {
            let all = try XCTUnwrap(reading(question), question).sections.flatMap(\.passages).map(\.passage)
            XCTAssertEqual(Set(all).count, all.count, question)
        }
    }

    /// The count line's figures: never fewer in the library than the answer shows.
    func testTheCountsHoldWhatIsShown() throws {
        let found = try XCTUnwrap(reading("What does Islam say about mercy?"))
        XCTAssertGreaterThan(found.totalVerses, 50)
        XCTAssertGreaterThan(found.totalNarrations, 10)
        let opened = found.opening.flatMap { $0.passages.prefix(AskAIThemeReader.passagesPerSection) }
        XCTAssertGreaterThanOrEqual(opened.count, 6)
    }
}
