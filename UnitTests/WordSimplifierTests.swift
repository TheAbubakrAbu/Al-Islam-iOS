import SwiftUI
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

    /// The letters Simple writes another way, for the underline (Abu, 2026-12-25): in رَبِّ both baas are new
    /// (one letter became two), and the raa is as written.
    func testChangedLettersMarkOnlyWhatSimpleRespells() {
        let rabbi = "\u{0631}\u{064E}\u{0628}\u{0651}\u{0650}"
        let written = WordSimplifier.simplify(rabbi, options: .asWritten)
        let simple = WordSimplifier.simplify(rabbi, options: all)
        XCTAssertEqual(WordSimplifier.changedLetters(in: simple, from: written), [false, true, true])
        XCTAssertEqual(WordSimplifier.changedLetters(in: written, from: written), [false, false])
        XCTAssertEqual(WordSimplifier.letterRanges(in: simple.text).count, 3)
    }

    /// مِا۟ئَةَ (2:259): the simple word, مِئَتَ, leaves the silent alif out and writes the taa marbuuTah as the ت it
    /// is read as. In the simple word only the ت can be marked: the alif has no place there. In the written word
    /// both are, the alif left out and the ة respelled (Abu, 2026-12-29: "underline on both before and after
    /// and sometimes there is no underlining at all").
    func testALetterLeftOutIsMarkedOnTheWrittenWord() throws {
        let hundred = "\u{0645}\u{0650}\u{0627}\u{0652}\u{0626}\u{064E}\u{0629}\u{064E}"
        let written = WordSimplifier.simplify(hundred, options: .asWritten)
        let simple = WordSimplifier.simplify(hundred, options: all)
        XCTAssertNotEqual(simple.text, written.text)
        XCTAssertEqual(WordSimplifier.changedLetters(in: simple, from: written), [false, false, true], simple.text)
        let marked = WordSimplifier.changedLetters(in: written, from: simple)
        XCTAssertEqual(marked, [false, true, false, true])
        let ranges = WordSimplifier.letterRanges(in: written.text)
        XCTAssertEqual(ranges.count, marked.count)
        let alif = try XCTUnwrap(zip(ranges, marked).first { $0.1 }?.0)
        XCTAssertEqual((written.text as NSString).substring(with: alif).unicodeScalars.first?.value, 0x0627)

        // A run stopped on this word keeps its ة, so the alif left out is all that is marked, on the mushaf's spelling.
        let phrase = try XCTUnwrap(WordSimplifier.phrase([hundred], span: 0...0, options: all))
        XCTAssertTrue(phrase.changed.isEmpty)
        XCTAssertEqual(phrase.writtenChanged.count, 1)
        for range in phrase.writtenChanged {
            XCTAssertLessThanOrEqual(range.location + range.length, (phrase.written as NSString).length)
        }
    }

    /// نَبَأَ ٱبۡنَيۡ (5:27): reading on changes nothing in the first word, so `juncture` is plain, yet the second
    /// opens on a connecting alif that is not said. The page shows the pair for that (Abu, 2026-12-29: "next word
    /// I believe is with a hamzatul wasl but not shown").
    func testAWordBeforeAConnectingAlifIsReadIntoIt() {
        let story = "\u{0646}\u{064E}\u{0628}\u{064E}\u{0623}\u{064E}"
        let twoSons = "\u{0671}\u{0628}\u{06E1}\u{0646}\u{064E}\u{064A}\u{06E1}"
        let adam = "\u{0621}\u{064E}\u{0627}\u{062F}\u{064E}\u{0645}\u{064E}"
        XCTAssertEqual(WordSimplifier.juncture(story, into: twoSons), .plain)
        XCTAssertTrue(WordSimplifier.opensOnWasl(twoSons))
        XCTAssertFalse(WordSimplifier.opensOnWasl(adam))
        XCTAssertFalse(WordSimplifier.opensOnWasl(nil))
        // Read into, the simple spelling leaves the alif out; the mushaf's keeps it, and marks it as the letter
        // the other spelling does not have.
        let written = WordSimplifier.simplify(twoSons, options: .asWritten)
        let simple = WordSimplifier.simplify(twoSons, options: all, context: .readInto(.joined))
        XCTAssertEqual(written.text.unicodeScalars.first?.value, 0x0671)
        XCTAssertEqual(simple.text.unicodeScalars.first?.value, 0x0628, simple.text)
        XCTAssertEqual(WordSimplifier.changedLetters(in: written, from: simple).first, true)
    }

    /// Letters Apart (the Simple tab's Beginner Mode): one space between letters, each keeping its marks, and
    /// three between two words, as `String.beginnerSpaced` writes the reader's text.
    func testLettersApartSpacesTheLettersAsBeginnerModeDoes() {
        let story = "\u{0646}\u{064E}\u{0628}\u{064E}\u{0623}\u{064E}"
        let pair = story + " \u{0628}\u{06E1}\u{0646}\u{064E}\u{064A}\u{06E1}"
        for text in [story, pair] {
            let apart = WordSimplePage.lettersApart(AttributedString(text))
            XCTAssertEqual(String(apart.characters), text.beginnerSpaced)
        }
        XCTAssertEqual(String(WordSimplePage.lettersApart(AttributedString(story)).characters).split(separator: " ").count, 3)
        XCTAssertTrue(String(WordSimplePage.lettersApart(AttributedString(pair)).characters).contains("   "))
        // What a letter wears (its color, its underline) stays on it and off the gap after it.
        var marked = AttributedString(story)
        let first = marked.characters.index(after: marked.startIndex)
        marked[marked.startIndex..<first].link = URL(string: "letter:1")
        let spaced = WordSimplePage.lettersApart(marked)
        let runs = spaced.runs.filter { $0.link != nil }
        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs.first.map { String(spaced[$0.range].characters) }, "\u{0646}\u{064E}")
    }

    /// A run of words as read: مِن رَّبِّهِمۡ loses the merged noon's shaddah work, and says it differs.
    func testPhraseRespellsARunOfWords() throws {
        // مِن رَّبِّهِمۡ
        let tokens = ["\u{0645}\u{0650}\u{0646}", "\u{0631}\u{0651}\u{064E}\u{0628}\u{0651}\u{0650}\u{0647}\u{0650}\u{0645}\u{06E1}"]
        let phrase = try XCTUnwrap(WordSimplifier.phrase(tokens, span: 0...1, options: all))
        XCTAssertTrue(phrase.differs)
        XCTAssertFalse(phrase.changed.isEmpty)
        XCTAssertEqual(phrase.text.split(separator: " ").count, 2)
        for range in phrase.changed {
            XCTAssertLessThanOrEqual(range.location + range.length, (phrase.text as NSString).length)
        }
        // The mushaf's words are marked on their side of the same differences.
        XCTAssertFalse(phrase.writtenChanged.isEmpty)
        for range in phrase.writtenChanged {
            XCTAssertLessThanOrEqual(range.location + range.length, (phrase.written as NSString).length)
        }
        // Out of range, and a word with a sign Simple cannot spell (imaalah, 11:41).
        XCTAssertNil(WordSimplifier.phrase(tokens, span: 1...2, options: all))
        XCTAssertNil(WordSimplifier.phrase(["\u{0645}\u{064E}\u{062C}\u{06E1}\u{0631}\u{06EA}\u{0649}\u{0670}\u{0647}\u{064E}\u{0627}"], span: 0...0, options: all))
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

    /// ٱلصَّلَوٰةَ on its own, a beat at a time: aṣ · ṣa · lāh.
    func testBeats() {
        XCTAssertEqual(WordSimplifier.beats(salaah, startVowel: 0x064E).map(\.latin), ["aṣ", "ṣa", "lāh"])
        // بِسۡمِ stopped on: bis · m.
        XCTAssertEqual(WordSimplifier.beats("\u{0628}\u{0650}\u{0633}\u{06E1}\u{0645}\u{0650}", startVowel: nil).map(\.latin),
                       ["bism"])
    }

    /// The long aa of Allah's name is read though it is not written; ٱللَّهۡوِ (62:11) has the same letters and no
    /// such aa.
    func testBeatsOfAllahsName() {
        let laah = "\u{0644}\u{0651}\u{064E}\u{0647}"
        XCTAssertEqual(WordSimplifier.beats("\u{0671}\u{0644}" + laah + "\u{0650}", startVowel: 0x064E).map(\.latin), ["al", "lāh"])
        XCTAssertEqual(WordSimplifier.beats("\u{0644}\u{0650}" + laah + "\u{0650}", startVowel: nil).map(\.latin), ["lil", "lāh"])
        XCTAssertEqual(WordSimplifier.beats("\u{0671}\u{0644}" + laah + "\u{064F}\u{0645}\u{0651}\u{064E}", startVowel: 0x064E).map(\.latin),
                       ["al", "lā", "humm"])
        XCTAssertEqual(WordSimplifier.beats("\u{0671}\u{0644}" + laah + "\u{06E1}\u{0648}\u{0650}", startVowel: 0x064E).map(\.latin),
                       ["al", "lahw"])
    }

    // MARK: The order of the changes, and what is new at a stop

    /// ٱلسَّمَآءِ
    private let samaa = "\u{0671}\u{0644}\u{0633}\u{0651}\u{064E}\u{0645}\u{064E}\u{0627}\u{0653}\u{0621}\u{0650}"

    /// The changes run in the order the word is read (Abu, 2026-12-21: "shouldn't the laam come before the
    /// sa?"): the hamza, the laam, the seen, and the stop at its end.
    func testChangesInReadingOrder() {
        let going = WordSimplifier.simplify(samaa, options: all, context: .keepGoing(0x064E))
        XCTAssertEqual(going.changes.map(\.kind), [.wasl, .sunLaam, .shaddah])
        let stopped = WordSimplifier.simplify(samaa, options: all, context: .stop(0x064E))
        XCTAssertEqual(stopped.changes.map(\.kind), [.wasl, .sunLaam, .shaddah, .stopVowel])
        XCTAssertEqual(stopped.text, "\u{0623}\u{064E}\u{0633}\u{06E1}\u{0633}\u{064E}\u{0645}\u{064E}\u{0627}\u{0653}\u{0621}\u{06E1}")
    }

    /// قَالُوٓاْ إِنَّا: the long vowel that reaches for the next word's hamza is two counts at a stop. The one
    /// that reaches for its own word's hamza (ٱلسَّمَآءِ) stays long.
    func testStopShortensAMaddForTheNextWord() {
        let qaaluu = "\u{0642}\u{064E}\u{0627}\u{0644}\u{064F}\u{0648}\u{0653}\u{0627}\u{0652}"
        let stopped = WordSimplifier.simplify(qaaluu, options: all, context: .stop())
        XCTAssertEqual(stopped.text, "\u{0642}\u{064E}\u{0627}\u{0644}\u{064F}\u{0648}")
        XCTAssertTrue(stopped.changes.contains { $0.kind == .stopMadd })
        XCTAssertTrue(simple(qaaluu).unicodeScalars.contains("\u{0653}"))
    }

    /// مِن رَّبِّهِمۡ and مِنۢ بَعۡدِ: a noon that merges, hides or turns to a meem is a plain noon at a stop. The
    /// letters that open a surah (طه) carry no signs and are given none.
    func testStopReadsAMergingLetterPlainly() {
        XCTAssertEqual(stopped("\u{0645}\u{0650}\u{0646}"), "\u{0645}\u{0650}\u{0646}\u{06E1}")
        XCTAssertEqual(stopped("\u{0645}\u{0650}\u{0646}\u{06E2}"), "\u{0645}\u{0650}\u{0646}\u{06E1}")
        XCTAssertEqual(stopped("\u{0637}\u{0647}"), "\u{0637}\u{0647}")
        XCTAssertEqual(stopped("\u{0641}\u{0650}\u{064A}"), "\u{0641}\u{0650}\u{064A}")
    }

    /// The Normal row: the mushaf's own spelling, a taa marbuuTah still a taa marbuuTah; stopped on, only the
    /// end of the word changes.
    func testAsWritten() {
        XCTAssertEqual(WordSimplifier.simplify(salaah, options: .asWritten).text, salaah)
        XCTAssertEqual(WordSimplifier.simplify(samaa, options: .asWritten, context: .stop(0x064E)).text,
                       String(samaa.unicodeScalars.dropLast().map(Character.init)) + "\u{06E1}")
    }

    /// One word stands for both when they look the same (Abu, 2026-12-21: "if simple and normal are the exact
    /// same just show one").
    func testNormalAndSimpleDrawnAlike() {
        func alike(_ word: String, _ context: WordSimplifier.Context, dots: Bool = true) -> Bool {
            WordSimplifier.isDrawnAlike(WordSimplifier.simplify(word, options: .asWritten, context: context).text,
                                        WordSimplifier.simplify(word, options: all, context: context).text,
                                        givesLastYaaDots: dots)
        }
        let qul = "\u{0642}\u{064F}\u{0644}\u{06E1}", huwa = "\u{0647}\u{064F}\u{0648}\u{064E}"
        for context in [WordSimplifier.Context.keepGoing(into: huwa), .stop()] {
            XCTAssertTrue(alike(qul, context))
            XCTAssertFalse(alike("\u{0631}\u{064E}\u{0628}\u{0651}\u{0650}", context), "its shaddah is written out")
        }
        // خَيۡرٞ: a tanween is written out reading on, and gone at a stop.
        let khayr = "\u{062E}\u{064E}\u{064A}\u{06E1}\u{0631}\u{065E}"
        XCTAssertFalse(alike(khayr, .keepGoing(into: huwa)))
        XCTAssertTrue(alike(khayr, .stop()))
        // فِي: the same letters, and only the simple word's face gives the yaa its dots.
        let fii = "\u{0641}\u{0650}\u{064A}"
        XCTAssertFalse(alike(fii, .stop()))
        XCTAssertTrue(alike(fii, .stop(), dots: false))
        // A yaa inside a word has its dots in both.
        XCTAssertTrue(alike("\u{0628}\u{064E}\u{064A}\u{06E1}\u{0646}\u{064E}", .stop()))
    }

    /// Two spellings that look the same are in the same colors too, all through the Quran, so the word that
    /// stands for both is colored right for each.
    @MainActor
    func testDrawnAlikeIsColoredAlike() async throws {
        try await requireEveryRule()
        let natural = TajweedWordRule(category: .maddNatural, alias: nil)
        var seen = Set<String>(), counts = [0, 0, 0, 0], dotsOnly = 0, recolored: [String] = []
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let text = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
                for range in WordTokens.ranges(in: text) {
                    let word = (text as NSString).substring(with: range)
                    guard word.contains(where: \.isLetter) else { continue }
                    let next = TajweedStore.shared.wordReadInto(surah: surah.id, ayah: ayah.id, text: text, from: NSMaxRange(range)).text
                    var alike = [false, false]
                    for stopping in [false, true] {
                        let context: WordSimplifier.Context = stopping ? .stop() : .keepGoing(into: next)
                        let written = WordSimplifier.simplify(word, options: .asWritten, context: context)
                        let simple = WordSimplifier.simplify(word, options: all, context: context)
                        guard written.text == simple.text else { continue }
                        guard WordSimplifier.isDrawnAlike(written.text, simple.text, givesLastYaaDots: true) else {
                            dotsOnly += 1
                            continue
                        }
                        alike[stopping ? 1 : 0] = true
                        guard seen.insert("\(stopping) \(word) \(stopping ? "" : next)").inserted else { continue }
                        let painters = TajweedStore.shared.wordPainters(surah: surah.id, ayah: ayah.id, text: text,
                                                                        wordRange: range, stopping: stopping)
                        func worn(_ result: WordSimplifier.Result) -> [TajweedWordRule?] {
                            result.origins.map { $0?.rule(in: painters, longVowel: natural) }
                        }
                        if worn(written) != worn(simple) { recolored.append("\(surah.id):\(ayah.id) \(word) stop \(stopping)") }
                    }
                    counts[(alike[0] ? 1 : 0) + (alike[1] ? 2 : 0)] += 1
                }
            }
        }
        print("ALIKE neither \(counts[0]), going \(counts[1]), stop \(counts[2]), both \(counts[3]); dots only \(dotsOnly); recolored \(recolored.count): \(recolored.prefix(30).joined(separator: " | "))")
        XCTAssertTrue(recolored.isEmpty)
        XCTAssertGreaterThan(counts[3], 0)
    }

    // MARK: Tajweed colors, kept going and stopped on

    private func tokens(_ surah: Int, _ ayah: Int) throws -> (text: String, ranges: [NSRange]) {
        let entry = try XCTUnwrap(QuranData.shared.ayah(surah: surah, ayah: ayah))
        let text = entry.rawArabicText(surahId: surah, qiraahOverride: "")
        return (text, WordTokens.ranges(in: text))
    }

    /// The first word of an ayah that opens with `start`, sign by sign: a `String` compares whole letters, and
    /// a letter without its vowel is not the start of the one with it.
    private func token(_ surah: Int, _ ayah: Int, _ start: String) throws -> Int {
        let (text, ranges) = try tokens(surah, ayah)
        return try XCTUnwrap(ranges.firstIndex {
            (text as NSString).substring(with: $0).unicodeScalars.starts(with: start.unicodeScalars)
        })
    }

    private func requireEveryRule() async throws {
        await QuranData.shared.waitUntilLoaded()
        guard TajweedLegendCategory.allCases.allSatisfy(Settings.shared.isTajweedCategoryVisible) else {
            throw XCTSkip("a tajweed category is hidden in this simulator's settings")
        }
    }

    /// The rules on the simple word, by the letter that wears each.
    private func worn(_ surah: Int, _ ayah: Int, _ token: Int, stopping: Bool, startVowel: UInt32? = nil,
                      options: WordSimplifier.Options? = nil) throws -> [(letter: String, category: TajweedLegendCategory)] {
        let (text, ranges) = try tokens(surah, ayah)
        let word = (text as NSString).substring(with: ranges[token])
        let painters = TajweedStore.shared.wordPainters(surah: surah, ayah: ayah, text: text, wordRange: ranges[token],
                                                        stopping: stopping, startingHere: startVowel != nil)
        let result = WordSimplifier.simplify(word, options: options ?? all,
                                             context: stopping ? .stop(startVowel) : .keepGoing(startVowel))
        let units = Array(result.text.utf16)
        return result.origins.enumerated().compactMap { index, origin in
            guard let rule = origin?.rule(in: painters, longVowel: TajweedWordRule(category: .maddNatural, alias: nil)),
                  let scalar = UnicodeScalar(units[index]), scalar.properties.generalCategory == .otherLetter else { return nil }
            return (String(Character(scalar)), rule.category)
        }
    }

    /// Every sign of every word written out knows where it came from, whatever the switches.
    @MainActor
    func testEverySignHasItsOrigin() async throws {
        await QuranData.shared.waitUntilLoaded()
        var bare = all
        bare.shaddah = false
        bare.tanween = false
        var words = Set<String>()
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let text = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
                for range in WordTokens.ranges(in: text) { words.insert((text as NSString).substring(with: range)) }
            }
        }
        XCTAssertGreaterThan(words.count, 10_000)
        for word in words {
            for options in [all, bare, .asWritten] {
                for context in [WordSimplifier.Context.keepGoing(0x064E), .stop(0x064E)] {
                    let result = WordSimplifier.simplify(word, options: options, context: context)
                    XCTAssertEqual(result.origins.count, result.text.utf16.count, word)
                    XCTAssertTrue(result.origins.allSatisfy { $0.map { $0.slot < word.utf16.count } ?? true }, word)
                    XCTAssertEqual(result.changes.map(\.place), result.changes.map(\.place).sorted(), word)
                }
            }
            for beat in WordSimplifier.beats(word, startVowel: nil) {
                XCTAssertEqual(beat.origins.count, beat.arabic.utf16.count, word)
            }
        }
    }

    /// The colors are the reader's: kept going, any word but an ayah's last wears what it wears on the page,
    /// and an ayah's last word stopped on wears what it wears there, since the page reads it stopped on.
    @MainActor
    func testColorsAreTheReaders() async throws {
        try await requireEveryRule()
        for (surah, ayah) in [(1, 7), (2, 19), (2, 22), (2, 255), (20, 14), (36, 1), (78, 40), (112, 1), (114, 6)] {
            let (text, ranges) = try tokens(surah, ayah)
            for (index, range) in ranges.enumerated() {
                let isLast = index == ranges.count - 1
                let page = TajweedStore.shared.wordSteps(surah: surah, ayah: ayah, text: text, wordRange: range, painted: true).painters
                let own = TajweedStore.shared.wordPainters(surah: surah, ayah: ayah, text: text, wordRange: range, stopping: isLast)
                XCTAssertEqual(own, page, "\(surah):\(ayah) word \(index + 1)")
            }
        }
    }

    /// What a stop does to the colors. ٱلۡعَٰلَمِينَ (1:2) ends its ayah, so the page shows the madd that a stop
    /// makes; kept going it is two counts. يُنفِقُونَ and ٱلسَّمَآءِ go the other way about.
    @MainActor
    func testStoppingChangesTheColors() async throws {
        try await requireEveryRule()
        let last = try tokens(1, 2).ranges.count - 1
        XCTAssertTrue(try worn(1, 2, last, stopping: true).contains { $0.category == .maddSukoon })
        XCTAssertFalse(try worn(1, 2, last, stopping: false).contains { $0.category == .maddSukoon })
        // ٱلسَّمَآءِ (2:19): its own hamza keeps the madd long both ways, and nothing is left of the silent
        // laam or the connecting alif once they are not written.
        let sky = try token(2, 19, "\u{0671}\u{0644}\u{0633}\u{0651}")
        for stopping in [false, true] {
            let rules = try worn(2, 19, sky, stopping: stopping, startVowel: 0x064E)
            XCTAssertTrue(rules.contains { $0.letter == "\u{0627}" && $0.category == .maddConnected }, "\(rules)")
            XCTAssertFalse(rules.contains { [.lamShamsiyah, .hamzatWaslSilent].contains($0.category) }, "\(rules)")
        }
    }

    /// The noon a tanween hides is what wears the rule, not the letter it is written on. (كُفُوًا أَحَدٌ,
    /// 112:4: the noon is clear; هُدٗى لِّلۡمُتَّقِينَ, 2:2: it merges.)
    @MainActor
    func testTheNoonOfATanweenWearsItsRule() async throws {
        try await requireEveryRule()
        let huda = try token(2, 2, "\u{0647}\u{064F}\u{062F}")
        let going = try worn(2, 2, huda, stopping: false)
        XCTAssertTrue(going.contains { $0.letter == "\u{0646}" && $0.category == .idghamBilaGhunnah }, "\(going)")
        XCTAssertFalse(going.contains { $0.letter == "\u{062F}" && $0.category == .idghamBilaGhunnah }, "\(going)")
        let stopped = try worn(2, 2, huda, stopping: true)
        XCTAssertFalse(stopped.contains { $0.category == .idghamBilaGhunnah }, "\(stopped)")
    }

    /// خَلَقَ (96:2) kept going has nothing to bounce; stopped on, its qaaf does.
    @MainActor
    func testStoppedInTheMiddleOfAnAyah() async throws {
        try await requireEveryRule()
        let khalaqa = try token(96, 2, "\u{062E}\u{064E}\u{0644}\u{064E}\u{0642}")
        XCTAssertFalse(try worn(96, 2, khalaqa, stopping: false).contains { $0.category == .qalqalah })
        XCTAssertTrue(try worn(96, 2, khalaqa, stopping: true).contains { $0.letter == "\u{0642}" && $0.category == .qalqalah })
    }

    // MARK: Into the next word, and a stop before it

    private func readOn(_ word: String, into next: String, _ options: WordSimplifier.Options? = nil) -> WordSimplifier.Result {
        WordSimplifier.simplify(word, options: options ?? all, context: .keepGoing(into: next))
    }

    /// فِي ٱلۡأَرۡضِ (Abu, 2026-12-21: "if a vowel letter then a hamzatul wasl it's no longer silent right"): not read
    /// while reading on, a long vowel at a stop, and untouched before any other letter.
    func testLongVowelBeforeAConnectingAlif() {
        let fii = "\u{0641}\u{0650}\u{064A}", ard = "\u{0671}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}"
        XCTAssertEqual(readOn(fii, into: ard).text, "\u{0641}\u{0650}")
        XCTAssertEqual(readOn(fii, into: ard).changes.map(\.kind), [.longDropped])
        XCTAssertEqual(stopped(fii), fii)
        XCTAssertEqual(readOn(fii, into: "\u{0647}\u{064E}\u{0630}\u{064E}\u{0627}").text, fii)
        XCTAssertEqual(readOn(fii, into: ard, .asWritten).text, fii)
        // قَالُواْ ٱتَّخَذَ, and أَيُّهَا ٱلَّذِينَ.
        XCTAssertEqual(readOn("\u{0642}\u{064E}\u{0627}\u{0644}\u{064F}\u{0648}\u{0627}\u{0652}", into: "\u{0671}\u{062A}").text,
                       "\u{0642}\u{064E}\u{0627}\u{0644}\u{064F}")
        XCTAssertEqual(readOn("\u{0647}\u{064E}\u{0627}", into: "\u{0671}\u{0644}").text, "\u{0647}\u{064E}")
    }

    /// خَيۡرًا ٱلۡوَصِيَّةُ: -ranil. هُدٗى لِّلۡمُتَّقِينَ: hudal. سَمِيعُۢ بَصِيرٞ: -um. مِن رَّبِّهِمۡ: mir.
    func testTheEndOfAWordReadOn() {
        XCTAssertEqual(readOn("\u{0631}\u{064B}\u{0627}", into: "\u{0671}\u{0644}").text, "\u{0631}\u{064E}\u{0646}\u{0650}")
        let huda = "\u{0647}\u{064F}\u{062F}\u{0657}\u{0649}"
        XCTAssertEqual(readOn(huda, into: "\u{0644}\u{0651}\u{0650}").text, "\u{0647}\u{064F}\u{062F}\u{064E}\u{0644}\u{06E1}")
        XCTAssertEqual(stopped(huda), "\u{0647}\u{064F}\u{062F}\u{064E}\u{0649}")
        XCTAssertEqual(readOn("\u{0639}\u{064F}\u{06E2}", into: "\u{0628}\u{064E}").text, "\u{0639}\u{064F}\u{0645}\u{06E1}")
        let min = "\u{0645}\u{0650}\u{0646}"
        XCTAssertEqual(readOn(min, into: "\u{0631}\u{0651}\u{064E}").text, "\u{0645}\u{0650}\u{0631}\u{06E1}")
        XCTAssertEqual(readOn(min + "\u{06E2}", into: "\u{0628}\u{064E}").text, "\u{0645}\u{0650}\u{0645}\u{06E1}")
        // Hidden before a taa, it stays a noon.
        XCTAssertEqual(readOn(min, into: "\u{062A}\u{064E}").text, min)
        var apart = all
        apart.merged = false
        XCTAssertEqual(readOn(min, into: "\u{0631}\u{0651}\u{064E}", apart).text, min)
        // أَرَدتُّمۡ and أَنۢبِئۡ, inside a word.
        XCTAssertEqual(simple("\u{0631}\u{064E}\u{062F}\u{062A}\u{0651}\u{064F}\u{0645}\u{06E1}"),
                       "\u{0631}\u{064E}\u{062A}\u{06E1}\u{062A}\u{064F}\u{0645}\u{06E1}")
        XCTAssertEqual(simple("\u{0623}\u{064E}\u{0646}\u{06E2}\u{0628}\u{0650}\u{0626}\u{06E1}"),
                       "\u{0623}\u{064E}\u{0645}\u{06E1}\u{0628}\u{0650}\u{0626}\u{06E1}")
    }

    /// A stop that ends on a long vowel: هُوَ is huu, يُحۡيِۦ and يُحۡيِ ٱلۡأَرۡضَ are yuHyii, تَلۡوُۥٓاْ is talwuu; and one that does
    /// not: عَصَواْ وَّكَانُواْ ends on a soft waaw, تِلۡقَآيِٕ on its hamza.
    func testStopsOnWaawAndYaa() {
        XCTAssertEqual(stopped("\u{0647}\u{064F}\u{0648}\u{064E}"), "\u{0647}\u{064F}\u{0648}")
        let yuhyi = "\u{064A}\u{064F}\u{062D}\u{06E1}\u{064A}\u{0650}"
        XCTAssertEqual(stopped(yuhyi + "\u{06E6}"), yuhyi + "\u{064A}")
        XCTAssertEqual(stopped(yuhyi), yuhyi + "\u{064A}")
        XCTAssertEqual(WordSimplifier.beats(yuhyi, startVowel: nil).map(\.latin), ["yuḥ", "yī"])
        // يُؤۡتِ ٱللَّهُ and ٱلۡوَحۡيِ keep to their spelling.
        XCTAssertEqual(stopped("\u{0624}\u{06E1}\u{062A}\u{0650}"), "\u{0624}\u{06E1}\u{062A}\u{06E1}")
        XCTAssertEqual(stopped("\u{0648}\u{064E}\u{062D}\u{06E1}\u{064A}\u{0650}"), "\u{0648}\u{064E}\u{062D}\u{06E1}\u{064A}\u{06E1}")
        let talwuu = "\u{062A}\u{064E}\u{0644}\u{06E1}\u{0648}\u{064F}"
        XCTAssertEqual(stopped(talwuu + "\u{06E5}\u{0653}\u{0627}\u{0652}"), talwuu + "\u{0648}")
        let asaw = "\u{0639}\u{064E}\u{0635}\u{064E}\u{0648}"
        XCTAssertEqual(stopped(asaw + "\u{0627}\u{0652}"), asaw + "\u{06E1}")
        XCTAssertEqual(stopped("\u{0642}\u{064E}\u{0627}\u{0653}\u{064A}\u{0655}\u{0650}"), "\u{0642}\u{064E}\u{0627}\u{0653}\u{064A}\u{0655}\u{06E1}")
        // سُجَّدٗاۤ, under the line of a sajdah.
        XCTAssertEqual(stopped("\u{062F}\u{0657}\u{0627}\u{06E4}"), "\u{062F}\u{064E}\u{0627}")
    }

    /// Every word of the Quran, as it stands in its ayah, stopped on.
    ///
    /// Its colors say what its spelling says: the ending madd wears its color wherever the simplifier finds a long
    /// vowel or a soft letter before the last, and a long vowel that ends the word is two counts, the one dropped
    /// before a connecting alif included.
    @MainActor
    func testEveryStopInTheQuran() async throws {
        try await requireEveryRule()
        let natural = TajweedWordRule(category: .maddNatural, alias: nil)
        var seen = Set<String>(), counts: [String: Int] = [:], faults: [String: [String]] = [:]
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let text = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
                for range in WordTokens.ranges(in: text) {
                    let word = (text as NSString).substring(with: range)
                    guard word.contains(where: \.isLetter) else { continue }
                    let next = TajweedStore.shared.wordReadInto(surah: surah.id, ayah: ayah.id, text: text, from: NSMaxRange(range)).text
                    let place = "\(surah.id):\(ayah.id) \(word) \(next)"
                    let going = WordSimplifier.simplify(word, options: all, context: .keepGoing(into: next))
                    for change in going.changes { counts["\(change.kind)", default: 0] += 1 }
                    // Next to a connecting alif no word is left ending on a letter with no vowel.
                    if next.unicodeScalars.first?.value == 0x0671, let end = going.text.unicodeScalars.last,
                       word.unicodeScalars.contains(where: { (0x064B...0x0650).contains($0.value) }),
                       ![0x064E, 0x064F, 0x0650].contains(end.value) {
                        faults["ends on no vowel before a connecting alif", default: []].append(place)
                    }
                    guard seen.insert(word).inserted else { continue }
                    let stop = WordSimplifier.simplify(word, options: all, context: .stop())
                    for change in stop.changes { counts["\(change.kind)", default: 0] += 1 }
                    let painters = TajweedStore.shared.wordPainters(surah: surah.id, ayah: ayah.id, text: text, wordRange: range,
                                                                    stopping: true, startingHere: true)
                    let rules = stop.origins.map { $0?.rule(in: painters, longVowel: natural) }
                    // The aa of Allah's name is not written, so it has no letter to color.
                    let isHisName = WordSimplifier.held(atStopOf: word) == .longVowel && word.unicodeScalars.filter({
                        $0.properties.generalCategory == .otherLetter }).suffix(3).map(\.value) == [0x0644, 0x0644, 0x0647]
                    let held = WordSimplifier.held(atStopOf: word) != nil && !isHisName
                    if held != rules.contains(where: { $0?.category == .maddSukoon }) {
                        faults[held ? "held and not painted" : "painted and not held", default: []].append(place)
                    }
                    if let end = stop.text.unicodeScalars.last, [0x0627, 0x0648, 0x064A, 0x0649].contains(end.value),
                       word.unicodeScalars.contains(where: { (0x064B...0x0650).contains($0.value) }), rules.last.flatMap({ $0 }) == nil {
                        faults["a long vowel at the end with no color", default: []].append(place)
                    }
                    if stop.text.unicodeScalars.last.map({ (0x064B...0x0650).contains($0.value) }) == true {
                        faults["stops on a vowel", default: []].append(place)
                    }
                }
            }
        }
        print("STOPS \(seen.count) \(counts.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
        for (fault, places) in faults { print("FAULT \(fault) \(places.count): \(places.prefix(40).joined(separator: " | "))") }
        XCTAssertTrue(faults.isEmpty)
    }

    /// The four paints of a word in the longest ayah (2:282), cold: they are worked out as the page opens.
    @MainActor
    func testTheFourPaintsAreQuick() async throws {
        await QuranData.shared.waitUntilLoaded()
        let (text, ranges) = try tokens(2, 282)
        _ = TajweedStore.shared.wordPainters(surah: 2, ayah: 282, text: text, wordRange: ranges[3], stopping: false)
        let start = CFAbsoluteTimeGetCurrent()
        for (stopping, starting) in [(false, false), (true, false), (false, true), (true, true)] {
            _ = TajweedStore.shared.wordPainters(surah: 2, ayah: 282, text: text, wordRange: ranges[100],
                                                 stopping: stopping, startingHere: starting)
        }
        let spent = CFAbsoluteTimeGetCurrent() - start
        print("FOUR PAINTS 2:282 \(Int(spent * 1000)) ms")
        XCTAssertLessThan(spent, 1)
    }

    // MARK: Alone, into the next word, stopped on

    private func latins(_ word: String, into next: String) -> [String?] {
        [WordSimplifier.latin(WordSimplifier.alone(word), context: .keepGoing()),
         WordSimplifier.latin(word, context: .keepGoing(into: next)),
         WordSimplifier.latin(word, context: .stop())]
    }

    /// Where Keep Going and Stop Here part is marked in both words (Abu, 2026-12-30: "more underline for simple mode, like
    /// difference between stop here and keep going, different color obviously").
    func testKeepGoingAndStopHerePart() {
        func parted(_ word: String, options: WordSimplifier.Options = .init()) -> (on: [String], stop: [String]) {
            let on = WordSimplifier.simplify(word, options: options, context: .keepGoing())
            let stop = WordSimplifier.simplify(word, options: options, context: .stop())
            let marks = WordSimplifier.parted(on, stop)
            func letters(_ text: String, _ ranges: [NSRange]) -> [String] { ranges.map { (text as NSString).substring(with: $0) } }
            return (letters(on.text, marks.one), letters(stop.text, marks.other))
        }
        for word in ["\u{0645}\u{0651}\u{064E}\u{0631}\u{064E}\u{0636}\u{065E}", "\u{0642}\u{064E}\u{062F}\u{0650}\u{064A}\u{0631}\u{064C}",
                     "\u{0631}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{0629}\u{064B}"] {
            for options in [WordSimplifier.Options(), .asWritten] {
                let marks = parted(word, options: options)
                XCTAssertFalse(marks.on.isEmpty, word)
                XCTAssertFalse(marks.stop.isEmpty, "both words show the place: \(word)")
            }
        }
        // A word that ends on a letter at rest is read the same either way.
        let same = parted("\u{0642}\u{064F}\u{0644}\u{06E1}")
        XCTAssertTrue(same.on.isEmpty && same.stop.isEmpty)
    }

    /// The two ways and the accent are three colors, whatever the accent.
    @MainActor
    func testTheWaysColorsKeepApartFromTheAccent() {
        func hue(_ color: Color, _ style: UIUserInterfaceStyle) -> CGFloat {
            var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style)).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
            return h
        }
        func apart(_ one: CGFloat, _ other: CGFloat) -> CGFloat { min(abs(one - other), 1 - abs(one - other)) }
        for accent in AccentColor.allCases {
            let ways = WordSimplePage.wayColors(beside: accent.color)
            for style in [UIUserInterfaceStyle.light, .dark] {
                XCTAssertGreaterThan(apart(hue(ways.keepGoing, style), hue(ways.stop, style)), 0.12, "\(accent)")
            }
        }
    }

    /// Abu, 2026-12-22: "khayrul and khayrun get what I'm saying?"
    func testAloneAndIntoTheNextWord() {
        let khayr = "\u{062E}\u{064E}\u{064A}\u{06E1}\u{0631}\u{065E}", lakum = "\u{0644}\u{0651}\u{064E}\u{0643}\u{064F}\u{0645}\u{06E1}"
        XCTAssertEqual(WordSimplifier.alone(khayr), "\u{062E}\u{064E}\u{064A}\u{06E1}\u{0631}\u{064C}")
        XCTAssertEqual(latins(khayr, into: lakum), ["khayrun", "khayrul", "khayr"])
        XCTAssertEqual(WordSimplifier.juncture(khayr, into: lakum), .merges)
        // The next word as it is read there: its shaddah is the merge's, written in the word before.
        XCTAssertEqual(WordSimplifier.simplify(lakum, options: all, context: .readInto(.merged)).text, "\u{0644}\u{064E}\u{0643}\u{064F}\u{0645}\u{06E1}")
        XCTAssertEqual(WordSimplifier.latin(lakum, context: .readInto(.merged)), "lakum")

        // فِي ٱلۡأَرۡضِ: fī, fi lʾarḍi.
        let fii = "\u{0641}\u{0650}\u{064A}", ard = "\u{0671}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}"
        XCTAssertEqual(latins(fii, into: ard), ["fī", "fi", "fī"])
        XCTAssertEqual(WordSimplifier.latin(ard, context: .readInto(.joined)), "lʾarḍi")

        // مِنۢ بَعۡدِ: min, mim, min. And عَوَانُۢ بَيۡنَ (2:68), a tanween on a noon.
        let minn = "\u{0645}\u{0650}\u{0646}\u{06E2}", ba = "\u{0628}\u{064E}\u{0639}\u{06E1}\u{062F}\u{0650}"
        XCTAssertEqual(latins(minn, into: ba), ["min", "mim", "min"])
        let awaan = "\u{0639}\u{064E}\u{0648}\u{064E}\u{0627}\u{0646}\u{064F}\u{06E2}"
        XCTAssertEqual(latins(awaan, into: ba), ["ʿawānun", "ʿawānum", "ʿawān"])
        XCTAssertEqual(WordSimplifier.simplify(awaan, options: .asWritten, context: .stop()).text,
                       "\u{0639}\u{064E}\u{0648}\u{064E}\u{0627}\u{0646}\u{06E1}")

        // قَالُوٓاْ إِنَّا: stretched only for the hamza after it.
        let qaaluu = "\u{0642}\u{064E}\u{0627}\u{0644}\u{064F}\u{0648}\u{0653}\u{0627}\u{0652}", inna = "\u{0625}\u{0650}\u{0646}\u{0651}\u{064E}\u{0627}"
        XCTAssertEqual(WordSimplifier.juncture(qaaluu, into: inna), .stretches)
        XCTAssertFalse(WordSimplifier.alone(qaaluu).unicodeScalars.contains("\u{0653}"))
        // حِطَّةٞ نَّغۡفِرۡ (2:58): a noon into a noon, merged though it is spelled the same.
        let hittah = "\u{062D}\u{0650}\u{0637}\u{0651}\u{064E}\u{0629}\u{065E}", naghfir = "\u{0646}\u{0651}\u{064E}\u{063A}\u{06E1}\u{0641}\u{0650}\u{0631}\u{06E1}"
        XCTAssertEqual(WordSimplifier.juncture(hittah, into: naghfir), .merges)
        // خَلَقَ لَكُم: nothing is done to it.
        XCTAssertEqual(WordSimplifier.juncture("\u{062E}\u{064E}\u{0644}\u{064E}\u{0642}\u{064E}", into: lakum), .plain)
    }

    /// ٱلۡأٓخِرَةِ: the hamza and the long aa the mushaf writes on one alif, apart, as they are read (Abu, 2026-12-10:
    /// "الأخرة is ال ءا خرة"), the madd's color on the alif alone.
    @MainActor
    func testHamzaAndLongAlif() async throws {
        try await requireEveryRule()
        let word = "\u{0671}\u{0644}\u{06E1}\u{0623}\u{0653}\u{062E}\u{0650}\u{0631}\u{064E}\u{0629}\u{0650}"
        let result = WordSimplifier.simplify(word, options: all, context: .stop(0x064E))
        XCTAssertTrue(result.text.contains("\u{0621}\u{064E}\u{0627}"), result.text)
        XCTAssertEqual(WordSimplifier.latin(word, context: .stop(0x064E)), "alʾākhirah")
        XCTAssertEqual(WordSimplifier.beats(word, startVowel: 0x064E).map(\.latin), ["al", "ʾā", "khi", "rah"])
        // شَيۡءٌ: the hamza joins to nothing, so no line is drawn to it.
        XCTAssertFalse(WordSimplifier.beats("\u{0634}\u{064E}\u{064A}\u{06E1}\u{0621}\u{064E}\u{0644}\u{064E}", startVowel: nil).contains { $0.arabic.contains("\u{0640}\u{0621}") || $0.arabic.hasSuffix("\u{06E1}\u{0640}") })
        // ٱلۡـَٰٔنَ and يَسۡـَٔلُونَ: a hamza on the line is read.
        XCTAssertEqual(WordSimplifier.latin("\u{0671}\u{0644}\u{06E1}\u{0640}\u{064E}\u{0670}\u{0654}\u{0646}\u{064E}", context: .keepGoing(0x064E)), "alʾāna")
        XCTAssertEqual(WordSimplifier.latin("\u{064A}\u{064E}\u{0633}\u{06E1}\u{0640}\u{064E}\u{0654}\u{0644}\u{064F}\u{0648}\u{0646}\u{064E}", context: .keepGoing()), "yasʾalūna")
        // Four words written their own way: مَجۡر۪ىٰهَا, نُـۨجِي, فَٱدَّٰرَٰءۡتُمۡ and لِيَسُـُٔواْ.
        for (surah, ayah, start, latin) in [(11, 41, "\u{0645}\u{064E}\u{062C}\u{06E1}\u{0631}", "majrēhā"), (21, 88, "\u{0646}\u{064F}\u{0640}", "nunjī"),
                                            (2, 72, "\u{0641}\u{064E}\u{0671}\u{062F}", "faddāraʾtum"), (17, 7, "\u{0644}\u{0650}\u{064A}\u{064E}\u{0633}\u{064F}", "liyasūʾū")] {
            let (text, ranges) = try tokens(surah, ayah)
            let word = (text as NSString).substring(with: ranges[try token(surah, ayah, start)])
            XCTAssertEqual(WordSimplifier.latin(word, context: .keepGoing()), latin, WordSimplifier.simplify(word, options: all).text)
        }
        // 2:94 ٱلدَّارُ ٱلۡأٓخِرَةُ.
        let index = try token(2, 94, "\u{0671}\u{0644}\u{06E1}\u{0623}\u{0653}\u{062E}")
        let rules = try worn(2, 94, index, stopping: false)
        XCTAssertTrue(rules.contains { $0.letter == "\u{0627}" && $0.category == .maddNatural }, "\(rules)")
        XCTAssertFalse(rules.contains { $0.letter == "\u{0621}" }, "\(rules)")
    }

    /// What follows an ayah's last word: the next ayah, the basmalah of the next surah, and for al-Anfaal the
    /// first word of At-Tawbah, which has none.
    @MainActor
    func testWhatAnAyahIsReadInto() async throws {
        await QuranData.shared.waitUntilLoaded()
        func after(_ surah: Int, _ ayah: Int) throws -> TajweedStore.NextWord {
            let (text, ranges) = try tokens(surah, ayah)
            return TajweedStore.shared.wordReadInto(surah: surah, ayah: ayah, text: text, from: NSMaxRange(try XCTUnwrap(ranges.last)))
        }
        XCTAssertEqual(try after(112, 1).place, .nextAyah)
        XCTAssertEqual(try after(112, 4), TajweedStore.NextWord(text: "بِسۡمِ", place: .basmalah))
        XCTAssertEqual(try after(114, 6).place, .basmalah)
        XCTAssertEqual(try after(8, 75).place, .nextSurah)
        XCTAssertTrue(try after(8, 75).text.unicodeScalars.starts(with: "\u{0628}\u{064E}\u{0631}".unicodeScalars))
    }

    /// Every word of the Quran, alone, read on and stopped on: whenever the next word changes how it is written or
    /// colored, the page can say what it did, and when nothing is said, nothing changes.
    @MainActor
    func testEveryJunctureInTheQuran() async throws {
        try await requireEveryRule()
        let natural = TajweedWordRule(category: .maddNatural, alias: nil)
        var counts: [String: Int] = [:], faults: [String: [String]] = [:], seen = Set<String>(), rows = [0, 0, 0, 0]
        var odd: [String: Int] = [:]
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let text = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
                let latin = WordByWordStore.shared.transliterations(surah: surah.id, ayah: ayah.id) ?? []
                for (index, range) in WordTokens.ranges(in: text).enumerated() {
                    let word = (text as NSString).substring(with: range)
                    guard word.contains(where: \.isLetter) else { continue }
                    let next = TajweedStore.shared.wordReadInto(surah: surah.id, ayah: ayah.id, text: text, from: NSMaxRange(range)).text
                    guard seen.insert(word + " " + next).inserted else { continue }
                    let place = "\(surah.id):\(ayah.id) \(word) \(next)"
                    let alone = WordSimplifier.alone(word), juncture = WordSimplifier.juncture(word, into: next)
                    counts["\(juncture)", default: 0] += 1

                    let before = (text as NSString).substring(to: range.location)
                    let aloneText = before + alone + " " + WordSimplifier.neutralNext(after: alone)
                    let aloneRange = NSRange(location: range.location, length: alone.utf16.count)
                    func drafts(_ options: WordSimplifier.Options) -> [String] {
                        [(alone, WordSimplifier.Context.keepGoing(), aloneText, aloneRange, false),
                         (word, .keepGoing(into: next), text, range, false), (word, .stop(), text, range, true)].map { source, context, passage, place, stopping in
                            let result = WordSimplifier.simplify(source, options: options, context: context)
                            let painters = TajweedStore.shared.wordPainters(surah: surah.id, ayah: ayah.id, text: passage,
                                                                            wordRange: place, stopping: stopping)
                            return result.text + "|" + result.origins.map { $0?.rule(in: painters, longVowel: natural).map { "\($0.category)" } ?? "-" }.joined(separator: ",")
                        }
                    }
                    let written = drafts(.asWritten), simple = drafts(all)
                    let changes = written[0] != written[1] || simple[0] != simple[1]
                    if changes, juncture == .plain { faults["changed and nothing said", default: []].append(place + " \(written[0]) \(written[1])") }
                    if !changes, juncture != .plain { faults["said and nothing changed: \(juncture)", default: []].append(place) }
                    let stopIsAlone = written[0] == written[2] && simple[0] == simple[2]
                    let stopIsGoing = written[1] == written[2] && simple[1] == simple[2]
                    rows[juncture == .plain ? (stopIsGoing ? 1 : 2) : stopIsAlone ? 2 : 3] += 1
                    if juncture != .plain, stopIsGoing { faults["read on as stopped", default: []].append(place) }

                    // The spelling of its sounds, against the word by word pack's own.
                    if latin.indices.contains(index), let own = WordSimplifier.latin(alone, context: .keepGoing()) {
                        let pack = Self.plain(latin[index], word), mine = Self.plain(own, word)
                        if pack != mine { odd["\(word) pack \(pack) mine \(mine)", default: 0] += 1 }
                    }
                    if juncture == .merges, let own = WordSimplifier.latin(word, context: .keepGoing(into: next)),
                       let into = WordSimplifier.latin(next, context: .readInto(.merged)), own.last != into.first,
                       !["th", "sh", "dh", "kh", "gh"].contains(where: into.hasPrefix) {
                        faults["merged into another letter", default: []].append(place + " \(own) \(into)")
                    }
                }
            }
        }
        print("JUNCTURES \(seen.count) \(counts.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")); rows 1: \(rows[1]), 2: \(rows[2]), 3: \(rows[3])")
        print("LATIN odd \(odd.count): \(odd.sorted { $0.value > $1.value }.prefix(400).map(\.key).joined(separator: " ; "))")
        for (fault, places) in faults { print("FAULT \(fault) \(places.count): \(places.prefix(30).joined(separator: " ; "))") }
        XCTAssertTrue(faults.isEmpty)
    }

    /// A spelling of sounds with its style taken off, to compare two of them: doubled letters once, the laam of
    /// al- before a sun letter gone, the vowel a word is started on and the length of a last vowel left out.
    private static func plain(_ latin: String, _ word: String) -> String {
        var out = latin.lowercased()
        for (from, to) in [("ā", "aa"), ("ī", "ii"), ("ū", "uu"), ("ḥ", "h"), ("ṣ", "s"), ("ḍ", "d"), ("ṭ", "t"), ("ẓ", "dh"), ("ʿ", ""), ("ʾ", ""),
                           ("'", ""), ("ʼ", ""), ("’", ""), ("-", ""), ("ẓ", "dh"), ("z̧", "dh")] {
            out = out.replacingOccurrences(of: from, with: to)
        }
        if word.hasPrefix("\u{0671}"), let first = out.first, "aiu".contains(first) { out.removeFirst() }
        for (pattern, with) in [("(th|sh|dh|kh|gh)\\1", "$1"), ("([^aiu])\\1", "$1"), ("^(w?a?[bk]?[aiu]?|f?a?|li)l(?=(th|sh|dh|[tdrzsn])[aiu])", "$1"),
                                ("aa(?=h[aiu]*$)", "a"), ("([aiu])\\1$", "$1"), ("^(wa|fa|bi|ka|la|li|ta|a)[aiu](?=[^aiu])", "$1"),
                                ("on$", "un"), ("nb", "mb"), ("aa(?=(t|h)[aiu]n?$)", "a")] {
            out = out.replacingOccurrences(of: pattern, with: with, options: .regularExpression)
        }
        return out
    }

    // MARK: Letters card

    /// بِسۡمِ: start, middle, end.
    func testLetterPositions() {
        let letters = WordLetterBreakdown.letters(of: "\u{0628}\u{0650}\u{0633}\u{06E1}\u{0645}\u{0650}")
        XCTAssertEqual(letters.map(\.position), [.start, .middle, .end])
        XCTAssertEqual(letters.map(\.name), ["bāʾ", "sīn", "mīm"])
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
