import XCTest
@testable import iPhone

/// The Arabic Alphabet screen's search finds its SECTIONS, not only its letters (Abu, 2026-11-08: "I'll
/// say hamzatul wasl and only the letter will show up not the section").
final class ArabicTopicSearchTests: XCTestCase {

    private func ids(_ query: String) -> [String] {
        ArabicTopicCatalog.matching(query).map(\.id)
    }

    func testEveryRowOfTheScreenIsATopic() {
        let all = ArabicTopicCatalog.all.map(\.id)
        for expected in ["families", "soundAlikes", "readingTest", "tashkeel", "defaultTashkeel", "endings",
                         "baaHaa", "laamAlif", "maqsurahYaa", "vowelLetters", "vowelPractice",
                         "wasl", "waslStart", "waslTanween", "waslReadOn",
                         "pronouns", "noun", "verb", "harf", "numbers", "signs", "nonArabicLetters", "quiz"] {
            XCTAssertTrue(all.contains(expected), expected)
        }
        for tier in ReadingTier.all {
            XCTAssertTrue(all.contains("tier:" + tier.id), tier.id)
        }
        XCTAssertEqual(Set(all).count, all.count, "topic ids are unique")
    }

    func testHamzatulWaslFindsThePageAndItsDrillsPageFirst() {
        for query in ["hamzatul wasl", "Hamzatul WaSl", "hamzat al-wasl", "hamzat al wasl", "wasl", "همزة الوصل", "connecting hamza"] {
            let found = ids(query)
            XCTAssertEqual(found.first, "wasl", query)
            for drill in ["waslStart", "waslTanween", "waslReadOn"] {
                XCTAssertTrue(found.contains(drill), "\(query) should find \(drill): \(found)")
            }
        }
        // The Reading Test's own tier for it answers too.
        XCTAssertTrue(ids("hamzat al-wasl").contains("tier:wasl"))
    }

    func testTanweenFindsTheDrillTheTierAndTheTashkeelTable() {
        let found = ids("tanween")
        XCTAssertTrue(found.contains("waslTanween"), "\(found)")
        XCTAssertTrue(found.contains("tier:tanween"), "\(found)")
        XCTAssertTrue(found.contains("tashkeel"), "\(found)")
        // The one NAMED Tanween leads the ones that mention it.
        XCTAssertTrue(found.prefix(2).contains("tier:tanween"), "\(found)")
    }

    func testEveryTypedWordMustHit() {
        XCTAssertEqual(ids("tanween wasl").first, "waslTanween")
        XCTAssertFalse(ids("tanween wasl").contains("tier:tanween"), "the tier says nothing about wasl")
        XCTAssertTrue(ids("laam alif").contains("laamAlif"))
        XCTAssertFalse(ids("laam alif").contains("baaHaa"))
    }

    func testNumbersAndSignsAreFound() {
        XCTAssertTrue(ids("numbers").contains("numbers"))
        XCTAssertTrue(ids("digits").contains("numbers"))
        XCTAssertTrue(ids("waqf").contains("signs"))
        XCTAssertTrue(ids("mandatory stop").contains("signs"), "a sign's own name finds the page")
    }

    /// The alphabet's shelves (2026-11-30): every page the screen opens is a tile on exactly one shelf,
    /// except the practice, the grammar and Quran Words, which are Islam resources of their own now.
    func testEveryScreenTopicIsOnOneShelf() {
        let shelved = ArabicTopicCatalog.shelves.flatMap(\.topics).map(\.id)
        XCTAssertEqual(Set(shelved).count, shelved.count, "no tile on two shelves")
        for expected in ["families", "soundAlikes", "vowelLetters", "tashkeel", "defaultTashkeel", "wasl",
                         "baaHaa", "laamAlif", "maqsurahYaa", "numbers", "signs", "nonArabicLetters"] {
            XCTAssertTrue(shelved.contains(expected), expected)
        }
        for moved in ["basics", "pronouns", "noun", "verb", "harf", "quranWords",
                      "readingTest", "vowelPractice", "waslStart", "waslTanween", "waslReadOn", "tongueTwisters"] {
            XCTAssertFalse(shelved.contains(moved), "\(moved) is its own resource now")
        }
        // The course (2026-12-12): its lessons in order, What Grammar Is first, every lesson once.
        XCTAssertEqual(ArabicTopicCatalog.grammarShelf.map(\.id), ArabicGrammarTopic.allCases.map(\.rawValue))
        XCTAssertEqual(ArabicTopicCatalog.grammarShelf.prefix(2).map(\.id), ["overview", "wordKinds"])
    }

