import XCTest
@testable import iPhone

/// The Grammar in Numbers page (2026-12-09): its figures come from Scripts/count_quran_grammar.py and
/// must add up to one another, so a hand edit to one table that forgets the rest fails here.
final class GrammarNumbersTests: XCTestCase {
    private typealias Counts = QuranGrammarCounts

    func testThePartsAddUpToTheirWholes() {
        XCTAssertEqual(Counts.verbTotal, 19353, "every verb in the corpus")
        XCTAssertEqual(Counts.moods.raf + Counts.moods.naSb + Counts.moods.jazm, Counts.verbs.present,
                       "every present verb has one mood")
        XCTAssertEqual(Counts.forms.reduce(0) { $0 + $1.count }, Counts.verbTotal, "every verb has one form")
        XCTAssertEqual(Counts.maaTotal, 2565, "maa's lemma count (quran-word-statistics)")
    }

    /// The reel's own figures, which the corpus reproduces; Form I differs only by the 14 verbs of
    /// four-letter roots the corpus files under it.
    func testTheReelsFigures() {
        XCTAssertEqual(Counts.nouns.jarr, 12570)
        XCTAssertEqual(Counts.nouns.naSb, 9616)
        XCTAssertEqual(Counts.nouns.raf, 8791)
        XCTAssertEqual(Counts.verbs.past, 9151)
        XCTAssertEqual(Counts.verbs.command, 1872)
        XCTAssertEqual(Counts.formNine, 5, "ibyaDDa and iswadda: 3:106 (three), 3:107, 12:84")
        XCTAssertEqual(Counts.percent(Counts.formOne, of: Counts.verbTotal), Counts.percent(12323, of: 19353))
    }

    func testTheNumbersPageIsAGrammarPage() {
        XCTAssertEqual(ArabicGrammarTopic.inNumbers.chapter, .quran)
        XCTAssertEqual(ArabicGrammarTopic(linkKey: "in-numbers"), .inNumbers)
    }
}
