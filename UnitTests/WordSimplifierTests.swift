import XCTest
@testable import iPhone

/// The word card's Simple page (`WordSimplifier`) and its letters card (`WordLetterBreakdown`),
/// 2026-12-09. Inputs are written with escapes: the Hafs text's sukoon is U+06E1, its silent mark
/// U+0652, and its tanween that merges into the next word U+0657 U+065E U+0656.
final class WordSimplifierTests: XCTestCase {
    private let all = WordSimplifier.Options()

    /// ٱلصَّلَوٰةَ
    private let salaah = "\u{0671}\u{0644}\u{0635}\u{0651}\u{064E}\u{0644}\u{064E}\u{0648}\u{0670}\u{0629}\u{064E}"

    private func simple(_ word: String, _ options: WordSimplifier.Options? = nil) -> String {
        WordSimplifier.simplify(word, options: options ?? all).text
    }

    /// رَبِّ: the shaddah as the letter twice, the first with a sukoon.
    func testShaddahWrittenOut() {
        XCTAssertEqual(simple("\u{0631}\u{064E}\u{0628}\u{0651}\u{0650}"),
                       "\u{0631}\u{064E}\u{0628}\u{06E1}\u{0628}\u{0650}")
    }

    /// رَّبِّهِمۡ after مِن: the first letter's shaddah comes from the merge, and goes.
    func testFirstLetterShaddahDropped() {
        let result = WordSimplifier.simplify("\u{0631}\u{0651}\u{064E}\u{0628}\u{0651}\u{0650}\u{0647}\u{0650}\u{0645}\u{06E1}", options: all)
        XCTAssertEqual(result.text, "\u{0631}\u{064E}\u{0628}\u{06E1}\u{0628}\u{0650}\u{0647}\u{0650}\u{0645}\u{06E1}")
        XCTAssertTrue(result.changes.contains { $0.kind == .firstShaddah })
    }

    /// بٌ becomes بُنۡ, and the alif that only carries a tanween fath goes with it.
    func testTanweenWrittenOut() {
        XCTAssertEqual(simple("\u{0628}\u{064C}"), "\u{0628}\u{064F}\u{0646}\u{06E1}")
        // عَلِيمًا
        XCTAssertEqual(simple("\u{0639}\u{064E}\u{0644}\u{0650}\u{064A}\u{0645}\u{064B}\u{0627}"),
                       "\u{0639}\u{064E}\u{0644}\u{0650}\u{064A}\u{0645}\u{064E}\u{0646}\u{06E1}")
        // هُدٗى: the merging tanween and its alif maqSoorah.
        XCTAssertEqual(simple("\u{0647}\u{064F}\u{062F}\u{0657}\u{0649}"),
                       "\u{0647}\u{064F}\u{062F}\u{064E}\u{0646}\u{06E1}")
    }

    /// مَٰلِكِ, ٱلصَّلَوٰةَ, إِنَّهُۥ, عَلَىٰ: the small letters in full.
    func testSmallLettersInFull() {
        XCTAssertEqual(simple("\u{0645}\u{064E}\u{0670}\u{0644}\u{0650}\u{0643}\u{0650}"),
                       "\u{0645}\u{064E}\u{0627}\u{0644}\u{0650}\u{0643}\u{0650}")
        // ٱلصَّلَوٰةَ: the connecting alif a hamza with its fatha, the laam before the sun letter gone, the
        // saad doubled, the waw seat an alif, the taa marbuuTah a t (read on).
        XCTAssertEqual(WordSimplifier.simplify(salaah, options: all, context: .keepGoing(0x064E)).text,
                       "\u{0623}\u{064E}\u{0635}\u{06E1}\u{0635}\u{064E}\u{0644}\u{064E}\u{0627}\u{062A}\u{064E}")
        XCTAssertEqual(simple("\u{0625}\u{0650}\u{0646}\u{0651}\u{064E}\u{0647}\u{064F}\u{06E5}"),
                       "\u{0625}\u{0650}\u{0646}\u{06E1}\u{0646}\u{064E}\u{0647}\u{064F}\u{0648}")
        XCTAssertEqual(simple("\u{0639}\u{064E}\u{0644}\u{064E}\u{0649}\u{0670}"),
                       "\u{0639}\u{064E}\u{0644}\u{064E}\u{0649}")
    }

    /// ءَامَنُواْ: the alif after a plural waw is written but not read.
    func testSilentLetterLeftOut() {
        XCTAssertEqual(simple("\u{0621}\u{064E}\u{0627}\u{0645}\u{064E}\u{0646}\u{064F}\u{0648}\u{0627}\u{0652}"),
                       "\u{0621}\u{064E}\u{0627}\u{0645}\u{064E}\u{0646}\u{064F}\u{0648}")
    }

