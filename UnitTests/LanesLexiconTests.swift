import XCTest
@testable import iPhone

/// Lane's entries (Scripts/build_lanes_lexicon.py): the pack opens, each entry is its own root's, and the lines it
/// must carry or must not are there or not.
final class LanesLexiconTests: XCTestCase {
    private let roots = MorphologyStore.shared.everyRoot()

    private func id(_ letters: String) throws -> Int {
        try XCTUnwrap(RootMeaningStore.shared.id(ofLetters: letters), letters)
    }

    private func text(_ letters: String) throws -> String {
        let entry = try XCTUnwrap(LanesLexicon.shared.entry(ofRoot: id(letters)), letters)
        return entry.words.flatMap(\.paragraphs).map(\.text).joined(separator: "\n")
    }

    func testMostRootsHaveAnEntry() {
        XCTAssertEqual(roots.filter { LanesLexicon.shared.hasEntry(ofRoot: $0.id) }.count, 1604)
    }

    func testAnEntryIsItsOwnRoot() throws {
        for (letters, heading) in [("ر ح م", "رَاحِمٌ"), ("د ب ر", "إِدْبَارٌ"), ("ط م ع", "مَطْمَعٌ"), ("ع ر ض", "عَرْضٌ"), ("ا م ن", "إِيمَانٌ")] {
            let entry = try XCTUnwrap(LanesLexicon.shared.entry(ofRoot: id(letters)), letters)
            XCTAssertTrue(entry.words.contains { $0.heading == heading }, "\(letters): \(entry.words.map(\.heading))")
        }
        let mercy = try XCTUnwrap(LanesLexicon.shared.entry(ofRoot: id("ر ح م")))
        XCTAssertEqual(mercy.words.first?.form, "Form I")
        XCTAssertEqual(mercy.words.first?.gist, "He had mercy, or pity, or compassion, on him")
        // Its first line only points at another word; "Mekkeh" further down is a phrase made of it.
        XCTAssertEqual(mercy.words.first { $0.heading == "رُحْمٌ" }?.gist, "")
        XCTAssertTrue(mercy.touchesAttributes)
        XCTAssertEqual(try XCTUnwrap(LanesLexicon.shared.entry(ofRoot: id("ك ل ب"))).touchesAttributes, false)
    }

    func testUnfinishedRootsHaveNone() throws {
        for letters in ["ك ه ف", "و ج ل", "ي ت م"] {
            XCTAssertFalse(LanesLexicon.shared.hasEntry(ofRoot: try id(letters)), letters)
            XCTAssertNil(LanesLexicon.shared.entry(ofRoot: try id(letters)), letters)
        }
        XCTAssertFalse(LanesLexicon.shared.hasEntry(ofRoot: 0))
        XCTAssertFalse(LanesLexicon.shared.hasEntry(ofRoot: 99_999))
    }

    func testRemarksThatInsultAPeopleAreLeftOut() throws {
        XCTAssertFalse(try text("ع ذ ر").contains("most stinking"))
        XCTAssertFalse(try text("س و د").contains("stinking of mankind"))
        XCTAssertFalse(try text("ف ل ك").contains("Zenj"))
        XCTAssertFalse(try text("ب ر ر").contains("Colobi"))
    }

    func testAParagraphKeepsItsWordsAndItalics() throws {
        let paragraph = LaneWord.Paragraph(id: 0, number: "2", text: "\u{1}He came,\u{2} (S,) inf. n. مَجِىْءٌ.")
        let styled = LaneEntryView.styled(paragraph)
        XCTAssertEqual(String(styled.characters), "\u{200E}2.  He came, (S,) inf. n. مَجِىْءٌ.")
        XCTAssertFalse(try text("ج ي ا").contains("\u{2193}"))
    }
}
