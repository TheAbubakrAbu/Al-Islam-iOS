import SwiftUI
import XCTest
@testable import iPhone

/// The Qiraat Explorer's place builder (QiraatPlace.swift): how one Hafs ayah is cut into SITES, the
/// words some riwayah reads differently, and who reads each one how.
final class QiraatPlaceTests: XCTestCase {

    private let warsh = Settings.Riwayah.warsh
    private let qalun = Settings.Riwayah.qaloon
    private let duri = Settings.Riwayah.duri

    /// A riwayah's change against Hafs, flagged by hand: `word` are word-level token indices on each
    /// side, `letter` the letter-level ones (Every Difference only).
    private func change(hafs: String, riwayah: String,
                        wordHafs: Set<Int> = [], wordRiwayah: Set<Int> = [],
                        letterHafs: Set<Int> = [], letterRiwayah: Set<Int> = []) -> QiraatChange {
        QiraatChange(hafsText: hafs, riwayahText: riwayah, diff: QiraatWordDiff.compare(hafs: hafs, riwayah: riwayah),
                     hafsWords: wordHafs.union(letterHafs).sorted(), riwayahWords: wordRiwayah.union(letterRiwayah).sorted(),
                     hafsWordLevel: wordHafs, riwayahWordLevel: wordRiwayah, hafsWordsByAyah: [:])
    }

    private func side(_ tag: String, _ change: QiraatChange, base: Int = 0) -> QiraatPlaceSide {
        QiraatPlaceSide(tag: tag, resolved: ResolvedQiraahText(text: change.riwayahText, ownNumber: nil, mergedSpan: nil),
                        change: change, hafsBase: base)
    }

    private func sites(_ hafs: String, _ sides: [QiraatPlaceSide], every: Bool = false) -> [QiraatSite] {
        QiraatPlaceBuilder.sites(hafsTokens: QiraatWordDiff.tokens(of: hafs), sides: sides, everyDifference: every)
    }

    private func place(_ hafs: String, _ sides: [QiraatPlaceSide], every: Bool = false) -> QiraatPlace {
        let tokens = QiraatWordDiff.tokens(of: hafs)
        let built = sites(hafs, sides, every: every)
        let tints = QiraatPlaceBuilder.tints(hafsText: hafs, hafsTokens: tokens, sides: sides, sites: built)
        return QiraatPlace(surah: 112, hafsAyah: 1, everyDifference: every, hafsText: hafs, hafsTokens: tokens,
                           english: "", sides: sides, sites: built, audioTags: [], hasReference: false,
                           hafsTint: tints.hafs, riwayahTints: tints.riwayah)
    }

    private func text(_ string: String, _ range: NSRange) -> String {
        (string as NSString).substring(with: range)
    }

    private func texts(_ string: String, _ ranges: [NSRange]?) -> [String]? {
        ranges?.map { text(string, $0) }
    }

    // قل هو الله احد, and the same with هي for هو
    private let hafs = "\u{0642}\u{0644} \u{0647}\u{0648} \u{0627}\u{0644}\u{0644}\u{0647} \u{0627}\u{062D}\u{062F}"
    private let replaced = "\u{0642}\u{0644} \u{0647}\u{064A} \u{0627}\u{0644}\u{0644}\u{0647} \u{0627}\u{062D}\u{062F}"

    /// One word read another way by two riwayat, as Hafs by a third: one site, two readings, the
    /// riwayat in the classical order.
    func testReplacementIsOneSiteWithTwoReadings() throws {
        let changed = change(hafs: hafs, riwayah: replaced, wordHafs: [1], wordRiwayah: [1])
        let alike = change(hafs: hafs, riwayah: hafs)
        let result = sites(hafs, [side(qalun, changed), side(duri, alike), side(warsh, changed)])

        XCTAssertEqual(result.count, 1)
        let site = try XCTUnwrap(result.first)
        XCTAssertEqual(site.range, 1...1)
        XCTAssertEqual(site.readings.count, 2)
        XCTAssertEqual(site.readings[0].text, "\u{0647}\u{0648}")
        XCTAssertEqual(site.readings[0].tags, ["", duri])
        XCTAssertTrue(site.readings[0].isHafs)
        XCTAssertEqual(site.readings[1].text, "\u{0647}\u{064A}")
        XCTAssertEqual(site.readings[1].tags, [warsh, qalun])
        XCTAssertEqual(site.changedHafs[warsh], [1])
        XCTAssertEqual(site.changedRiwayah[qalun], [1])
        XCTAssertNil(site.changedHafs[duri])
    }

    /// A word the riwayah adds (تجري من تحتها) is shown with the words either side of it.
    func testAddedWordTakesItsNeighbors() throws {
        let hafs = "\u{062A}\u{062C}\u{0631}\u{064A} \u{062A}\u{062D}\u{062A}\u{0647}\u{0627} \u{0627}\u{0644}\u{0627}\u{0646}\u{0647}\u{0627}\u{0631}"
        let riwayah = "\u{062A}\u{062C}\u{0631}\u{064A} \u{0645}\u{0646} \u{062A}\u{062D}\u{062A}\u{0647}\u{0627} \u{0627}\u{0644}\u{0627}\u{0646}\u{0647}\u{0627}\u{0631}"
        let result = sites(hafs, [side(warsh, change(hafs: hafs, riwayah: riwayah, wordRiwayah: [1]))])

        let site = try XCTUnwrap(result.first)
        XCTAssertEqual(site.range, 0...1)
        XCTAssertEqual(site.readings[0].text, "\u{062A}\u{062C}\u{0631}\u{064A} \u{062A}\u{062D}\u{062A}\u{0647}\u{0627}")
        XCTAssertEqual(site.readings[1].text, "\u{062A}\u{062C}\u{0631}\u{064A} \u{0645}\u{0646} \u{062A}\u{062D}\u{062A}\u{0647}\u{0627}")
        XCTAssertEqual(site.changedHafs[warsh], [], "an added word changes no Hafs word")
        XCTAssertEqual(site.changedRiwayah[warsh], [1])
    }

    /// A word the riwayah drops (فان الله الغني for فان الله هو الغني) is shown with its neighbors,
    /// but only the dropped word is tinted in the Hafs ayah.
    func testDroppedWordTakesItsNeighborsButTintsAlone() throws {
        let hafs = "\u{0641}\u{0627}\u{0646} \u{0627}\u{0644}\u{0644}\u{0647} \u{0647}\u{0648} \u{0627}\u{0644}\u{063A}\u{0646}\u{064A}"
        let riwayah = "\u{0641}\u{0627}\u{0646} \u{0627}\u{0644}\u{0644}\u{0647} \u{0627}\u{0644}\u{063A}\u{0646}\u{064A}"
        let result = sites(hafs, [side(warsh, change(hafs: hafs, riwayah: riwayah, wordHafs: [2]))])

        let site = try XCTUnwrap(result.first)
        XCTAssertEqual(site.range, 1...3)
        XCTAssertEqual(site.readings[1].text, "\u{0627}\u{0644}\u{0644}\u{0647} \u{0627}\u{0644}\u{063A}\u{0646}\u{064A}")
        XCTAssertEqual(site.changedHafs[warsh], [2])
    }