    /// Every switch off: only the pause signs go.
    func testNothingButPauseSignsWhenAllOff() {
        let none = WordSimplifier.Options(smallLetters: false, shaddah: false, tanween: false, silent: false,
                                          waslAlif: false, printMarks: false)
        // عَلَيۡهِمۡۖ
        XCTAssertEqual(simple("\u{0639}\u{064E}\u{0644}\u{064E}\u{064A}\u{06E1}\u{0647}\u{0650}\u{0645}\u{06E1}\u{06D6}", none),
                       "\u{0639}\u{064E}\u{0644}\u{064E}\u{064A}\u{06E1}\u{0647}\u{0650}\u{0645}\u{06E1}")
    }

    /// Print marks: the head-of-khaa sukoon becomes the round one.
    func testPrintMarks() {
        var options = all
        options.printMarks = true
        XCTAssertEqual(simple("\u{0645}\u{0650}\u{0646}\u{06E1}", options), "\u{0645}\u{0650}\u{0646}\u{0652}")
    }

    // MARK: Keep going, stop

    private func stopped(_ word: String, _ vowel: UInt32? = nil) -> String {
        WordSimplifier.simplify(word, options: all, context: .stop(vowel)).text
    }

    /// The taa marbuuTah: a t read on, an h stopped on (Abu, 2026-12-09).
    func testTaaMarbuuTahBothWays() {
        XCTAssertEqual(stopped(salaah, 0x064E),
                       "\u{0623}\u{064E}\u{0635}\u{06E1}\u{0635}\u{064E}\u{0644}\u{064E}\u{0627}\u{0647}\u{06E1}")
        // رَحۡمَةٗ: -tan read on, -h stopped on.
        let rahmah = "\u{0631}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{0629}\u{0657}"
        XCTAssertEqual(simple(rahmah), "\u{0631}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{062A}\u{064E}\u{0646}\u{06E1}")
        XCTAssertEqual(stopped(rahmah), "\u{0631}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{0647}\u{06E1}")
    }

    /// عَلِيمًا ends on a long aa, إِنَّهُۥ drops its small waaw, ٱلۡحَقُّ keeps its doubled letter.
    func testStopEndings() {
        XCTAssertEqual(stopped("\u{0639}\u{064E}\u{0644}\u{0650}\u{064A}\u{0645}\u{064B}\u{0627}"),
                       "\u{0639}\u{064E}\u{0644}\u{0650}\u{064A}\u{0645}\u{064E}\u{0627}")
        XCTAssertEqual(stopped("\u{0625}\u{0650}\u{0646}\u{0651}\u{064E}\u{0647}\u{064F}\u{06E5}"),
                       "\u{0625}\u{0650}\u{0646}\u{06E1}\u{0646}\u{064E}\u{0647}\u{06E1}")
        XCTAssertEqual(stopped("\u{0671}\u{0644}\u{06E1}\u{062D}\u{064E}\u{0642}\u{0651}\u{064F}", 0x064E),
                       "\u{0623}\u{064E}\u{0644}\u{06E1}\u{062D}\u{064E}\u{0642}\u{06E1}\u{0642}\u{06E1}")
    }

    /// A word never opens on a bare alif: with no vowel to give, the connecting alif keeps its own sign;
    /// after a prefix (وَٱلۡأَرۡضِ) it is never started on and is left out.
    func testConnectingAlif() {
        XCTAssertTrue(simple(salaah).hasPrefix("\u{0671}"))
        XCTAssertFalse(simple(salaah).hasPrefix("\u{0627}"))
        XCTAssertEqual(simple("\u{0648}\u{064E}\u{0671}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}"),
                       "\u{0648}\u{064E}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}")
    }

    /// ٱلصَّلَوٰةَ on its own, a beat at a time: aS · Sa · laah.
    func testBeats() {
        XCTAssertEqual(WordSimplifier.beats(salaah, startVowel: 0x064E).map(\.latin), ["aS", "Sa", "laah"])
        // بِسۡمِ stopped on: bis · m.
        XCTAssertEqual(WordSimplifier.beats("\u{0628}\u{0650}\u{0633}\u{06E1}\u{0645}\u{0650}", startVowel: nil).map(\.latin),
                       ["bism"])
    }

    // MARK: Letters card

