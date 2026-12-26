import XCTest
@testable import iPhone

/// Trace the Letters (2026-12-24): the strokes that ship, and what a finger has to do to have written them.
@MainActor
final class LetterTracingTests: XCTestCase {
    private static let reach: CGFloat = 130

    private func everyForm(_ body: (String, LetterPosition, LetterStrokeForm) throws -> Void) rethrows {
        for letter in LetterStrokes.letters {
            for shape in LetterStrokes.shapes(of: letter) {
                guard let form = LetterStrokes.form(letter, shape) else {
                    XCTFail("\(letter) \(shape.rawValue) has no strokes")
                    continue
                }
                try body(letter, shape, form)
            }
        }
    }

    /// Draws one stroke as a finger would: heard every `step` units, a little off to one side and the other.
    @discardableResult
    private func draw(_ line: LetterStrokeLine, in judge: inout LetterTraceJudge, step: CGFloat = 70, wobble: CGFloat = 0) -> LetterTraceJudge.Event {
        var event = judge.began(at: line.start)
        var at = step, count = 0
        while at < line.length {
            let point = line.point(at: at)
            let side: CGFloat = count % 2 == 0 ? wobble : -wobble
            let heard = judge.moved(to: CGPoint(x: point.x + side, y: point.y - side))
            if heard != .none { event = heard }
            at += step
            count += 1
        }
        for heard in [judge.moved(to: line.end), judge.ended()] where heard != .none { event = heard }
        return event
    }

    func testThePackHoldsEveryShapeOfEveryLetter() {
        let packed = LetterStrokes.packedShapes
        XCTAssertEqual(Set(packed.keys), Set(LetterStrokes.letters))
        for letter in LetterStrokes.letters {
            XCTAssertEqual(packed[letter], Set(LetterStrokes.shapes(of: letter).map(\.rawValue)), letter)
            XCTAssertNotNil(LetterStrokes.how(letter), letter)
            XCTAssertNotNil(LetterStrokes.data(letter), letter)
        }
        XCTAssertEqual(LetterStrokes.alphabet, standardArabicLetters.map(\.letter), "the alphabet's own order")
        everyForm { letter, shape, form in
            XCTAssertFalse(form.strokes.isEmpty, "\(letter) \(shape.rawValue)")
            XCTAssertFalse(form.outline.isEmpty, "\(letter) \(shape.rawValue)")
        }
    }

    /// The dots a letter is told apart by.
    func testEveryLetterHasItsDots() {
        let dots = ["ب": 1, "ت": 2, "ث": 3, "ج": 1, "خ": 1, "ذ": 1, "ز": 1, "ش": 3, "ض": 1, "ظ": 1, "غ": 1, "ف": 1, "ق": 2,
                    "ن": 1, "ي": 2, "ة": 2]
        everyForm { letter, shape, form in
            XCTAssertEqual(form.dots.count, dots[letter] ?? 0, "\(letter) \(shape.rawValue)")
        }
    }

    /// A finger that follows the line writes every shape there is, neatly or with a wobble, slowly or fast.
    func testFollowingTheLineWritesEveryLetter() {
        for (step, wobble) in [(CGFloat(26), CGFloat(0)), (70, 35), (100, 0)] {
            everyForm { letter, shape, form in
                var judge = LetterTraceJudge(form, reach: Self.reach)
                var event = LetterTraceJudge.Event.none
                for line in form.strokes {
                    event = draw(line, in: &judge, step: step, wobble: wobble)
                    XCTAssertNotEqual(event, .none, "\(letter) \(shape.rawValue) by \(step): a stroke was not taken")
                }
                for dot in form.dots { event = judge.began(at: dot); _ = judge.ended() }
                XCTAssertEqual(event, .letter, "\(letter) \(shape.rawValue) by \(step)")
                XCTAssertTrue(judge.isWritten, "\(letter) \(shape.rawValue) by \(step)")
                XCTAssertEqual(judge.hint, .written)
            }
        }
    }