    /// A word the print flags only for one letter's vowel counts under Every Difference alone.
    func testLetterLevelChangeNeedsEveryDifference() {
        let hafs = "\u{0645}\u{064E}\u{0644}\u{0650}\u{0643}\u{0650} \u{064A}\u{0648}\u{0645}"   // مَلِكِ يوم
        let riwayah = "\u{0645}\u{064E}\u{0644}\u{0650}\u{0643}\u{064F} \u{064A}\u{0648}\u{0645}" // مَلِكُ يوم
        let flagged = change(hafs: hafs, riwayah: riwayah, letterHafs: [0], letterRiwayah: [0])
        XCTAssertEqual(flagged.diff.pairs[0], 0, "the two forms fold alike, so they pair")

        XCTAssertTrue(sites(hafs, [side(warsh, flagged)], every: false).isEmpty)
        let every = sites(hafs, [side(warsh, flagged)], every: true)
        XCTAssertEqual(every.count, 1)
        XCTAssertEqual(every.first?.readings.last?.text, "\u{0645}\u{064E}\u{0644}\u{0650}\u{0643}\u{064F}")
    }

    /// A riwayah that joins two Hafs ayahs is diffed over the joined span: the place for the second
    /// ayah reads its sites in that ayah's own token numbers.
    func testJoinedSpanUsesTheAyahsOwnTokens() throws {
        let first = "\u{0642}\u{0644} \u{0647}\u{0648} \u{0627}\u{0644}\u{0644}\u{0647} \u{0627}\u{062D}\u{062F}"
        let second = "\u{0627}\u{0644}\u{0644}\u{0647} \u{0627}\u{0644}\u{0635}\u{0645}\u{062F}"
        let riwayah = first + " \u{0627}\u{0644}\u{0644}\u{0647} \u{0635}\u{0645}\u{062F}"
        let joined = change(hafs: first + " " + second, riwayah: riwayah, wordHafs: [5], wordRiwayah: [5])
        let result = sites(second, [side(warsh, joined, base: 4)])

        let site = try XCTUnwrap(result.first)
        XCTAssertEqual(site.range, 1...1)
        XCTAssertEqual(site.readings[0].text, "\u{0627}\u{0644}\u{0635}\u{0645}\u{062F}")
        XCTAssertEqual(site.readings[1].text, "\u{0635}\u{0645}\u{062F}")
    }

    // كتب علم نزل فعل
    private let four = "\u{0643}\u{062A}\u{0628} \u{0639}\u{0644}\u{0645} \u{0646}\u{0632}\u{0644} \u{0641}\u{0639}\u{0644}"

    /// Two riwayat changing overlapping runs of words share one site, each read over all of it.
    func testOverlappingChangesShareOneSite() throws {
        let both = "\u{0643}\u{062A}\u{0628} \u{0639}\u{0644}\u{0645}\u{0648} \u{0646}\u{0632}\u{0644}\u{0648} \u{0641}\u{0639}\u{0644}"
        let one = "\u{0643}\u{062A}\u{0628} \u{0639}\u{0644}\u{0645} \u{0627}\u{0646}\u{0632}\u{0644} \u{0641}\u{0639}\u{0644}"
        let result = sites(four, [
            side(warsh, change(hafs: four, riwayah: both, wordHafs: [1, 2], wordRiwayah: [1, 2])),
            side(duri, change(hafs: four, riwayah: one, wordHafs: [2], wordRiwayah: [2])),
        ])

        XCTAssertEqual(result.count, 1)
        let site = try XCTUnwrap(result.first)
        XCTAssertEqual(site.range, 1...2)
        XCTAssertEqual(site.readings.count, 3)
        XCTAssertEqual(site.reading(of: duri)?.text, "\u{0639}\u{0644}\u{0645} \u{0627}\u{0646}\u{0632}\u{0644}")
        XCTAssertEqual(site.changedRiwayah[duri], [2], "only the word it changes is tinted")
    }

    /// A gap that does not count under the tier (a silah, say) earns no card of its own, but it still
    /// widens a card it cuts through, and inside that card its riwayah is shown as it reads.
    func testUncountedGapWidensTheSite() throws {
        let silah = "\u{0643}\u{062A}\u{0628} \u{0639}\u{0644}\u{0645}\u{0648} \u{0646}\u{0632}\u{0644}\u{0648} \u{0641}\u{0639}\u{0644}"
        let one = "\u{0643}\u{062A}\u{0628} \u{0639}\u{0644}\u{0645} \u{0627}\u{0646}\u{0632}\u{0644} \u{0641}\u{0639}\u{0644}"
        let silahSide = side(warsh, change(hafs: four, riwayah: silah, letterHafs: [1, 2], letterRiwayah: [1, 2]))
        XCTAssertTrue(sites(four, [silahSide]).isEmpty, "letter level alone earns no card with Every Difference off")

        let result = sites(four, [silahSide, side(duri, change(hafs: four, riwayah: one, wordHafs: [2], wordRiwayah: [2]))])
        let site = try XCTUnwrap(result.first)
        XCTAssertEqual(site.range, 1...2)
        let reading = try XCTUnwrap(site.reading(of: warsh))
        XCTAssertFalse(reading.isHafs)
        XCTAssertEqual(reading.text, "\u{0639}\u{0644}\u{0645}\u{0648} \u{0646}\u{0632}\u{0644}\u{0648}")
    }

    /// Inside a card the tier does not hide a reading: two prints that flag the same reading at
    /// different levels (2:10's يُكَذِّبُونَ) are shown together, not one of them as Hafs.
    func testLetterLevelReadingJoinsTheWordLevelOneInsideACard() throws {
        let hafs = "\u{064A}\u{064E}\u{0643}\u{0630}\u{0628}\u{0648}\u{0646} \u{0642}\u{0644}"   // يَكذبون قل
        let other = "\u{064A}\u{064F}\u{0643}\u{0630}\u{0628}\u{0648}\u{0646} \u{0642}\u{0644}"  // يُكذبون قل
        let result = sites(hafs, [
            side(warsh, change(hafs: hafs, riwayah: other, letterHafs: [0], letterRiwayah: [0])),
            side(duri, change(hafs: hafs, riwayah: other, wordHafs: [0], wordRiwayah: [0])),
        ])
        let site = try XCTUnwrap(result.first)
        XCTAssertEqual(site.readings.count, 2)
        XCTAssertEqual(site.readings[1].tags, [warsh, duri])
    }

    /// Compare Two keeps only the sites where its two sides read differently, and tints each side's
    /// own words there, the side that reads as Hafs included. Without print letters, whole words.
    func testDuelKeepsWhereTheTwoPartWays() {
        let changed = change(hafs: hafs, riwayah: replaced, wordHafs: [1], wordRiwayah: [1])
        let alike = change(hafs: hafs, riwayah: hafs)
        let sides = [side(warsh, changed), side(qalun, changed), side(duri, alike)]
        let place = place(hafs, sides)
        XCTAssertEqual(place.hafsTint, QiraatTint.Spec(words: [1]), "no print letters: the word whole")
        XCTAssertNil(place.sites.first?.reading(of: warsh)?.letters)

        XCTAssertTrue(QiraatPlaceBuilder.duel(a: warsh, b: qalun, place: place).sites.isEmpty)

        let againstHafs = QiraatPlaceBuilder.duel(a: "", b: warsh, place: place)
        XCTAssertEqual(againstHafs.sites.count, 1)
        XCTAssertEqual(againstHafs.sites.first?.readings.map(\.tags), [[""], [warsh]])
        XCTAssertEqual(againstHafs.aTint, QiraatTint.Spec(words: [1]))
        XCTAssertEqual(againstHafs.bTint, QiraatTint.Spec(words: [1]))

        let againstDuri = QiraatPlaceBuilder.duel(a: duri, b: warsh, place: place)
        XCTAssertEqual(againstDuri.sites.count, 1)
        XCTAssertEqual(againstDuri.aTint, QiraatTint.Spec(words: [1]), "ad-Duri reads as Hafs here; its own word at the site is tinted")
    }

