import XCTest
@testable import iPhone

/// The index of Similar Ayahs the list rows and the hold menus read (SimilarAyahIndex.bin, built by
/// Scripts/build_similar_ayah_index.py from the sheet's pack): for every ayah it must name exactly the
/// CLOSE matches the sheet lists first, in the sheet's order, with the same verified marks, and the
/// sheet must list them before its related rows. A rebuild of SimilarAyahs.json.xz without a rerun
/// of the index fails here.
final class SimilarAyahIndexTests: XCTestCase {
    func testTheIndexListsWhatTheSheetLists() throws {
        let index = SimilarAyahIndex.shared
        XCTAssertTrue(index.isBundled, "SimilarAyahIndex.bin is not bundled")
        XCTAssertTrue(SimilarAyahsStore.isBundled)
        let counts = [7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78,
                      118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38,
                      29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28,
                      20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8,
                      8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6]
        XCTAssertEqual(counts.reduce(0, +), 6236)
        var withMatches = 0
        for (offset, ayahs) in counts.enumerated() {
            let surah = offset + 1
            for ayah in 1...ayahs {
                let all = SimilarAyahsStore.shared.matches(surah: surah, ayah: ayah)
                let sheet = all.filter(\.isClose)
                XCTAssertEqual(Array(all.prefix(sheet.count)).map(\.id), sheet.map(\.id), "\(surah):\(ayah) lists a related ayah first")
                let listed = index.matches(surah: surah, ayah: ayah)
                XCTAssertEqual(listed.map { "\($0.surah):\($0.ayah)\($0.verified ? "v" : "")" },
                               sheet.map { "\($0.surah):\($0.ayah)\($0.verified ? "v" : "")" }, "\(surah):\(ayah)")
                let count = index.count(surah: surah, ayah: ayah)
                XCTAssertEqual(count.ayahs, sheet.count)
                XCTAssertEqual(count.surahs, Set(sheet.map(\.surah)).count)
                if !listed.isEmpty { withMatches += 1 }
            }
        }
        XCTAssertGreaterThan(withMatches, 1_600)
        // No cap: the refrain of Ar-Rahman lists its 30 other places there and An-Najm 53:55.
        XCTAssertEqual(index.count(surah: 55, ayah: 13).ayahs, 31)
        XCTAssertEqual(index.count(surah: 55, ayah: 13).surahs, 2)
        XCTAssertTrue(index.matches(surah: 55, ayah: 13).contains { $0.surah == 53 && $0.ayah == 55 })
        // Outside the Quran: nothing, and no crash.
        XCTAssertTrue(index.matches(surah: 1, ayah: 8).isEmpty)
        XCTAssertTrue(index.matches(surah: 115, ayah: 1).isEmpty)
        XCTAssertTrue(index.matches(surah: 0, ayah: 1).isEmpty)
    }

    /// What a row says: one ayah and one surah have their own words.
    func testTheCountReadsAsEnglish() {
        XCTAssertEqual(SimilarAyahCountText.full((1, 1)), "1 similar āyah in 1 sūrah")
        XCTAssertEqual(SimilarAyahCountText.full((4, 1)), "4 similar āyahs in 1 sūrah")
        XCTAssertEqual(SimilarAyahCountText.full((6, 3)), "6 similar āyahs in 3 sūrahs")
        XCTAssertEqual(SimilarAyahCountText.short((6, 1)), "6 similar · 1 sūrah")
    }
}

extension SimilarAyahIndexTests {
    /// The count on Mutashabihat is the number of phrases its tab lists, for every ayah of the Quran.
    func testEveryPhraseCountIsWhatTheTabLists() {
        var with = 0
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let listed = MutashabihatStore.shared.phrases(surah: surah.id, ayah: ayah.id).count
                XCTAssertEqual(SimilarAyahIndex.shared.phraseCount(surah: surah.id, ayah: ayah.id), listed, "\(surah.id):\(ayah.id)")
                if listed > 0 { with += 1 }
            }
        }
        XCTAssertEqual(with, 2_232)
        XCTAssertEqual(SimilarAyahIndex.shared.phraseCount(surah: 115, ayah: 1), 0)
        XCTAssertEqual(SimilarAyahIndex.shared.phraseCount(surah: 1, ayah: 8), 0)
        XCTAssertEqual(SimilarAyahIndex.shared.phraseCount(surah: 114, ayah: 7), 0)
    }
}

