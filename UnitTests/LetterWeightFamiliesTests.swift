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

/// The letter pages' heavy-and-light examples (`LetterWeightExamples`, 2026-12-05): every one is found
/// word for word in the shipped Hafs ayah it cites, and wherever the engine has a word on the letter
/// (a heavy letter, a raa, the laam of the Name) it agrees with the table, so the badge on screen and
/// the reader's color never disagree.
@MainActor
final class LetterWeightExampleTests: XCTestCase {
    func testEveryExampleIsInItsAyahAndAgreesWithTheEngine() async throws {
        await QuranData.shared.waitUntilLoaded()
        var checkedByEngine = 0
        var unlisted: [String] = []
        // The Hamzatul WaSl page's raa rows too (2026-12-07), filed under the hamza they follow.
        let all = LetterWeightExamples.byLetter.map { ($0.key, $0.value) } + [("ٱ", LetterWeightExamples.afterHamzatulWasl)]
        for (letter, examples) in all {
            for example in examples {
                let place = "\(letter) \(example.surah):\(example.ayah) \(example.reading)"
                let found = try XCTUnwrap(QuranFragmentPaint.locate(example.text, surah: example.surah, ayah: example.ayah),
                                          "\(place): not in the ayah")
                let words = (found.raw as NSString).substring(with: found.range)
                let target = try XCTUnwrap(LetterWeightExample.target(example.target, occurrence: example.occurrence, in: words),
                                           "\(place): no such letter in the words")
                let weights = TajweedStore.shared.letterWeights(text: found.raw, wordRange: found.range)
                if let engine = weights.first(where: { $0.offset == target.offset }) {
                    XCTAssertEqual(engine.kind, example.verdict, "\(place): the engine reads it \(engine.kind)")
                    checkedByEngine += 1
                } else {
                    unlisted.append(place)
                    // The engine only lists heavy letters, raa and the Name's laam: anything else it
                    // does not list must be a light letter or an alif, never a claimed heavy raa.
                    XCTAssertNotEqual(example.target, "ر", "\(place): the engine has no word on this raa")
                    XCTAssertFalse(TajweedRules.heavyBaseLetters.contains(example.target), "\(place): a heavy letter the engine skipped")
                }
            }
        }
        // Raa (9), the Name (5) and the heavy letters (14) at the least.
        XCTAssertGreaterThanOrEqual(checkedByEngine, 28, "the engine has no word on: \(unlisted.joined(separator: "; "))")
    }

    func testEveryLetterOfTheAlphabetHasExamples() {
        for letter in LetterTraits.alphabet {
            XCTAssertFalse(LetterWeightExamples.groups(for: letter).isEmpty, "\(letter) has no weight examples")
        }
    }
}
