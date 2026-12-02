import XCTest
@testable import iPhone

/// The Arabic alphabet's Heavy or Light grouping (2026-11-30): the seven heavy letters in two halves,
/// and no family named like the grouping itself.
final class LetterWeightFamiliesTests: XCTestCase {
    func testHeavyHalvesAreTheSevenHeavyLetters() {
        let heaviest = Set(LetterTraits.heaviest.letters)
        let raised = Set(LetterTraits.heavyRaised.letters)
        XCTAssertEqual(heaviest, ["ص", "ض", "ط", "ظ"], "the four that clamp")
        XCTAssertEqual(raised, ["خ", "غ", "ق"], "the three that only raise the tongue")
        XCTAssertTrue(heaviest.isDisjoint(with: raised))
        XCTAssertEqual(heaviest.union(raised), Set(LetterTraits.heavy.letters))
        XCTAssertEqual(heaviest, Set(LetterTraits.itbaq.letters))
    }

    func testEveryLetterHasOneWeight() {
        let families = LetterAxis.weight.families
        let all = families.flatMap(\.letters)
        XCTAssertEqual(all.count, Set(all).count, "a letter sits in two weight families")
        XCTAssertTrue(LetterTraits.unclaimedLetters(of: .weight).isEmpty)
        // "Follow the letter before should come before sometimes light sometimes heavy" (2026-12-01).
        XCTAssertEqual(families.map(\.id), ["followsPrevious", "conditionalWeight", "heaviest", "heavyRaised", "light"])
    }

    /// "The second heavy or light for filtering should be called depends on context": no family of the
    /// grouping may repeat the grouping's own name.
    func testNoFamilyRepeatsTheGroupingsName() {
        for family in LetterAxis.weight.families {
            XCTAssertNotEqual(family.name, "Heavy or Light", family.id)
        }
        XCTAssertEqual(LetterTraits.conditionalWeight.name, "Depends on Context")
    }
}