/// The map on a Repeated Phrase page (`PhraseJunction.of`): where the ayahs of a phrase part, for every
/// phrase of the pack against the bundled text, and the rules on a text small enough to read.
final class PhraseJunctionTests: XCTestCase {
    private func phrase(_ occurrences: [String: [ClosedRange<Int>]]) -> MutashabihatStore.Phrase {
        MutashabihatStore.Phrase(id: 1, sourceKey: "1:1", sourceSpan: 0...1, count: occurrences.count,
                                 ayahCount: occurrences.count, surahCount: 1, occurrences: occurrences)
    }

    private func bundledText(_ key: String) -> String? {
        let parts = key.split(separator: ":").compactMap { Int($0) }
        return QuranData.shared.ayah(surah: parts[0], ayah: parts[1])?.rawArabicText(surahId: parts[0], qiraahOverride: "")
    }

    func testTheWaysOfASmallText() throws {
        let text = ["1:1": "قَالَ رَبِّ ٱغۡفِرۡ لِي", "1:2": "قَالَ رَبِّ ٱغۡفِرۡ لِيۖ", "1:3": "قَالَ رَبِّۚ",
                    "1:4": "قَالَ رَبِّ هَبۡ لِي مِن لَّدُنكَ", "1:5": "قَالَ رَبِّ ۞ ٱغۡفِرۡۖ لِي"]
        let junction = try XCTUnwrap(PhraseJunction.of(phrase(text.mapValues { _ in [0...1] }), originKey: "1:4") { text[$0] })
        XCTAssertEqual(junction.shared, ["قَالَ", "رَبِّ"])
        // The ayah you came from first, then the way most ayahs take, then mushaf order.
        XCTAssertEqual(junction.ways.map(\.keys), [["1:4"], ["1:1", "1:2", "1:5"], ["1:3"]])
        XCTAssertEqual(junction.ways.map(\.isOrigin), [true, false, false])
        // Three words of each at most; a sign standing alone is no word.
        XCTAssertEqual(junction.ways.map(\.words), [["هَبۡ", "لِي", "مِن"], ["ٱغۡفِرۡ", "لِي"], []])
        XCTAssertEqual(junction.ways.map(\.ends), [false, true, true])
    }

    /// The ayahs of a phrase are alike, not identical: the junction is only what all of them say.
    func testTheJunctionIsWhatEveryAyahSays() throws {
        let text = ["1:1": "فَٱللَّهُ غَفُورٌ رَّحِيمٌ لَّهُم", "1:2": "إِنَّ ٱللَّهَ غَفُورٞ رَّحِيمٞ يَعۡلَمُ"]
        let spans = ["1:1": [0...1], "1:2": [0...2]]
        let junction = try XCTUnwrap(PhraseJunction.of(phrase(spans), originKey: "1:2") { text[$0] })
        // "رحيم" is outside the first ayah's phrase, and both still say it.
        XCTAssertEqual(junction.shared, ["غَفُورٞ", "رَّحِيمٞ"])
        XCTAssertEqual(junction.ways.map(\.words), [["يَعۡلَمُ"], ["لَّهُم"]])
        // One shared word is no junction, and neither is one way on.
        let one = ["1:1": "رَبِّ ٱغۡفِرۡ", "1:2": "رَبِّ هَبۡ"], same = ["1:1": "قَالَ رَبِّ", "1:2": "قَالَ رَبِّ"]
        XCTAssertNil(PhraseJunction.of(phrase(one.mapValues { _ in [0...1] }), originKey: "1:1") { one[$0] })
        XCTAssertNil(PhraseJunction.of(phrase(same.mapValues { _ in [0...1] }), originKey: "1:1") { same[$0] })
    }

    /// A vowel is a difference; what only the next word changes (the open tanween, a waqf sign) is not.
    func testVowelsPartTheWaysAndSignsDoNot() {
        XCTAssertNotEqual(PhraseWay.compared("ٱلۡعَذَابُ"), PhraseWay.compared("ٱلۡعَذَابِ"))
        XCTAssertEqual(PhraseWay.compared("عَلِيمٌ"), PhraseWay.compared("عَلِيمٞ"))
        XCTAssertEqual(PhraseWay.compared("قَلِيلٗا"), PhraseWay.compared("قَلِيلًاۚ"))
        XCTAssertEqual(PhraseWay.plainWord("۞"), "")
        XCTAssertEqual(PhraseWay.plainWord("ٱللَّهِۖ"), "ٱللَّهِ")
    }

