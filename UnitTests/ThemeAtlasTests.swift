import XCTest
@testable import iPhone

/// The Theme Atlas (ThemeAtlas.swift): the pack loads, the app's resolver answers the pack's check
/// questions exactly as the builder's reference does (Scripts/askai_atlas.py), and a few questions
/// open the shelves a reader would expect.
final class ThemeAtlasTests: XCTestCase {
    private let atlas = ThemeAtlas.shared

    func testThePackLoads() {
        XCTAssertTrue(atlas.isAvailable, "ThemeAtlas.json.xz is missing from the bundle or unreadable")
        XCTAssertGreaterThan(atlas.shelfCount, 15_000)
    }

    /// The pack carries the builder's own answers to some forty questions. The Swift resolver must
    /// give the same terms, the same shelves in the same order, and the same first passages: the
    /// offline scores are only the app's scores while this holds.
    func testTheResolverAnswersAsTheBuilderDoes() {
        let problems = atlas.selfCheck()
        XCTAssertTrue(problems.isEmpty, "\n" + problems.prefix(12).joined(separator: "\n"))
    }

    func testAPlainSubjectOpensItsShelves() {
        let resolution = atlas.resolve("Can I combine prayers when traveling?")
        XCTAssertTrue(resolution.isConfident)
        let titles = resolution.matches.prefix(3).map { atlas.title(of: $0.shelf).lowercased() }
        XCTAssertFalse(titles.isEmpty)
        XCTAssertTrue(titles.allSatisfy { $0.contains("combin") }, "\(titles)")
        // No verse speaks of combining; the narrations come from the chapters on it.
        let found = atlas.candidates(for: resolution, verses: 8, narrations: 8)
        XCTAssertGreaterThanOrEqual(found.narrations.count, 4)
    }

    /// A question that is one plain name opens the theme the name belongs to, however it is asked.
    /// "women" once opened Lowering the gaze, "forgiveness" Despair and "wills" the People of the Cave.
    func testAPlainNameOpensItsOwnTheme() {
        let expected: [(String, String)] = [
            ("What does Islam say about women?", "women-in-islam"), ("Tell me about women in Islam", "women-in-islam"),
            ("what does the quran say about Jesus", "isa-jesus"), ("Who was Jesus?", "isa-jesus"), ("Who is Allah?", "oneness-of-allah"),
            ("Who is God in Islam?", "oneness-of-allah"), ("Tell me about the Prophet", "prophet-muhammad"), ("What is Islam?", "islam-and-its-pillars"),
            ("What is sin?", "sins-and-their-effects"), ("What does Islam say about forgiveness?", "seeking-forgiveness"),
            ("What does Islam say about wills?", "inheritance"), ("What does the Qur\u{2019}an say about Aaron?", "musa-and-pharaoh"),
            ("What does the Quran and Sunnah say about mothers?", "kindness-to-parents"), ("Tell me the story of Prophet Y\u{16B}suf", "yusuf"),
            ("Tell me about the life of Umar", "umar"), ("Who was Fatimah?", "family-of-the-prophet"), ("Why are we here?", "purpose-of-life"),
            ("What does Islam say about women's rights?", "women-in-islam"), ("Explain the Quran", "quran-word-of-allah"),
        ]
        for (question, key) in expected {
            let resolution = atlas.resolve(question)
            XCTAssertTrue(resolution.isConfident, question)
            XCTAssertEqual(resolution.matches.first.flatMap { atlas.shelf($0.shelf)?.key }, key, question)
        }
        // A longer question is about more than the name in it.
        for question in ["Can women go to the mosque?", "Is Jesus God?", "What did Umar say about the plague?", "What is the ruling on women driving?"] {
            XCTAssertNil(atlas.plainShelf(for: question), question)
        }
        XCTAssertGreaterThan(atlas.plainNames.count, 300)
        for (name, shelf) in atlas.plainNames {
            let question = "What does Islam say about \(name)?"
            XCTAssertEqual(atlas.resolve(question).matches.first?.shelf, shelf, question)
        }
    }

    func testAQuestionWithNoSubjectStaysQuiet() {
        for question in ["ok", "the", "", "How do I change the reciter?", "What is the best way to do it?", "Tell me something good"] {
            XCTAssertFalse(atlas.resolve(question).isConfident, question)
        }
    }