    /// Arabic Practice (2026-12-01, "Arabic alphabet practice should be its own Islamic resource"): the
    /// test, the drills, then the tongue twisters, and the non-Arabic letters a tile beside the numbers
    /// and signs ("For numbers and signs also put non Arabic letters").
    func testPracticeIsItsOwnResourceAndNonArabicLettersSitWithNumbers() {
        XCTAssertEqual(ArabicTopicCatalog.practiceTopics.map(\.id),
                       ["readingTest", "vowelPractice", "waslStart", "waslTanween", "waslReadOn", "tongueTwisters"])
        XCTAssertEqual(ArabicTopicCatalog.drills.map(\.id), ["vowelPractice", "waslStart", "waslTanween", "waslReadOn"])
        let numbersShelf = ArabicTopicCatalog.shelves.first { $0.section == .numbers }
        XCTAssertEqual(numbersShelf?.topics.map(\.id), ["numbers", "signs", "nonArabicLetters"])
        XCTAssertNil(ArabicTopicCatalog.shelves.first { $0.section == .practice }, "no practice shelf left on the alphabet")
        // A search on the alphabet still finds the practice it gave away, and the new tile.
        XCTAssertEqual(ids("reading test").first, "readingTest")
        XCTAssertTrue(ids("persian").contains("nonArabicLetters"))
        XCTAssertTrue(ids("non-arabic letters").contains("nonArabicLetters"))
    }

    /// Letter Combinations lives inside Tongue Twisters (2026-12-13): no drill tile, still found by name.
    func testLetterCombinationsIsFoundButHasNoTile() {
        XCTAssertFalse(ArabicTopicCatalog.drills.contains { $0.id == "letterCombinations" })
        XCTAssertFalse(ArabicTopicCatalog.practiceTopics.contains { $0.id == "letterCombinations" })
        XCTAssertEqual(ids("letter combinations").first, "letterCombinations")
        XCTAssertEqual(ids("huruf kombinasi").first, "letterCombinations")
    }

    func testShortQueriesAnswerNothingUntilThreeLetters() {
        XCTAssertEqual(ids("b"), [])
        XCTAssertEqual(ids("ba"), [])
        XCTAssertEqual(ids("  "), [])
        XCTAssertFalse(ids("baa").isEmpty)
        // Two Arabic letters are already a word.
        XCTAssertTrue(ids("لا").contains("laamAlif"))
    }

    func testLatinAccentsAreFolded() {
        XCTAssertEqual(ids("hamzatul waṣl").first, "wasl")
        XCTAssertEqual(ids("tashkīl").first, "tashkeel")
    }

    func testGrammarAndVowelLetters() {
        XCTAssertEqual(ids("pronouns").first, "pronouns")
        XCTAssertTrue(ids("iraab").contains("noun"))
        XCTAssertTrue(ids("i'raab").contains("endings"))
        XCTAssertEqual(ids("vowel letters").first, "vowelLetters")
        XCTAssertTrue(ids("vowel or consonant").contains("vowelPractice"))
        XCTAssertEqual(ids("maqsurah").first, "maqsurahYaa")
    }

    func testTheOrderOfTiesIsTheScreensOrder() {
        // "drill" is a keyword of exactly these six, none of which is named for it, so they tie and
        // come back in the order the screen shows them: the vowel practice, the three wasl drills,
        // the tongue twisters (2026-11-17), then Letter Combinations inside them (2026-12-13).
        XCTAssertEqual(ids("drill"), ["vowelPractice", "waslStart", "waslTanween", "waslReadOn", "tongueTwisters",
                                      "letterCombinations"])
    }
}