    // MARK: Letters (2026-11-02: the cards tint the letter that changes, not the word)

    // Hafs مَٰلِكِ يوم; a print that marks the mīm of its مَلِكِ (cluster 0); and one that reads هَلِكِ
    private let owner = "\u{0645}\u{064E}\u{0670}\u{0644}\u{0650}\u{0643}\u{0650} \u{064A}\u{0648}\u{0645}"
    private let king = "\u{0645}\u{064E}\u{0644}\u{0650}\u{0643}\u{0650} \u{064A}\u{0648}\u{0645}"
    private let other = "\u{0647}\u{064E}\u{0644}\u{0650}\u{0643}\u{0650} \u{064A}\u{0648}\u{0645}"

    /// A change whose print marks `extents` in riwayah word 0, paired with Hafs word 0.
    private func lettered(_ riwayah: String, extents: [(lo: Int, hi: Int)]) -> QiraatChange {
        var flagged = change(hafs: owner, riwayah: riwayah, wordHafs: [0], wordRiwayah: [0])
        flagged.hasPrintLetters = true
        flagged.riwayahLetters = [0: extents]
        flagged.letterPairs = [0: 0, 1: 1]
        return flagged
    }

    /// With print letters the Hafs card tints the counterpart of the marked letter (the mīm with its
    /// dagger alif), the riwayah's card its own mīm, the site reading that letter alone, and Compare
    /// Two against Hafs carries the same letter both ways.
    func testPrintLettersTintTheLetterOnEveryCard() throws {
        let sides = [side(warsh, lettered(king, extents: [(lo: 0, hi: 0)]))]
        let place = place(owner, sides)

        XCTAssertEqual(texts(owner, place.hafsTint.letters), ["\u{0645}\u{064E}\u{0670}"])
        XCTAssertEqual(place.hafsTint.words, [])
        XCTAssertEqual(texts(king, place.tint(warsh).letters), ["\u{0645}\u{064E}"])
        XCTAssertEqual(place.tint(warsh).words, [])
        let reading = try XCTUnwrap(place.sites.first?.reading(of: warsh))
        XCTAssertEqual(reading.text, "\u{0645}\u{064E}\u{0644}\u{0650}\u{0643}\u{0650}")
        XCTAssertEqual(texts(reading.text, reading.letters), ["\u{0645}\u{064E}"])
        XCTAssertEqual(texts(place.hafsText, place.sites.first?.readings[0].letters), ["\u{0645}\u{064E}\u{0670}"],
                       "Hafs's reading wears the letter it answers to")

        let duel = QiraatPlaceBuilder.duel(a: "", b: warsh, place: place)
        XCTAssertEqual(texts(owner, duel.aTint.letters), ["\u{0645}\u{064E}\u{0670}"])
        XCTAssertEqual(texts(king, duel.bTint.letters), ["\u{0645}\u{064E}"])
        XCTAssertTrue(duel.aTint.words.isEmpty && duel.bTint.words.isEmpty)

        // The riwayah first: Hafs's reading is the emphasized one, so it gets the letters carried over.
        let reversed = QiraatPlaceBuilder.duel(a: warsh, b: "", place: place)
        let readings = try XCTUnwrap(reversed.sites.first?.readings)
        XCTAssertEqual(readings.map(\.readsAsHafs), [false, true])
        XCTAssertEqual(texts(readings[1].text, readings[1].letters), ["\u{0645}\u{064E}\u{0670}"])
        XCTAssertEqual(texts(readings[0].text, readings[0].letters), ["\u{0645}\u{064E}"])
    }

    /// A print that marks the whole word (lo -1) tints it whole on both cards. A changed word the
    /// print leaves black (Warsh's مَلِكِ at 1:4) narrows to the letters the two words disagree on:
    /// the mīm, whose dagger alif is the difference.
    func testWholeWordMarksStayWholeAndUnmarkedWordsNarrowToTheirLetters() throws {
        let whole = place(owner, [side(warsh, lettered(king, extents: [(lo: -1, hi: -1)]))])
        XCTAssertEqual(texts(owner, whole.hafsTint.letters), ["\u{0645}\u{064E}\u{0670}\u{0644}\u{0650}\u{0643}\u{0650}"])
        XCTAssertEqual(texts(king, whole.tint(warsh).letters), ["\u{0645}\u{064E}\u{0644}\u{0650}\u{0643}\u{0650}"])

        var black = lettered(king, extents: [])
        black.riwayahLetters = [:]
        let unmarked = place(owner, [side(warsh, black)])
        XCTAssertEqual(texts(owner, unmarked.hafsTint.letters), ["\u{0645}\u{064E}\u{0670}"])
        XCTAssertEqual(unmarked.hafsTint.words, [])
        XCTAssertEqual(texts(king, unmarked.tint(warsh).letters), ["\u{0645}\u{064E}"])
        let reading = try XCTUnwrap(unmarked.sites.first?.reading(of: warsh))
        XCTAssertEqual(texts(reading.text, reading.letters), ["\u{0645}\u{064E}"])
    }

    /// A silah written as a letter of its own (رزقنهمو for Hafs's رزقنهم) that the print files under
    /// its silah rule rather than the khilaf colour: the added wāw is the riwayah's letter, and on
    /// Hafs's side it lands on the mīm it follows; in Compare Two both ways round.
    func testSilahWrittenAsALetterTintsThatLetterWhereThePrintMarksNone() throws {
        let hafs = "\u{0631}\u{0632}\u{0642}\u{0646}\u{0647}\u{0645} \u{064A}\u{0646}\u{0641}\u{0642}\u{0648}\u{0646}"
        let silah = "\u{0631}\u{0632}\u{0642}\u{0646}\u{0647}\u{0645}\u{0648} \u{064A}\u{0646}\u{0641}\u{0642}\u{0648}\u{0646}"
        var flagged = change(hafs: hafs, riwayah: silah, wordHafs: [0], wordRiwayah: [0])
        flagged.hasPrintLetters = true
        flagged.letterPairs = [0: 0, 1: 1]
        let place = place(hafs, [side(warsh, flagged)])

        XCTAssertEqual(texts(hafs, place.hafsTint.letters), ["\u{0645}"])
        XCTAssertEqual(texts(silah, place.tint(warsh).letters), ["\u{0648}"])
        let reading = try XCTUnwrap(place.sites.first?.reading(of: warsh))
        XCTAssertEqual(reading.text, "\u{0631}\u{0632}\u{0642}\u{0646}\u{0647}\u{0645}\u{0648}")
        XCTAssertEqual(texts(reading.text, reading.letters), ["\u{0648}"])

        let duel = QiraatPlaceBuilder.duel(a: "", b: warsh, place: place)
        XCTAssertEqual(texts(hafs, duel.aTint.letters), ["\u{0645}"])
        XCTAssertEqual(texts(silah, duel.bTint.letters), ["\u{0648}"])
        let reversed = QiraatPlaceBuilder.duel(a: warsh, b: "", place: place)
        XCTAssertEqual(texts("\u{0631}\u{0632}\u{0642}\u{0646}\u{0647}\u{0645}", reversed.sites.first?.readings[1].letters), ["\u{0645}"])
    }