    func testEveryPhraseOfThePack() throws {
        var seen = Set<Int>(), maps = 0
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                for phrase in MutashabihatStore.shared.phrases(surah: surah.id, ayah: ayah.id) where seen.insert(phrase.id).inserted {
                    guard let junction = PhraseJunction.of(phrase, originKey: phrase.sourceKey, text: bundledText) else { continue }
                    maps += 1
                    let ways = junction.ways
                    XCTAssertGreaterThan(ways.count, 1, "phrase \(phrase.id)")
                    XCTAssertGreaterThan(junction.shared.count, 1, "phrase \(phrase.id)")
                    XCTAssertEqual(Set(ways.flatMap(\.keys)), Set(phrase.occurrences.keys), "phrase \(phrase.id)")
                    // One phrase of the pack (1782) is defined from an ayah outside its own list: then no way is
                    // marked as the one you came from.
                    XCTAssertEqual(ways.first?.isOrigin, phrase.occurrences[phrase.sourceKey] != nil, "phrase \(phrase.id)")
                    XCTAssertEqual(ways.map(\.id), Array(ways.indices))
                    // What the page promises: every ayah on a way says the shared words and then the way's own.
                    for way in ways {
                        let line = (junction.shared + way.words).map(PhraseWay.compared).joined(separator: " ")
                        for key in way.keys {
                            let said = WordTokens.tokens(in: try XCTUnwrap(bundledText(key)))
                                .map(PhraseWay.plainWord).filter { !$0.isEmpty }.map(PhraseWay.compared).joined(separator: " ")
                            XCTAssertTrue(" \(said) ".contains(" \(line) "), "phrase \(phrase.id), \(key)")
                            if way.ends { XCTAssertTrue(said.hasSuffix(line), "phrase \(phrase.id), \(key)") }
                            // The words painted in the ayah's row are the way's words, at their own places.
                            let tokens = WordTokens.tokens(in: try XCTUnwrap(bundledText(key)))
                            let painted = try XCTUnwrap(way.places[key]).map { PhraseWay.compared(PhraseWay.plainWord(tokens[$0])) }
                            let words = way.words.map(PhraseWay.compared)
                            XCTAssertEqual(painted.isEmpty, words.isEmpty, "phrase \(phrase.id), \(key)")
                            XCTAssertTrue(words.isEmpty || painted.count % words.count == 0, "phrase \(phrase.id), \(key)")
                            for (index, word) in painted.enumerated() {
                                XCTAssertEqual(word, words[index % words.count], "phrase \(phrase.id), \(key)")
                            }
                        }
                    }
                }
            }
        }
        XCTAssertEqual(seen.count, 814)
        XCTAssertEqual(maps, 496)
    }

    /// The map over the similar ayahs: the longest phrase that parts, or no map at all.
    func testTheRowOpensTheLongestPhraseThatParts() throws {
        var rows = 0, without = 0
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let key = "\(surah.id):\(ayah.id)"
                let phrases = MutashabihatStore.shared.phrases(surah: surah.id, ayah: ayah.id)
                guard !phrases.isEmpty else { continue }
                let parting = phrases.filter { PhraseJunction.of($0, originKey: key, text: bundledText) != nil }
                let row = PhraseJunction.first(in: phrases, originKey: key)
                XCTAssertEqual(row?.phrase.id, parting.first?.id, key)
                if let row { rows += 1; XCTAssertGreaterThan(row.junction.ways.count, 1, key) } else { without += 1 }
            }
        }
        XCTAssertGreaterThan(rows, 0)
        XCTAssertGreaterThan(without, 0)
        print("PARTING ROWS \(rows), ayahs with phrases and no map \(without)")
        XCTAssertNil(PhraseJunction.first(in: [], originKey: "1:1"))
    }

    /// Iblis's refusal: four ayahs, four ways on from the two words they share.
    func testIblisRefused() throws {
        let phrase = try XCTUnwrap(MutashabihatStore.shared.phrases(surah: 2, ayah: 34).first { $0.occurrences["15:31"] != nil })
        let junction = try XCTUnwrap(PhraseJunction.of(phrase, originKey: "2:34", text: bundledText))
        XCTAssertEqual(junction.shared.map(PhraseWay.compared), ["إِلَّآ", "إِبۡلِيسَ"].map(PhraseWay.compared))
        XCTAssertEqual(junction.ways.map(\.keys), [["2:34"], ["15:31"], ["20:116"], ["38:74"]])
        XCTAssertEqual(junction.ways.map(\.ends), [false, false, true, false])
        // The page's own ayah is "This ayah" on the map, never its number as well.
        XCTAssertEqual(junction.ways.map { $0.others(than: "2:34") }, [[], ["15:31"], ["20:116"], ["38:74"]])
    }
}
