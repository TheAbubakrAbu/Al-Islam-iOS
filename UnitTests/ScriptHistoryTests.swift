import XCTest
@testable import iPhone

/// The script-history cards (ScriptHistoryDiagrams.swift, 2026-12-06): the phrase they write five times is the
/// Quran's own, and each stage is the one before it with only that stage's marks added.
final class ScriptHistoryTests: XCTestCase {

    private typealias Phrase = ScriptHistoryPhrase

    private func marks(_ text: String) -> Set<UInt32> {
        Set(text.unicodeScalars.filter { $0.properties.generalCategory == .nonspacingMark }.map(\.value))
    }

    private func removing(_ values: Set<UInt32>, from text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { !values.contains($0.value) }))
    }

    @MainActor
    func testThePhraseIsTheQuransOwnWords() async throws {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        let ayah = try XCTUnwrap(data.surah(9)?.ayahs.first { $0.id == 3 })
        let words = ayah.textHafs.split(separator: " ").map(String.init)
        XCTAssertEqual(words[Phrase.words].joined(separator: " "), Phrase.hafs)
    }

    func testTheOutlineHasNoMarksAndNoDots() {
        XCTAssertTrue(marks(Phrase.rasm).isEmpty, Phrase.rasm)
        XCTAssertEqual(Phrase.rasm, Phrase.rasm.removingArabicDots)
        XCTAssertEqual(Phrase.rasm.split(separator: " ").count, 3)
    }

    func testAbuAlAswadAddsOnlyTheVowels() {
        XCTAssertFalse(marks(Phrase.vowelDots).isEmpty)
        XCTAssertTrue(marks(Phrase.vowelDots).isSubset(of: Phrase.vowels))
        XCTAssertEqual(removing(Phrase.vowels, from: Phrase.vowelDots), Phrase.rasm)
    }

    func testHisStudentsAddOnlyTheLetterDots() {
        XCTAssertNotEqual(Phrase.letterDots, Phrase.vowelDots)
        XCTAssertEqual(Phrase.letterDots.removingArabicDots, Phrase.vowelDots)
        XCTAssertEqual(marks(Phrase.letterDots), marks(Phrase.vowelDots))
    }

    /// His sukoon is the head of a khaa (U+06E1), the one the printed muSHaf still uses.
    func testAlKhaleelAddsTheShaddahAndTheSukoon() {
        XCTAssertEqual(removing([0x0651, 0x06E1], from: Phrase.signs), Phrase.letterDots)
        XCTAssertTrue(marks(Phrase.signs).contains(0x0651))
        XCTAssertTrue(marks(Phrase.signs).contains(0x06E1))
    }

    /// The print's own signs are the ones the stages card names: the waSl alif, the small waw and the pause
    /// sign. Everything else in the printed words is al-Khaleel's.
    func testThePrintAddsTheReciterSigns() {
        let added: Set<UInt32> = [0x0671, 0x06E5, 0x06DA]
        let scalars = Set(Phrase.hafs.unicodeScalars.map(\.value))
        XCTAssertTrue(added.isSubset(of: scalars))
        XCTAssertFalse(Phrase.signs.unicodeScalars.contains { added.contains($0.value) })
        XCTAssertEqual(removing(added, from: Phrase.hafs.replacingOccurrences(of: "\u{0671}", with: "\u{0627}")), Phrase.signs)
    }

    /// The drawing lights what the stage added and nothing else: in the letter-dots row the seven dots of
    /// مِن ٱلمُشرِكِين (sheen 3, yaa 2, a noon 1 each) and no part of a body; in the print the waSl sign alone.
    @MainActor
    func testTheDrawingLightsOnlyWhatTheStageAdded() {
        let letterDots = ScriptDrawingCache.drawing(.letterDots, hand: 27, print: 31)
        XCTAssertEqual(letterDots.litParts, 7)
        XCTAssertFalse(letterDots.redFaded.isEmpty)
        XCTAssertTrue(letterDots.redLit.isEmpty)

        let print = ScriptDrawingCache.drawing(.print, hand: 27, print: 31)
        XCTAssertEqual(print.litParts, 1)

        let vowelDots = ScriptDrawingCache.drawing(.vowelDots, hand: 27, print: 31)
        XCTAssertEqual(vowelDots.redLit.count, Phrase.vowelDots.unicodeScalars.filter { Phrase.vowels.contains($0.value) }.count)
        XCTAssertGreaterThan(vowelDots.size.width, 0)
    }

    /// Each row in the hand of its time: Uthman's copies and Abu al-Aswad's dots in the Hijazi hand, the letter
    /// dots and al-Khaleel's signs in Kufic (Abu, 2026-12-07: "wasn't Uthman's time Hijazi not the Kufi one").
    func testEachStageIsInTheHandOfItsTime() {
        func font(_ kind: ScriptStage.Kind) -> String { ScriptLook.of(kind, hand: 27, print: 31).font }
        XCTAssertEqual(font(.rasm), Settings.hijaziFontName)
        XCTAssertEqual(font(.vowelDots), Settings.hijaziFontName)
        XCTAssertEqual(font(.letterDots), Settings.kufiFontName)
        XCTAssertEqual(font(.signs), Settings.kufiFontName)
        XCTAssertEqual(font(.print), Settings.hafsUthmaniFontName)
    }

    /// No vowel dot sits on a letter's ink: the Hijazi face sets the kasra of a medial kaf inside the kaf's
    /// stroke, and the drawing moves that dot beneath the letter.
    @MainActor
    func testNoVowelDotLandsOnALetter() {
        for kind in [ScriptStage.Kind.vowelDots, .letterDots] {
            let drawing = ScriptDrawingCache.drawing(kind, hand: 27, print: 31)
            let letters = drawing.lit.mutableCopy() ?? CGMutablePath()
            letters.addPath(drawing.faded)
            for dot in drawing.redLit + drawing.redFaded {
                XCTAssertFalse(CGPath(ellipseIn: dot, transform: nil).intersects(letters), "\(kind) dot at \(dot)")
            }
        }
    }

    func testEveryStageHasItsWords() {
        XCTAssertEqual(ScriptStage.all.map(\.kind), ScriptStage.Kind.allCases)
        for stage in ScriptStage.all {
            XCTAssertFalse(stage.when.isEmpty || stage.who.isEmpty || stage.change.isEmpty)
        }
        for shape in LetterShape.all {
            XCTAssertEqual(shape.shape.removingArabicDots, shape.shape, "an outline has no dots: \(shape.shape)")
            for letter in shape.letters.split(separator: " ") {
                XCTAssertEqual(String(letter).removingArabicDots.replacingOccurrences(of: "\u{06BA}", with: "\u{066E}")
                                .replacingOccurrences(of: "\u{0649}", with: "\u{066E}")
                                .replacingOccurrences(of: "\u{066F}", with: "\u{06A1}"),
                               shape.shape, "\(letter) is drawn as \(shape.shape)")
            }
        }
    }
}