    /// بِسۡمِ: start, middle, end.
    func testLetterPositions() {
        let letters = WordLetterBreakdown.letters(of: "\u{0628}\u{0650}\u{0633}\u{06E1}\u{0645}\u{0650}")
        XCTAssertEqual(letters.map(\.position), [.start, .middle, .end])
        XCTAssertEqual(letters.map(\.name), ["baa", "seen", "meem"])
        // A letter that never joins forward leaves the next one standing alone at the start of its part.
        let daar = WordLetterBreakdown.letters(of: "\u{062F}\u{064E}\u{0627}\u{0631}\u{064F}")
        XCTAssertEqual(daar.map(\.position), [.alone, .alone, .alone])
    }

    /// بِحَمۡدِ: the baa riding the Haa.
    func testStackedBaaOnHaa() {
        let facts = WordLetterBreakdown.facts(of: "\u{0628}\u{0650}\u{062D}\u{064E}\u{0645}\u{06E1}\u{062F}\u{0650}", endsAyah: false)
        XCTAssertTrue(facts.contains { $0.link == .baaHaa })
    }

    /// The taa marbuuTah, an alif maqSoorah with its small alif, and a final yaa read ii.
    func testTaaAndYaaFacts() {
        let salaah = WordLetterBreakdown.facts(of: "\u{0671}\u{0644}\u{0635}\u{0651}\u{064E}\u{0644}\u{064E}\u{0648}\u{0670}\u{0629}\u{064E}", endsAyah: true)
        XCTAssertTrue(salaah.contains { $0.id.hasPrefix("taa") })
        let alaa = WordLetterBreakdown.facts(of: "\u{0639}\u{064E}\u{0644}\u{064E}\u{0649}\u{0670}", endsAyah: false)
        XCTAssertTrue(alaa.contains { $0.id.hasPrefix("maqsoorah") })
        let fee = WordLetterBreakdown.facts(of: "\u{0641}\u{0650}\u{064A}", endsAyah: false)
        XCTAssertTrue(fee.contains { $0.id.hasPrefix("yaa") })
        XCTAssertFalse(fee.contains { $0.id.hasPrefix("maqsoorah") })
    }

    /// The laam alif cut the way it is read (Abu, 2026-12-10: "الأرض is الـ أ رض While الأخرة is ال ءا خرة").
    func testLaamAlifPieces() {
        func pieces(_ word: String) -> [String] {
            WordLetterBreakdown.facts(of: word, endsAyah: false).first { $0.link == .laamAlif }?.pieces.map(\.text) ?? []
        }
        // ٱلۡأَرۡضِ (2:11): the alif only seats the hamza.
        XCTAssertEqual(pieces("\u{0671}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}"),
                       ["\u{0671}\u{0644}\u{06E1}", "\u{0623}\u{064E}", "\u{0631}\u{06E1}\u{0636}\u{0650}"])
        // ٱلۡأٓخِرَةِ (2:102): the madd sign writes ءَا.
        XCTAssertEqual(pieces("\u{0671}\u{0644}\u{06E1}\u{0623}\u{0653}\u{062E}\u{0650}\u{0631}\u{064E}\u{0629}\u{0650}"),
                       ["\u{0671}\u{0644}\u{06E1}", "\u{0621}\u{064E}\u{0627}", "\u{062E}\u{0650}\u{0631}\u{064E}\u{0629}\u{0650}"])
        // لَا (2:2): nothing after it.
        XCTAssertEqual(pieces("\u{0644}\u{064E}\u{0627}"), ["\u{0644}\u{064E}", "\u{0627}"])
        // مَثَلٗا (2:26) and لِٱبۡنِهِۦ (31:13): a silent alif.
        let readings = ["\u{0645}\u{064E}\u{062B}\u{064E}\u{0644}\u{0657}\u{0627}",
                        "\u{0644}\u{0650}\u{0671}\u{0628}\u{06E1}\u{0646}\u{0650}\u{0647}\u{0650}\u{06E6}"].map { word in
            WordLetterBreakdown.facts(of: word, endsAyah: false).first { $0.link == .laamAlif }?.pieces.first(where: \.isLit)?.reading
        }
        XCTAssertEqual(readings, [String(localized: "silent"), String(localized: "silent")])
    }

    /// ٱلۡأَرۡضِ is written in four pieces: an alif closes its piece, so the hamza seat ends one mid-word.
    func testJoinedPieces() {
        XCTAssertEqual(WordLetterBreakdown.joinedPieces(of: "\u{0671}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}"),
                       ["\u{0671}", "\u{0644}\u{06E1}\u{0623}\u{064E}", "\u{0631}\u{06E1}", "\u{0636}\u{0650}"])
        XCTAssertEqual(WordLetterBreakdown.joinedPieces(of: "\u{0628}\u{0650}\u{0633}\u{06E1}\u{0645}\u{0650}"),
                       ["\u{0628}\u{0650}\u{0633}\u{06E1}\u{0645}\u{0650}"])
    }
}