    /// "thanks" is one word of the Gratitude theme's names and "hello" of the greeting theme's, so
    /// the Atlas would open them. A courtesy never gets that far: the app answers it without a search.
    func testACourtesyIsAnsweredWithoutASearch() {
        for courtesy in ["thanks", "thank you", "ok thanks", "hello", "salam"] {
            let question = AskAIQuestion.analyze(courtesy, previousTopic: nil, hasHistory: false)
            XCTAssertFalse(question.intent.retrieves, courtesy)
        }
        XCTAssertTrue(AskAIQuestion.analyze("How do I give thanks to Allah?", previousTopic: nil, hasHistory: false).intent.retrieves)
    }

    /// An everyday word reaches the shelf filed under the library's word for it.
    func testAnEverydayWordFindsItsShelf() {
        let resolution = atlas.resolve("What happens after we die?")
        XCTAssertTrue(resolution.isConfident)
        XCTAssertTrue(resolution.matches.prefix(3).contains { atlas.title(of: $0.shelf).lowercased().contains("death") })
    }

    func testANarrationIsToldOnce() {
        let resolution = atlas.resolve("What does Islam say about mercy?")
        let found = atlas.candidates(for: resolution, verses: 12, narrations: 12)
        XCTAssertEqual(Set(found.narrations.map(\.passage)).count, found.narrations.count)
        XCTAssertEqual(Set(found.verses.map(\.passage)).count, found.verses.count)
    }

    /// "Can women go to the mosque?" is answered by one section of the theme of mosques: chosen, its
    /// passages come first, and the theme's others follow.
    func testTheSectionsChosenLeadTheTheme() throws {
        let shelf = try XCTUnwrap(atlas.authoredShelf(key: "mosques"))
        let theme = try XCTUnwrap(atlas.shelf(shelf))
        let women = try XCTUnwrap(theme.facets.firstIndex { $0.label == "Women going to the mosque" })
        var resolution = atlas.resolution(opening: shelf)
        let before = atlas.candidates(for: resolution, verses: 8, narrations: 8)
        resolution.lead = ThemeAtlas.Lead(shelf: shelf, facets: [women])
        let after = atlas.candidates(for: resolution, verses: 8, narrations: 8)
        let chosen = theme.facets[women].members.map { theme.members[$0].passage }
        XCTAssertEqual(Array(after.narrations.prefix(chosen.count).map(\.passage)), chosen)
        XCTAssertNotEqual(Array(before.narrations.prefix(chosen.count).map(\.passage)), chosen)
        XCTAssertEqual(after.narrations.count, before.narrations.count, "the theme's other passages stay behind them")
        XCTAssertEqual(after.verses.map(\.passage), before.verses.map(\.passage), "and keep their own order")
    }

    func testASectionThatIsNotThereChangesNothing() throws {
        let shelf = try XCTUnwrap(atlas.authoredShelf(key: "mosques"))
        var resolution = atlas.resolution(opening: shelf)
        let before = atlas.candidates(for: resolution)
        resolution.lead = ThemeAtlas.Lead(shelf: shelf, facets: [99])
        XCTAssertEqual(atlas.candidates(for: resolution).narrations.map(\.passage), before.narrations.map(\.passage))
    }

    /// The app writes "du\u{02BF}\u{0101}\u{02BE}" and "Ka\u{02BF}bah": one word each, the same word as the plain one,
    /// and the ways people type them open the same subject.
    func testTheAppsOwnSpellingIsReadLikeAnyOther() {
        XCTAssertEqual(AskAIWords.words("du\u{02BF}\u{0101}\u{02BE} at the Ka\u{02BF}bah"), ["dua", "at", "the", "kabah"])
        let atlas = ThemeAtlas.shared
        func opened(_ question: String) -> String? {
            let resolution = atlas.resolve(question)
            guard resolution.isConfident, let first = resolution.matches.first else { return nil }
            return atlas.shelf(first.shelf)?.key
        }
        for (question, key) in [("What is the virtue of the Ka\u{02BF}bah?", "kaaba-and-makkah"), ("What is istisqaa?", "rain-prayer"),
                                ("Who was Moosa?", "musa-and-pharaoh"), ("What does the Quran say about charity?", "charity")] {
            XCTAssertEqual(opened(question), key, question)
        }
        XCTAssertNotEqual(opened("loot"), "people-of-lut")
    }
}