    /// Straight from the first dot to the end of the stroke is not the letter, wherever the letter is not straight.
    func testCuttingAcrossWritesNothingRound() throws {
        for letter in ["ب", "ج", "س", "ص", "ع", "ق", "ن", "م"] {
            let form = try XCTUnwrap(LetterStrokes.form(letter, .alone))
            var judge = LetterTraceJudge(form, reach: Self.reach)
            _ = judge.began(at: form.strokes[0].start)
            _ = judge.moved(to: form.strokes[0].end)
            _ = judge.ended()
            XCTAssertEqual(judge.stroke, 0, letter)
            XCTAssertLessThan(judge.written[0], form.strokes[0].length * 0.75, letter)
        }
    }

    /// The siin's teeth have to be gone up to: a line drawn along their feet stops at the first one missed.
    func testAToothCannotBeSkipped() throws {
        let form = try XCTUnwrap(LetterStrokes.form("س", .middle))
        let line = form.strokes[0]
        XCTAssertGreaterThanOrEqual(line.turns.count, 2, "its teeth are turns")
        let foot = line.points.map(\.y).min() ?? 0
        var judge = LetterTraceJudge(form, reach: 60)
        _ = judge.began(at: line.start)
        for point in line.points { _ = judge.moved(to: CGPoint(x: point.x, y: min(point.y, foot + 40))) }
        _ = judge.ended()
        XCTAssertEqual(judge.stroke, 0)
    }

    /// The ink waits where the finger left it.
    func testAFingerCanLiftAndGoOn() throws {
        let form = try XCTUnwrap(LetterStrokes.form("ب", .alone))
        let line = form.strokes[0]
        var judge = LetterTraceJudge(form, reach: Self.reach)
        _ = judge.began(at: line.start)
        for at in stride(from: CGFloat(50), through: 1000, by: 50) { _ = judge.moved(to: line.point(at: at)) }
        XCTAssertEqual(judge.ended(), .none)
        XCTAssertEqual(judge.written[0], 1000, accuracy: 30)
        XCTAssertEqual(judge.hint, .goOn)

        _ = judge.began(at: line.start)
        XCTAssertFalse(judge.isWriting, "back at the beginning is not where it stopped")
        _ = judge.ended()

        _ = judge.began(at: line.point(at: 1010))
        XCTAssertTrue(judge.isWriting)
        var last = LetterTraceJudge.Event.none
        for at in stride(from: CGFloat(1050), through: line.length, by: 50) where last == .none { last = judge.moved(to: line.point(at: at)) }
        if last == .none { last = judge.ended() }
        XCTAssertEqual(last, .stroke)
        XCTAssertEqual(judge.hint, .dots(1))
        XCTAssertEqual(judge.began(at: form.dots[0]), .letter)
    }

    func testTheWrongEndAndEarlyDotsAreSaidSo() throws {
        let form = try XCTUnwrap(LetterStrokes.form("ب", .alone))
        var judge = LetterTraceJudge(form, reach: Self.reach)
        _ = judge.began(at: form.strokes[0].end)
        XCTAssertEqual(judge.hint, .otherEnd)
        _ = judge.ended()
        _ = judge.began(at: form.dots[0])
        XCTAssertEqual(judge.hint, .dotsLater)
        XCTAssertFalse(judge.dotted[0])
    }

    /// The lone haa is a ring: either way round is right.
    func testARingGoesEitherWay() throws {
        let form = try XCTUnwrap(LetterStrokes.form("ه", .alone))
        XCTAssertTrue(form.strokes[0].isRing)
        for line in [form.strokes[0], form.strokes[0].reversed] {
            var judge = LetterTraceJudge(form, reach: Self.reach)
            XCTAssertEqual(draw(line, in: &judge, step: 40), .letter)
        }
    }

    /// Alone first, then the shapes as a word meets them, and the next letter once they are all written.
    func testWhereToGoOn() {
        let progress = LetterTracingProgress.shared
        XCTAssertEqual(LetterStrokes.shapes(of: "ب"), [.alone, .start, .middle, .end])
        XCTAssertEqual(LetterStrokes.shapes(of: "د"), [.alone, .end])
        XCTAssertEqual(LetterStrokes.shapes(of: "ء"), [.alone])
        XCTAssertTrue(LetterStrokes.alphabet.contains(progress.nextLetter))
        XCTAssertEqual(LetterTracingProgress.id("ب", .start), "ب.start")
    }
}

