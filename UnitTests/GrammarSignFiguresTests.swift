import XCTest
@testable import iPhone

/// The drawings of a word's signs: every form they show wears the sign it is filed under, the kinds take only
/// their own signs, and the mushaf's words in them are the Hafs text.
final class GrammarSignFiguresTests: XCTestCase {

    func testEachKindTakesOnlyItsOwnSigns() {
        for word in WordKindTester.words {
            let signs = Set(word.forms.keys)
            switch word.kind {
            case .noun: XCTAssertEqual(signs, Set(WordSign.nounSigns), word.arabic)
            case .verb: XCTAssertFalse(signs.isEmpty, word.arabic); XCTAssertTrue(signs.isSubset(of: WordSign.verbSigns), word.arabic)
            case .harf: XCTAssertTrue(signs.isEmpty, word.arabic)
            }
        }
        // The past takes qad and the quiet taa; the present takes qad, sa- and sawfa.
        XCTAssertEqual(Set(WordKindTester.words.first { $0.arabic == "قَالَ" }!.forms.keys), [.qad, .taa])
        XCTAssertEqual(Set(WordKindTester.words.first { $0.arabic == "يَقُولُ" }!.forms.keys), [.qad, .sa, .sawfa])
    }

    func testEveryFormMarksItsSign() {
        for word in WordKindTester.words {
            for (sign, form) in word.forms {
                XCTAssertEqual(form.filter { $0 == "[" }.count, 1, form); XCTAssertEqual(form.filter { $0 == "]" }.count, 1, form)
                XCTAssertFalse(DiagramPaint.plain(form).contains("["), "\(sign) \(form)")
            }
        }
        for sign in WordSign.verbSigns { XCTAssertEqual(VerbSignsFigure.cards(sign).count, 2, sign.rawValue) }
    }

    func testTheMushafsWordsAreTheHafsText() throws {
        let numbers = MeetingSukoonsFigure.reference.split(separator: ":").compactMap { Int($0) }
        let ayah = try XCTUnwrap(QuranData.shared.surah(numbers[0])?.ayahs.first { $0.id == numbers[1] })
        XCTAssertTrue(ayah.textHafs.contains(DiagramPaint.plain(MeetingSukoonsFigure.verse)), ayah.textHafs)
        let faatiha = try XCTUnwrap(QuranData.shared.surah(1)?.ayahs.first { $0.id == 3 })
        XCTAssertEqual(faatiha.textHafs.split(separator: " ").prefix(2).map(String.init), TwoPatternsFigure.names)
    }
}
