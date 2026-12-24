import XCTest
@testable import iPhone

/// The made-up rows of Letter Combinations: whatever the seed, a row can be said, follows the page's own
/// rules, and writes a hamza inside a word on the seat a word would give it.
final class LetterCombinationsTests: XCTestCase {
    private let sukoon: Unicode.Scalar = "\u{06E1}", shaddah: Unicode.Scalar = "\u{0651}"
    private let vowels: Set<Unicode.Scalar> = ["\u{064E}", "\u{0650}", "\u{064F}"]
    private let hamzas: Set<Unicode.Scalar> = ["\u{0621}", "\u{0623}", "\u{0624}", "\u{0625}", "\u{0626}"]

    /// A row as its letters, each with its marks.
    private func letters(_ row: LetterCombinationRow) -> [(base: Unicode.Scalar, marks: [Unicode.Scalar])] {
        var out: [(base: Unicode.Scalar, marks: [Unicode.Scalar])] = []
        for scalar in row.arabic.unicodeScalars {
            if (0x0621...0x064A).contains(scalar.value) { out.append((scalar, [])) } else if !out.isEmpty { out[out.count - 1].marks.append(scalar) }
        }
        return out
    }

    private func everyRow(_ body: (LetterCombinationFamily, LetterCombinationRow) -> Void) {
        for family in LetterCombinations.families {
            for level in LetterCombinations.Level.allCases {
                for seed in UInt64(1)...60 {
                    LetterCombinations.rows(for: family, level: level, seed: seed).forEach { body(family, $0) }
                }
            }
        }
    }

    func testTheTwoSetsHoldEveryFamilyOnce() {
        let shape = LetterCombinations.families(.shape).map(\.id), sound = LetterCombinations.families(.sound).map(\.id)
        XCTAssertEqual(shape, ["dots", "bowl", "apart", "teeth", "oneDot", "tall", "every"])
        XCTAssertEqual(sound, ["hamzaAyn", "haaHaa", "throat", "qalqalah", "kaafTaa", "whistles", "twins"])
        XCTAssertEqual(Set(LetterCombinations.families.map(\.salt)).count, LetterCombinations.families.count)
    }

    func testEveryRowCanBeSaid() {
        everyRow { family, row in
            let letters = self.letters(row)
            XCTAssertFalse(letters[0].marks.contains(self.sukoon), "\(family.id): \(row.arabic) opens on a sukoon")
            for (one, next) in zip(letters, letters.dropFirst()) where one.marks.contains(self.sukoon) {
                XCTAssertFalse(next.marks.contains(self.sukoon), "\(family.id): \(row.arabic) has two sukoons together")
                XCTAssertFalse(next.marks.contains(self.shaddah), "\(family.id): \(row.arabic) has a shaddah after a sukoon")
                XCTAssertNotEqual(one.base, next.base, "\(family.id): \(row.arabic) writes a shaddah as two letters")
            }
            XCTAssertFalse(row.pieces.contains { $0.reading.isEmpty }, row.arabic)
            XCTAssertEqual(row.pieces.map(\.arabic).joined(), row.arabic)
        }
    }

    /// Kasrah, then dammah, then fathah, of the hamza's own vowel and the one before it; by the one before it
    /// alone at the end of a row; on the line after a sukoon there.
    func testAHamzaSitsWhereAWordWouldPutIt() {
        var inside = 0
        everyRow { _, row in
            let letters = self.letters(row)
            for index in letters.indices where self.hamzas.contains(letters[index].base) {
                let own = letters[index].marks.first(where: self.vowels.contains)
                XCTAssertFalse(letters[index].marks.contains(self.shaddah), row.arabic)
                guard index > 0 else {
                    XCTAssertEqual(letters[index].base, own == "\u{0650}" ? "\u{0625}" : "\u{0623}", row.arabic)
                    continue
                }
                inside += 1
                XCTAssertFalse(self.hamzas.contains(letters[index - 1].base), "\(row.arabic) has two hamzas together")
                let before = letters[index - 1].marks.first(where: self.vowels.contains)
                let isLast = index == letters.count - 1
                let expected: Unicode.Scalar
                if isLast, before == nil { expected = "\u{0621}" } else {
                    let beside = isLast ? [before] : [own, before]
                    expected = beside.contains("\u{0650}") ? "\u{0626}" : beside.contains("\u{064F}") ? "\u{0624}" : "\u{0623}"
                }
                XCTAssertEqual(letters[index].base, expected, row.arabic)
            }
        }
        XCTAssertGreaterThan(inside, 100)
    }

    // MARK: - Letters whose spelling misleads

    /// Every caution is about a letter of the alphabet and shows a word that has the letter in it.
    func testEveryCautionShowsAWordWithItsLetter() throws {
        XCTAssertEqual(Set(LetterCaution.letters), ["ث", "ح", "خ", "ذ", "ص", "ض", "ط", "ظ", "ع", "غ", "ق"])
        for letter in LetterCaution.letters {
            let caution = try XCTUnwrap(LetterCaution.of(letter))
            // By scalar: in the word the letter carries its marks, and the two are one Character.
            XCTAssertTrue(caution.text.unicodeScalars.contains(letter.unicodeScalars.first!), "\(letter): \(caution.text)")
            XCTAssertTrue(caution.title.hasPrefix("Not "), caution.title)
        }
    }

    /// A letter whose spelling reads true has none.
    func testAPlainLetterHasNoCaution() {
        for letter in ["ب", "ز", "س", "ه", "ك", "ل"] { XCTAssertNil(LetterCaution.of(letter), letter) }
    }
}