/// HEAR IT RECITED and the practice rows that quote the Quran (2026-12-24): a row may only play the reciter
/// saying what it shows.
@MainActor
final class LetterRecitationTests: XCTestCase {
    override func setUp() async throws { await QuranData.shared.waitUntilLoaded() }

    func testEveryRecitedWordIsWhereItSaysAndHasItsLetter() {
        XCTAssertEqual(Set(LetterRecitedWord.table.keys), Set(standardArabicLetters.map(\.letter)).subtracting(["ا"]).union(["ء"]))
        for (letter, words) in LetterRecitedWord.table {
            XCTAssertGreaterThanOrEqual(words.count, 5, letter)
            XCTAssertEqual(words.map(\.mark), LetterRecitedWord.Mark.allCases.filter { mark in words.contains { $0.mark == mark } },
                           "\(letter): in the tiles' order, each mark once")
            for word in words {
                let place = RecitedPlace(surah: word.surah, ayah: word.ayah, words: word.text)
                let at = place.positions()
                XCTAssertNotNil(at, "\(word.text) is not in \(word.surah):\(word.ayah)")
                if at?.lowerBound != word.word {
                    // The ayah may say it twice; then the clip must still be one of them.
                    let raw = QuranData.shared.ayah(surah: word.surah, ayah: word.ayah)?.textHafs ?? ""
                    let ranges = QuranWords.ranges(in: raw)
                    let token = ranges.indices.contains(word.word - 1) ? (raw as NSString).substring(with: ranges[word.word - 1]) : ""
                    XCTAssertEqual(QuranFragmentPaint.withoutPauseMarks(token), word.text, "\(word.surah):\(word.ayah) word \(word.word)")
                }
                XCTAssertNotNil(word.letterIndex(of: LetterRecitedWord.glyphs(for: letter)), "\(word.text) has no \(letter) with \(word.mark)")
                XCTAssertFalse(word.reading.isEmpty)
            }
        }
    }

    func testEverySeatOfTheHamzaIsTheHamza() {
        XCTAssertEqual(LetterRecitedWord.words(for: "أ"), LetterRecitedWord.words(for: "ء"))
        XCTAssertEqual(LetterRecitedWord.words(for: "ا"), [], "an alif has no sound of its own")
        XCTAssertEqual(LetterRecitedWord.words(for: "ظ").count, 6)
    }

    /// Every word the letter pages quote is found, so none of them falls back to the phone's voice.
    func testThePracticeRowsQuotesAreFound() {
        var missing: [String] = []
        for letter in standardArabicLetters.map(\.letter) + ["ء", "ة", "ى"] {
            let roles: [LetterWordExamples.Role] = LetterWordExamples.hasTwoRoles(letter) ? [.consonant, .vowel] : [.any]
            for example in roles.flatMap({ LetterWordExamples.examples(for: letter, role: $0) }) {
                guard let place = RecitedPlace(example.item) else { continue }
                if place.positions() == nil { missing.append("\(letter) \(example.item.arabic) \(example.item.reference ?? "")") }
            }
            for example in LetterWeightExamples.groups(for: letter).flatMap(\.examples) {
                if RecitedPlace(surah: example.surah, ayah: example.ayah, words: example.text).positions() == nil {
                    missing.append("\(letter) \(example.text) \(example.surah):\(example.ayah)")
                }
            }
        }
        XCTAssertEqual(missing, [])
    }

    func testAPhraseIsFoundWholeAndAWrongOneIsNot() {
        XCTAssertEqual(RecitedPlace(surah: 2, ayah: 7, words: "خَتَمَ ٱللَّهُ").positions(), 1...2)
        XCTAssertNil(RecitedPlace(surah: 2, ayah: 8, words: "خَتَمَ ٱللَّهُ").positions())
        // The other marks still have to agree.
        XCTAssertNil(RecitedPlace(surah: 2, ayah: 7, words: "خُتِمَ").positions())
    }
}