    /// Compare Two of two riwayat: where one reads as Hafs, the other's letters are carried onto its
    /// word; where both change the word, their two spellings are compared, since a print's letters are
    /// measured from Hafs and not from the other riwayah.
    func testDuelOfTwoRiwayatCarriesLettersOnlyOntoAHafsReading() throws {
        var alike = change(hafs: owner, riwayah: owner)
        alike.hasPrintLetters = true
        alike.letterPairs = [0: 0, 1: 1]
        let sides = [side(warsh, lettered(king, extents: [(lo: 0, hi: 0)])),
                     side(qalun, lettered(other, extents: [(lo: 0, hi: 0)])),
                     side(duri, alike)]
        let place = place(owner, sides)

        let againstDuri = QiraatPlaceBuilder.duel(a: duri, b: warsh, place: place)
        XCTAssertEqual(againstDuri.sites.count, 1)
        XCTAssertEqual(texts(owner, againstDuri.aTint.letters), ["\u{0645}\u{064E}\u{0670}"], "ad-Duri reads as Hafs: Warsh's letter lands on his word")
        XCTAssertEqual(texts(king, againstDuri.bTint.letters), ["\u{0645}\u{064E}"])

        let bothChange = QiraatPlaceBuilder.duel(a: qalun, b: warsh, place: place)
        XCTAssertEqual(bothChange.sites.count, 1)
        XCTAssertEqual(texts(other, bothChange.aTint.letters), ["\u{0647}\u{064E}"])
        XCTAssertEqual(texts(king, bothChange.bTint.letters), ["\u{0645}\u{064E}"])
        let site = try XCTUnwrap(bothChange.sites.first)
        XCTAssertFalse(site.readings[0].readsAsHafs)
        XCTAssertEqual(texts(site.readings[0].text, site.readings[0].letters), ["\u{0647}\u{064E}"])
        XCTAssertEqual(texts(site.readings[1].text, site.readings[1].letters), ["\u{0645}\u{064E}"])
    }

    /// The same text by another rule (Abu, 2026-12-30: "make it clear that this isn't a difference in text and only
    /// difference in tajweed"): a joined meem, a leaned vowel and a softened hamzah wear their rule on both sides and
    /// no accent; another vowel, another letter and a hamzah gone are the text.
    func testOnlyTajweedIsARuleAndNotTheText() throws {
        XCTAssertEqual(QiraatTint.rule(between: "ٱلۡهُدَىٰ", and: "ٱلۡهُد۪ىٰ"), "taqlil", "a ring under the letter: the slight lean")
        XCTAssertEqual(QiraatTint.rule(between: "ٱلۡهُدَىٰ", and: "ٱلۡهُد\u{065C}ىٰ"), "imalah", "a full dot: the full lean")
        XCTAssertNil(QiraatTint.rule(between: "عَلَيۡهِمۡ", and: "عَلَيۡهُمۡ"), "another vowel is another text")
        XCTAssertNil(QiraatTint.rule(between: "يُؤۡمِنُونَ", and: "يُومِنُونَ"), "a hamzah gone is another text")
        XCTAssertNil(QiraatTint.rule(between: "مَٰلِكِ", and: "مَلِكِ"))
        XCTAssertNil(QiraatTint.rule(between: "قُلۡ", and: "قُلۡ"), "nothing differs")

        let hafs = "\u{0645}\u{0650}\u{0646} \u{0631}\u{0628}\u{0647}\u{0645}\u{06E1}"             // مِن ربهمۡ
        let joined = "\u{0645}\u{0650}\u{0646} \u{0631}\u{0628}\u{0647}\u{0645}\u{064F}\u{06E5}"  // مِن ربهمُۥ
        var flagged = change(hafs: hafs, riwayah: joined, letterHafs: [1], letterRiwayah: [1])
        flagged.hasPrintLetters = true
        flagged.letterPairs = [0: 0, 1: 1]
        flagged.riwayahRuleKeys = [1: ["silah_meem"]]
        let place = place(hafs, [side(qalun, flagged)], every: true)
        let site = try XCTUnwrap(place.sites.first)
        XCTAssertTrue(site.isOnlyTajweed)
        XCTAssertEqual(QiraatSiteTerm.of(site), [.tajweed])
        XCTAssertFalse(place.hafsTint.marksText)
        XCTAssertEqual(texts(hafs, place.hafsTint.rules.map(\.range)), ["\u{0645}\u{06E1}"])
        XCTAssertEqual(texts(joined, place.tint(qalun).rules.map(\.range)), ["\u{0645}\u{064F}\u{06E5}"])
        XCTAssertEqual(place.tint(qalun).rules.map(\.key), ["silah_meem"])
        XCTAssertEqual(site.readings.map { $0.rules.count }, [1, 1], "Hafs's word wears it too")
        XCTAssertEqual(site.readings.map(\.letters), [[], []])

        // One reader's other text beside it: the card says of each what it is.
        let another = "\u{0645}\u{0650}\u{0646} \u{0631}\u{0628}\u{0647}\u{0627}"                    // مِن ربها
        var text = change(hafs: hafs, riwayah: another, wordHafs: [1], wordRiwayah: [1])
        text.hasPrintLetters = true
        text.letterPairs = [0: 0, 1: 1]
        let mixed = self.place(hafs, [side(qalun, flagged), side(warsh, text)], every: true)
        let both = try XCTUnwrap(mixed.sites.first)
        XCTAssertFalse(both.isOnlyTajweed)
        XCTAssertEqual(both.reading(of: qalun)?.isOnlyTajweed, true)
        XCTAssertEqual(both.reading(of: warsh)?.isOnlyTajweed, false)
        XCTAssertTrue(mixed.hafsTint.marksText)
        XCTAssertTrue(mixed.hafsTint.rules.isEmpty, "the letter whose text differs is not marked as tajweed too")
    }

    /// Every reading of every place of the Quran that has a card marks what differs, on both sides, and a card called
    /// "same text" has readings with Hafs's letters.
    @MainActor
    func testEveryCardMarksBothSides() async throws {
        try await withRiwayahColumns {
            let data = QuranData.shared
            let tags = Settings.Riwayah.allOptions.map(\.tag).filter { !$0.isEmpty }
            var bare: [String] = [], cards = 0, tajweed = 0
            // Every fifth ayah: a different set of words each time, and the whole Quran in its shape.
            for surah in data.quran {
                for ayah in surah.ayahs where (surah.id + ayah.id) % 5 == 0 {
                    let place = await QiraatPlaceBuilder.build(surah: surah.id, hafsAyah: ayah.id, tags: tags, everyDifference: true, quranData: data)
                    for site in place.sites {
                        cards += 1
                        if site.isOnlyTajweed { tajweed += 1 }
                        for reading in site.readings where reading.tint?.isEmpty ?? true { bare.append("\(place.key) \(reading.tags.first ?? "") \(reading.text)") }
                        for reading in site.readings {
                            let length = reading.text.utf16.count
                            for range in (reading.letters ?? []) + reading.rules.map(\.range) { XCTAssertLessThanOrEqual(NSMaxRange(range), length, place.key) }
                        }
                    }
                }
            }
            print("QIRAAT CARDS \(cards), only tajweed \(tajweed), with a side unmarked \(bare.count): \(bare.prefix(20))")
            XCTAssertGreaterThan(cards, 3_000)
            XCTAssertLessThan(bare.count * 200, cards, "a card in two hundred: \(bare.prefix(30))")
        }
    }

