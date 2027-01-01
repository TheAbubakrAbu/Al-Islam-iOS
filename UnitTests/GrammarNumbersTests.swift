import XCTest
@testable import iPhone

/// The Grammar Stats page (2026-12-09): its figures come from Scripts/count_quran_grammar.py and
/// must add up to one another, so a hand edit to one table that forgets the rest fails here.
final class GrammarNumbersTests: XCTestCase {
    private typealias Counts = QuranGrammarCounts

    func testThePartsAddUpToTheirWholes() {
        XCTAssertEqual(Counts.verbTotal, 19354, "every verb in the corpus, and wa-aqnā (53:48), which it reads as a noun")
        XCTAssertEqual(Counts.moods.raf + Counts.moods.naSb + Counts.moods.jazm, Counts.verbs.present,
                       "every present verb has one mood")
        XCTAssertEqual(Counts.forms.reduce(0) { $0 + $1.count }, Counts.verbTotal, "every verb has one form")
        XCTAssertEqual(Counts.maaTotal, 2565, "maa's lemma count (quran-word-statistics)")
    }

    /// The corpus's figures after its 1,026 wrong cases, moods and tenses are put right
    /// (Scripts/word_grammar_corrections.tsv). Before that they were the reel's own: 12,570, 9,616 and 8,791
    /// nouns, 9,151 past verbs and 1,872 commands. Form I differs from the reel's by the 14 verbs of
    /// four-letter roots the corpus files under it.
    func testTheCorrectedFigures() {
        XCTAssertEqual(Counts.nouns.jarr, 12424)
        XCTAssertEqual(Counts.nouns.naSb, 10076)
        XCTAssertEqual(Counts.nouns.raf, 8476)
        XCTAssertEqual(Counts.nounTotal, 30976, "one fewer than the corpus: 53:48 is a verb")
        XCTAssertEqual(Counts.verbs.past, 9160)
        XCTAssertEqual(Counts.verbs.command, 1870)
        XCTAssertEqual(Counts.formNine, 5, "ibyaDDa and iswadda: 3:106 (three), 3:107, 12:84")
        XCTAssertEqual(Counts.percent(Counts.formOne, of: Counts.verbTotal), Counts.percent(12323, of: 19354))
    }

    func testTheNumbersPageIsAGrammarPage() {
        XCTAssertEqual(ArabicGrammarTopic.inNumbers.chapter, .quran)
        XCTAssertEqual(ArabicGrammarTopic(linkKey: "in-numbers"), .inNumbers)
    }
}