    /// A rule's color on a word is the legend's own, lighter, and still legible as large Arabic.
    func testARulesColorIsLighterAndLegible() {
        func parts(_ color: UIColor, _ style: UIUserInterfaceStyle) -> [CGFloat] {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            color.resolvedColor(with: UITraitCollection(userInterfaceStyle: style)).getRed(&r, green: &g, blue: &b, alpha: &a)
            return [r, g, b]
        }
        func luminance(_ rgb: [CGFloat]) -> CGFloat {
            let linear = rgb.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        for option in Settings.Riwayah.allOptions where !option.tag.isEmpty {
            // Beside no accent, and beside one of a rule's own hue, where it goes lighter still.
            for (entry, accent) in QiraahTajweedStore.shared.legend(for: option.tag).flatMap({ [($0, UIColor?.none), ($0, $0.uiColor)] }) {
                let light = ReadingRuleTone.light(entry.uiColor, beside: accent)
                for style in [UIUserInterfaceStyle.light, .dark] {
                    let own = luminance(parts(entry.uiColor, style)), soft = luminance(parts(light, style))
                    XCTAssertGreaterThanOrEqual(soft, own - 0.001, "\(option.tag) \(entry.key)")
                    let contrast = style == .light ? 1.05 / (soft + 0.05) : (soft + 0.05) / 0.05
                    let ownContrast = style == .light ? 1.05 / (own + 0.05) : (own + 0.05) / 0.05
                    XCTAssertGreaterThanOrEqual(contrast, min(2.95, ownContrast - 0.01), "\(option.tag) \(entry.key)")
                }
            }
        }
    }

    /// The key under a text shows a color once, however many rules of its print share it.
    func testTheKeyShowsAColorOnce() {
        let accent = Color.green, keys = QiraahTajweedStore.shared.legend(for: warsh).map(\.key)
        XCTAssertFalse(keys.isEmpty)
        let rules = keys.enumerated().map { QiraatTint.Rule(range: NSRange(location: $0.offset, length: 1), key: $0.element, tag: warsh) }
        let shown = QiraatTint.Spec(rules: rules).ruleColors(beside: accent)
        XCTAssertFalse(shown.isEmpty)
        func parts(_ color: Color) -> [CGFloat] {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
            UIColor(color).getRed(&r, green: &g, blue: &b, alpha: nil)
            return [r, g, b]
        }
        for (index, color) in shown.enumerated() {
            for other in shown[(index + 1)...] {
                XCTAssertGreaterThanOrEqual(zip(parts(color), parts(other)).map { abs($0 - $1) }.max() ?? 0, 0.07)
            }
        }
        XCTAssertEqual(QiraatTint.Spec(rules: rules + rules).ruleColors(beside: accent).count, shown.count)
    }

    /// Who reads it (Abu, 2026-11-29): a qiraah whose two riwayat both read it as "Asim (Hafs and
    /// Shu'bah)", a riwayah alone as "Warsh an Nafi", every pair before every lone riwayah, each in the
    /// classical order of the ten, and the count of riwayat named.
    func testReaderNamesPairQiraatFirstThenLoneRiwayat() {
        XCTAssertEqual(QiraatReaderNames.grouped([""]), ["Ḥafṣ ʿan ʿĀṣim"])
        XCTAssertEqual(QiraatReaderNames.grouped(["", Settings.Riwayah.shubah]), ["ʿĀṣim (Ḥafṣ and Shuʿbah)"])
        // Nafi comes before Asim in the ten, but a lone riwayah waits for every pair.
        XCTAssertEqual(QiraatReaderNames.grouped([warsh, "", Settings.Riwayah.shubah, Settings.Riwayah.buzzi]),
                       ["ʿĀṣim (Ḥafṣ and Shuʿbah)", "Warsh ʿan Nāfiʿ", "al-Bazzī ʿan Ibn Kathīr"])
        XCTAssertEqual(QiraatReaderNames.grouped([qalun, warsh, duri, Settings.Riwayah.duriKisai]),
                       ["Nāfiʿ (Warsh and Qālūn)", "ad-Dūrī ʿan Abī ʿAmr", "ad-Dūrī ʿan al-Kisāʾī"])
        XCTAssertEqual(QiraatReaderNames.grouped([Settings.Riwayah.khalaf, Settings.Riwayah.khallad], marksBeta: true),
                       ["Ḥamzah (Khalaf and Khallād, Beta)"])
        XCTAssertEqual(QiraatReaderNames.grouped([Settings.Riwayah.khalaf], marksBeta: true), ["Khalaf ʿan Ḥamzah (Beta)"])
        XCTAssertEqual(QiraatReaderNames.count(["", Settings.Riwayah.shubah, warsh]), "3 riwāyāt")
        XCTAssertEqual(QiraatReaderNames.count([warsh]), "1 riwāyah")
        XCTAssertEqual(QiraatReaderNames.list(["Nafi", "Ibn Kathir", "Abu Amr"]), "Nafi, Ibn Kathir and Abu Amr")
    }

    /// Abu, 2026-12-01: "Instead of saying qiraah (riwayah + riwayah) maybe just say qiraah and if u
    /// tap on the qiraah it shows the riwayaat": a whole qiraah by its imam's name, opening to its
    /// riwayat; a riwayah its twin does not share keeps its own name.
    func testReadersAreNamedByQiraahFirst() {
        let qiraat = QiraatReaderNames.qiraat([warsh, "", Settings.Riwayah.shubah, qalun, duri])
        XCTAssertEqual(qiraat.map(\.name), ["Nāfiʿ", "ʿĀṣim", "ad-Dūrī ʿan Abī ʿAmr"])
        XCTAssertEqual(qiraat.map(\.whole), [true, true, false])
        XCTAssertEqual(qiraat[0].riwayat, "Warsh and Qālūn")
        XCTAssertEqual(qiraat[1].riwayat, "Ḥafṣ and Shuʿbah")
        XCTAssertEqual(QiraatReaderNames.qiraatList(["", Settings.Riwayah.shubah, duri]), "ʿĀṣim and ad-Dūrī ʿan Abī ʿAmr")
        XCTAssertTrue(QiraatReaderNames.qiraat([Settings.Riwayah.khalaf, Settings.Riwayah.khallad])[0].beta)
    }

    /// The tree of the ten (Abu, 2026-12-01: "share one huge tree of narrators showing all 20
    /// qiraat"): every narrator a leaf, the riwayah asked for straight down the middle.
    func testTheTreeOfTheTenHoldsTwentyRiwayatWithOneDownTheMiddle() {
        let tree = QiraatTree(highlighting: "")
        let narrators = tree.nodes.indices.filter { tree.nodes[$0].kind == .narrator }
        XCTAssertEqual(narrators.count, 20)
        XCTAssertEqual(tree.nodes.filter { $0.kind == .imam }.count, 10)
        XCTAssertTrue(narrators.allSatisfy { tree.nodes[$0].children.isEmpty && tree.nodes[$0].row == tree.lastRow })
        // A link two narrators share is drawn once: al-Yazidi under Abu Amr, for ad-Duri and as-Susi.
        XCTAssertEqual(tree.nodes.filter { $0.kind == .link && $0.english == "Yaḥyā al-Yazīdī" }.count, 1)
        // Hafs's road: the Prophet ﷺ, Asim's Companions and Successors, Asim, Hafs.
        let road = tree.highlighted.map { tree.nodes[$0] }
        XCTAssertEqual(road.count, 5)
        XCTAssertTrue(road.contains { $0.kind == .imam && $0.masterID == Settings.Riwayah.asimTeacher })
        XCTAssertTrue(road.contains { $0.kind == .narrator && $0.narratorTag == "" })
        XCTAssertTrue(tree.middleLine.hasSuffix("ʿĀṣim → Ḥafṣ"), tree.middleLine)

        let layout = QiraatTreeLayout(tree: tree)
        // The Prophet ﷺ in the middle of the whole, Hafs straight under him.
        let root = layout.frames[0]
        XCTAssertEqual(root.midX, layout.size.width / 2, accuracy: 0.5)
        for index in tree.highlighted { XCTAssertEqual(layout.frames[index].midX, root.midX, accuracy: 0.5) }
        // No two chips overlap, and every chip is inside the drawing.
        let bounds = CGRect(origin: .zero, size: layout.size)
        for (index, frame) in layout.frames.enumerated() {
            XCTAssertTrue(bounds.contains(frame), "\(tree.nodes[index].english)")
            for other in layout.frames[(index + 1)...] { XCTAssertFalse(frame.insetBy(dx: 1, dy: 1).intersects(other)) }
        }
        // Readings on both sides of the middle.
        let sides = Set(narrators.map { layout.frames[$0].midX > root.midX + 1 ? 1 : (layout.frames[$0].midX < root.midX - 1 ? -1 : 0) })
        XCTAssertEqual(sides, [-1, 0, 1])
    }

    /// A shared ayah's chain: its own imam's branch, the riwayah down the middle and its twin beside it.
    func testAnAyahSharesItsRiwayahsChain() {
        let tree = QiraatTree(masters: [Settings.Riwayah.nafiTeacher], highlighting: warsh)
        XCTAssertEqual(tree.nodes.filter { $0.kind == .narrator }.map(\.english).sorted(), ["Qālūn", "Warsh"])
        let drawing = ShareChainDrawing.qiraat(QiraatTreeLayout(tree: tree))
        XCTAssertEqual(drawing.chips.count, tree.nodes.count)
        XCTAssertEqual(drawing.links.count, tree.nodes.count - 1)
        XCTAssertEqual(drawing.chips.filter { $0.style == .filled }.count, tree.highlighted.count)
        XCTAssertTrue(drawing.chips.contains { $0.wraps && $0.english.contains("Ubayy") })
        // The Prophet ﷺ in the middle, so the side without the twin is as wide as the side with
        // him: three columns and the rail, which a phone's card draws at 0.8 (`minimumScale`).
        XCTAssertEqual(drawing.chips[0].frame.midX, drawing.size.width / 2, accuracy: 0.5)
        XCTAssertLessThan(drawing.size.width, 500)
        // A group's chip carries its years, from the first of them to die to the last.
        XCTAssertTrue(drawing.chips.filter(\.wraps).allSatisfy { !$0.detail.isEmpty })
    }

    /// Several people are given one range of death years (Abu, 2026-12-01: "if theres multiple people
    /// provide a range of dates for them"): the AH from the earliest to the latest, the CE from the
    /// first year the earliest could have died in to the last the latest could.
    func testAGroupsDeathsAreOneRange() {
        XCTAssertEqual(QiraatIsnad.ceBounds("796–97")?.lower, 796)
        XCTAssertEqual(QiraatIsnad.ceBounds("796–97")?.upper, 797)
        XCTAssertEqual(QiraatIsnad.ceBounds("899")?.upper, 899)
        XCTAssertEqual(QiraatIsnad.ceBounds("699–700")?.upper, 700)
        XCTAssertEqual(QiraatIsnad.ceBounds("799–00")?.upper, 800)
        XCTAssertNil(QiraatIsnad.ceBounds(""))

        // Asim's Companions: Ubayy (30 AH, 650–51 CE) the first to die, Zayd (45 AH, 665 CE) the last.
        let asim = QiraatIsnad.imamChains[Settings.Riwayah.asimTeacher]!
        let companions = QiraatIsnad.diedRange(asim.companions.map(\.node))
        XCTAssertTrue(companions.contains("30") && companions.contains("45") && companions.contains("650")
                      && companions.contains("665"), companions)
        // One man, or men who died in one year, is that year alone.
        XCTAssertEqual(QiraatIsnad.diedRange([QiraatIsnad.Companion.ali.node]), QiraatIsnad.died(40, "661"))
        XCTAssertEqual(QiraatIsnad.diedRange([]), "")

        // Every group in the tree of the ten has its range, and every Successor his year.
        let tree = QiraatTree(highlighting: Settings.Riwayah.hafsTag)
        XCTAssertTrue(tree.nodes.filter(\.isGroup).allSatisfy { !$0.detail.isEmpty })
        for chain in QiraatIsnad.imamChains.values {
            XCTAssertTrue(chain.teachers.allSatisfy { $0.diedAH != nil })
            XCTAssertTrue(chain.companions.allSatisfy { $0.node.diedAH != nil })
        }
    }

    /// A qiraah's card gives ages only where the birth year is known, in hijri years.
    func testAQiraahCardsAgesComeFromKnownBirthYears() {
        XCTAssertEqual(QiraatProfiles.age(born: 90, about: false, died: 180), 90)
        XCTAssertNil(QiraatProfiles.age(born: nil, about: false, died: 127))
        // Every imam and narrator the card names has a profile, a city and a death year.
        for id in QiraatProfiles.sevenIDs + QiraatProfiles.threeIDs {
            let master = QiraatProfiles.master(id: id)
            XCTAssertNotNil(master, id)
            XCTAssertFalse(master?.city.isEmpty ?? true, id)
            XCTAssertEqual(QiraatProfiles.narrators(ofMaster: id).count, 2, id)
        }
        // Asim's chip in the explorer: both his riwayat read it, so the card fills both.
        let asim = QiraatReaderNames.qiraat([Settings.Riwayah.hafsTag, Settings.Riwayah.shubah])
        XCTAssertEqual(asim.map(\.teacher), [Settings.Riwayah.asimTeacher])
        XCTAssertTrue(asim[0].whole)
    }

    /// The reader's and Share Ayah's card picks one riwayah out of its imam's qiraah: Hafs is Asim's,
    /// and every riwayah the menus offer finds its imam's profile.
    func testARiwayahsCardPicksItOutOfItsQiraah() {
        let hafs = QiraatReaderNames.Qiraah.picking(Settings.Riwayah.hafsTag)
        XCTAssertEqual(hafs.teacher, Settings.Riwayah.asimTeacher)
        XCTAssertEqual(hafs.tags, [Settings.Riwayah.hafsTag])
        XCTAssertFalse(hafs.whole)
        // A stored legacy spelling still picks the one riwayah.
        XCTAssertEqual(QiraatReaderNames.Qiraah.picking("Hafs an Asim").tags, [Settings.Riwayah.hafsTag])
        for option in Settings.Riwayah.textOptions {
            let picked = QiraatReaderNames.Qiraah.picking(option.tag)
            XCTAssertNotNil(QiraatProfiles.master(id: picked.teacher), option.tag)
            XCTAssertEqual(picked.tags, [Settings.Riwayah.canonicalTag(option.tag)], option.tag)
            XCTAssertEqual(picked.beta, option.beta, option.tag)
        }
    }

    /// A site's header chips are read from the reference's code: "A" differs in sense, "B" is the
    /// same sense in another form, an "M" suffix the early codices; no code, no chips.
    func testASitesCodeReadsAsItsChips() {
        XCTAssertEqual(QiraatSiteTerm.of("A"), [.sense])
        XCTAssertEqual(QiraatSiteTerm.of("B"), [.form])
        XCTAssertEqual(QiraatSiteTerm.of("AM"), [.sense, .codices])
        XCTAssertEqual(QiraatSiteTerm.of("BM"), [.form, .codices])
        XCTAssertEqual(QiraatSiteTerm.of(nil), [])
        XCTAssertEqual(QiraatSiteTerm.of(""), [])
        // Each chip says what the caption says.
        func note(_ code: String) -> String? {
            QiraatVariantsStore.Juncture(id: 0, text: "", category: code, segments: [], readings: [], note: "").senseNote
        }
        XCTAssertEqual(QiraatSiteTerm.sense.title, note("A"))
        XCTAssertEqual(QiraatSiteTerm.form.title, note("B"))
    }

    /// A surah's length in pages, on the grid of quarters and thirds and with its own singular: the
    /// header and Quran in Numbers write it alike.
    func testASurahsLengthInPages() throws {
        try XCTSkipIf(AppLanguage.isArabicScript, "the Arabic interface counts pages in words")
        XCTAssertEqual(SurahPageLength.label(twelfths: 9), "¾ Page")
        XCTAssertEqual(SurahPageLength.label(twelfths: 12), "1 Page")
        XCTAssertEqual(SurahPageLength.label(twelfths: 28), "2⅓ Pages")
        XCTAssertEqual(SurahPageLength.label(twelfths: 48 * 12), "48 Pages")
        // Al-Baqarah: "48 Pages".
        let baqarah = try XCTUnwrap(QuranData.shared.surah(2))
        XCTAssertEqual(baqarah.pageCountLabel, SurahPageLength.label(twelfths: baqarah.pageLengthTwelfths))
    }

    /// Runs `body` with the riwayah text columns loaded. They load only when the details switch (or a
    /// non-Hafs display) asks for them, and `rawArabicText(qiraahOverride:)` falls back to Hafs
    /// without them, so on a clean simulator the shipped-text tests skipped every time and ran only
    /// by order pollution. Asks for them the way FatihahCleanModeTests does, and puts the switch back
    /// on every exit.
    @MainActor
    private func withRiwayahColumns(_ body: () async throws -> Void) async throws {
        let quranData = QuranData.shared
        await quranData.waitUntilLoaded()
        let settings = Settings.shared
        let previousShowQiraah = settings.showQiraahDetails
        let hadOverlays = quranData.surah(1)?.ayahs.first?.textWarsh != nil
        if !hadOverlays {
            settings.showQiraahDetails = true
            quranData.reloadForQiraahAvailabilityChange()
            let deadline = Date().addingTimeInterval(20)
            while quranData.surah(1)?.ayahs.first?.textWarsh == nil, Date() < deadline {
                try await Task.sleep(nanoseconds: 50_000_000)
            }
        }
        func restoreQiraahDetails() async throws {
            guard !hadOverlays else { return }
            settings.showQiraahDetails = previousShowQiraah
            if previousShowQiraah != true {
                quranData.reloadForQiraahAvailabilityChange()
                let settle = Date().addingTimeInterval(10)
                while quranData.surah(1)?.ayahs.first?.textWarsh != nil, Date() < settle {
                    try await Task.sleep(nanoseconds: 20_000_000)
                }
            }
        }
        do {
            try await body()
        } catch {
            try await restoreQiraahDetails()
            throw error
        }
        try await restoreQiraahDetails()
    }

    /// Against the app's own texts: al-Fatiha 1:4, where Warsh reads مَلِكِ for Hafs's مَٰلِكِ.
    @MainActor
    func testFatihahFourAgainstTheShippedTexts() async throws {
        try await withRiwayahColumns {
            let quranData = QuranData.shared
            let ayah = try XCTUnwrap(quranData.ayah(surah: 1, ayah: 4), "The Quran is not loaded in this host.")
            let warshText = ayah.rawArabicText(surahId: 1, qiraahOverride: warsh)
            let hafsText = ayah.rawArabicText(surahId: 1, qiraahOverride: "")
            XCTAssertFalse(warshText.isEmpty, "Warsh's 1:4 is empty")
            XCTAssertNotEqual(warshText, hafsText, "Warsh's text did not load: the overlays are missing from this build")

            let place = await QiraatPlaceBuilder.build(surah: 1, hafsAyah: 4, tags: [warsh], everyDifference: false, quranData: quranData)
            let site = try XCTUnwrap(place.sites.first { $0.range.contains(0) })
            let warshReading = try XCTUnwrap(site.reading(of: warsh))
            XCTAssertFalse(warshReading.isHafs)
            XCTAssertNotEqual(warshReading.text, site.readings[0].text)
            XCTAssertTrue(place.hafsTinted.contains(0))
        }
    }

    /// Against the app's own texts and Warsh's pack: Hafs 2:3, where his print marks the wāw of
    /// يُومِنُونَ (his own ayah 2, Madani count). Every card tints that one letter: the Hafs card the
    /// hamzah seat ؤۡ it answers to (the same letter the reader and the comparison sheet tint), his
    /// own card and the site reading the wāw, and Compare Two against Hafs both. Letter khilaf
    /// earns a site under Every Difference only.
    @MainActor
    func testBaqarahThreeTintsTheLetterOnEveryCard() async throws {
        try await withRiwayahColumns {
            let quranData = QuranData.shared
            let hafsText = try XCTUnwrap(quranData.ayah(surah: 2, ayah: 3)).rawArabicText(surahId: 2, qiraahOverride: "")
            let warshText = try XCTUnwrap(quranData.ayah(surah: 2, ayah: 2)).rawArabicText(surahId: 2, qiraahOverride: warsh)
            guard warshText != hafsText, warshText.contains("\u{064A}\u{064F}\u{0648}\u{0645}\u{0650}\u{0646}\u{064F}\u{0648}\u{0646}\u{064E}") else {
                throw XCTSkip("Warsh's text did not load: the overlays are missing from this build")
            }
            guard QiraatLetterDiff.hasLetterPack(tag: warsh) else { throw XCTSkip("Warsh's pack is not bundled") }

            let place = await QiraatPlaceBuilder.build(surah: 2, hafsAyah: 3, tags: [warsh], everyDifference: true, quranData: quranData)
            XCTAssertEqual(place.hafsText, hafsText)
            XCTAssertEqual(texts(place.hafsText, place.hafsTint.letters), ["\u{0624}\u{06E1}"])
            XCTAssertEqual(place.hafsTint.words, [])
            let change = try XCTUnwrap(place.side(warsh)?.change)
            XCTAssertTrue(change.hasPrintLetters)
            XCTAssertEqual(texts(change.riwayahText, place.tint(warsh).letters), ["\u{0648}"])
            XCTAssertEqual(place.tint(warsh).words, [])
            let site = try XCTUnwrap(place.sites.first)
            let reading = try XCTUnwrap(site.reading(of: warsh))
            XCTAssertEqual(reading.text, "\u{064A}\u{064F}\u{0648}\u{0645}\u{0650}\u{0646}\u{064F}\u{0648}\u{0646}\u{064E}")
            XCTAssertEqual(texts(reading.text, reading.letters), ["\u{0648}"])
            XCTAssertTrue(site.readings[0].readsAsHafs)

            let duel = QiraatPlaceBuilder.duel(a: "", b: warsh, place: place)
            XCTAssertEqual(texts(place.hafsText, duel.aTint.letters), ["\u{0624}\u{06E1}"])
            XCTAssertEqual(texts(change.riwayahText, duel.bTint.letters), ["\u{0648}"])

            // A hamzah eased is heard in the word itself, so it is a real difference (2026-12-29).
            let real = await QiraatPlaceBuilder.build(surah: 2, hafsAyah: 3, tags: [warsh], everyDifference: false, quranData: quranData)
            XCTAssertEqual(real.sites.count, 1)
            XCTAssertEqual(texts(real.hafsText, real.hafsTint.letters), ["\u{0624}\u{06E1}"])

            // With al-Bazzi beside him: his silah رَزَقۡنَٰهُمُۥ is under his silah rule, not his khilaf colour,
            // so the words themselves give the letter: his mīm, whose vowel and small wāw change, and
            // on the Hafs card the mīm it answers to, beside Warsh's hamzah seat.
            let bazzi = Settings.Riwayah.buzzi
            let bazziText = try XCTUnwrap(quranData.ayah(surah: 2, ayah: 2)).rawArabicText(surahId: 2, qiraahOverride: bazzi)
            guard bazziText != hafsText, QiraatLetterDiff.hasLetterPack(tag: bazzi) else { return }
            let two = await QiraatPlaceBuilder.build(surah: 2, hafsAyah: 3, tags: [warsh, bazzi], everyDifference: true, quranData: quranData)
            XCTAssertEqual(texts(two.hafsText, two.hafsTint.letters), ["\u{0624}\u{06E1}"], "his silah is tajweed, not text")
            XCTAssertEqual(texts(two.hafsText, two.hafsTint.rules.map(\.range)), ["\u{0645}\u{06E1}"])
            XCTAssertEqual(two.hafsTint.words, [])
            let bazziChange = try XCTUnwrap(two.side(bazzi)?.change)
            XCTAssertEqual(two.tint(bazzi).letters, [])
            XCTAssertEqual(texts(bazziChange.riwayahText, two.tint(bazzi).rules.map(\.range)), ["\u{0645}\u{064F}\u{06E5}"])
            XCTAssertEqual(two.tint(bazzi).rules.map(\.key), ["silah_meem"])
            let silahSite = try XCTUnwrap(two.sites.first { $0.reading(of: bazzi)?.readsAsHafs == false })
            let bazziReading = try XCTUnwrap(silahSite.reading(of: bazzi))
            XCTAssertEqual(texts(bazziReading.text, bazziReading.rules.map(\.range)), ["\u{0645}\u{064F}\u{06E5}"])
            XCTAssertTrue(silahSite.isOnlyTajweed)
        }
    }

    // MARK: The bundled place index (2026-11-30)

    /// The Explorer's bar counts and steps by the bundled index (QiraatPlaces.json.xz) while the page
    /// is built from the texts and print flags themselves, so a stale index puts "Place 5 of 137" over
    /// "No riwayah differs". It went stale once: Save 2 (2026-11-11) changed ad-Duri's, Khalaf's and
    /// Khallad's print flags, 2,022 entries turned letter-level, and the bar counted 905 ayahs where no
    /// riwayah reads a word differently (Khalaf's عَلَيۡهُمۡ at 2:20). The index has to match what the
    /// app computes now, entry for entry; when this fails, re-export it (`-exportQiraatPlaces`, see
    /// `QiraatPlacesExport`).
    @MainActor
    func testTheBundledPlaceIndexMatchesTheTexts() async throws {
        guard QiraatPlacesStore.isBundled else { throw XCTSkip("The place index is not bundled") }
        try await withRiwayahColumns {
            let quranData = QuranData.shared
            let store = QiraatPlacesStore.shared
            var compared = 0
            for option in Settings.Riwayah.options where !option.tag.isEmpty {
                // Every riwayah differs somewhere in al-Baqarah: nothing there means its text is not loaded.
                guard !QiraatPlacesStore.compute(surah: 2, tag: option.tag, quranData: quranData).isEmpty else { continue }
                compared += 1
                for surah in [1, 2, 36, 112] {
                    let now = QiraatPlacesStore.compute(surah: surah, tag: option.tag, quranData: quranData)
                    let bundled = store.placesOffMain(surah: surah, tag: option.tag)
                    for ayah in Set(now.keys).union(bundled.keys).sorted() where now[ayah] != bundled[ayah] {
                        XCTFail("\(option.tag) at \(surah):\(ayah): the index says \(bundled[ayah].map { "\($0)" } ?? "alike"), the texts say \(now[ayah].map { "\($0)" } ?? "alike"). Re-export the place index (-exportQiraatPlaces).")
                    }
                }
            }
            if compared == 0 { throw XCTSkip("No riwayah's text loaded in this host") }
        }
    }

    // MARK: Opening where it was left (2026-11-30)

    /// Abu: "have it remember last thing I opened rather than always resetting to Fatiha". The place and
    /// the mode a build put up are where every door opens next; a place that names no ayah is forgotten.
    func testTheExplorerRemembersWhereItWasLeft() {
        let defaults = UserDefaults.standard
        let saved = (defaults.object(forKey: "qiraatExplorerPlace"), defaults.object(forKey: "qiraatExplorerMode"))
        defer {
            defaults.set(saved.0, forKey: "qiraatExplorerPlace")
            defaults.set(saved.1, forKey: "qiraatExplorerMode")
        }
        defaults.clearForTest("qiraatExplorerPlace")
        defaults.clearForTest("qiraatExplorerMode")
        XCTAssertNil(QiraatExplorerMemory.place, "a first visit opens at the first place")
        XCTAssertNil(QiraatExplorerMemory.mode)

        QiraatExplorerMemory.remember(QiraatPlaceRef(surah: 2, ayah: 10), mode: .duel)
        XCTAssertEqual(QiraatExplorerMemory.place, QiraatPlaceRef(surah: 2, ayah: 10))
        XCTAssertEqual(QiraatExplorerMemory.mode, .duel)

        defaults.set("1:8", forKey: "qiraatExplorerPlace")
        XCTAssertNil(QiraatExplorerMemory.place, "al-Fatihah has seven ayahs")
        defaults.set("115:1", forKey: "qiraatExplorerPlace")
        XCTAssertNil(QiraatExplorerMemory.place)
    }

    /// The place a door built is the one an opening takes, and one being built is waited for, never
    /// built a second time.
    func testAPlaceIsBuiltOnceAndKept() async {
        let cache = QiraatPlaceCache.shared
        let key = QiraatPlaceCache.key(surah: 112, ayah: 1, tags: ["test-\(UUID().uuidString)"], everyDifference: false)
        XCTAssertNil(cache.cached(key))
        let built = place("قُلْ هُوَ ٱللَّهُ أَحَدٌ", [])
        let counter = BuildCounter()
        cache.warm(key) {
            await counter.add()
            try? await Task.sleep(nanoseconds: 50_000_000)
            return built
        }
        let opened = await cache.place(key) {
            await counter.add()
            return built
        }
        XCTAssertEqual(opened.key, built.key)
        let builds = await counter.count
        XCTAssertEqual(builds, 1, "the opening waited for the door's build")
        XCTAssertEqual(cache.cached(key)?.hafsText, built.hafsText)
    }
}

private actor BuildCounter {
    private(set) var count = 0
    func add() { count += 1 }
}
