#if os(iOS)
import XCTest
@testable import iPhone

/// Who differs most, how often the meaning changes, who eases a hamzah, and the one rule for a difference that
/// is real (2026-12-29). The articles write some of these figures out, so a changed table must change them too:
/// "How Often the Meaning Changes" (BeliefsViews.swift, QiraatView) and "How Often Each Happens" beside it.
final class QiraatFurthestTests: XCTestCase {
    private typealias R = Settings.Riwayah
    private let words = QiraatWordNumbers.make()
    private func voice(_ tag: String) -> Int { QiraatRoster.voice(tag)!.index }

    // MARK: The meaning

    func testHowOftenTheMeaningChanges() {
        func count(_ sense: QiraatSense) -> Int { words.places.filter { $0.sense == sense }.count }
        XCTAssertEqual(words.places.count, 1_636)
        XCTAssertEqual([count(.changes), count(.same), count(.unmarked)], [673, 943, 20])
        for sense in QiraatSense.allCases {
            XCTAssertEqual(QiraatPlaceSet.browse(ways: nil, kind: nil, sense: sense).places(in: words).count, count(sense))
        }
    }

    // MARK: Who differs most

    func testWhoStandsFurthestFromHafs() throws {
        let partings = QiraatParting.from(voice(R.hafsTag), in: words.places)
        XCTAssertEqual(partings.count, 19)
        let most = try XCTUnwrap(QiraatParting.holders(partings, of: \.total, most: true))
        XCTAssertEqual(most.tags, [R.qunbul]); XCTAssertEqual(most.count, 709)
        let meaning = try XCTUnwrap(QiraatParting.holders(partings, of: \.changes, most: true))
        XCTAssertEqual(meaning.tags, [R.ibnWardan]); XCTAssertEqual(meaning.count, 301)
        let closest = try XCTUnwrap(QiraatParting.holders(partings, of: \.total, most: false))
        XCTAssertEqual(closest.tags, [R.shubah]); XCTAssertEqual(closest.count, 394)
    }

    func testAPairStandsAsFarFromEitherSide() {
        let all = QiraatRoster.voices.map { QiraatParting.from($0.index, in: words.places) }
        func between(_ a: Int, _ b: Int) -> QiraatParting? { all[a].first { $0.voice.index == b } }
        for a in 0..<20 { for b in 0..<20 where a < b {
            XCTAssertEqual(between(a, b)?.total, between(b, a)?.total)
            XCTAssertEqual(between(a, b)?.changes, between(b, a)?.changes)
        } }
        XCTAssertEqual(between(voice(R.khalaf), voice(R.ibnWardan))?.total, 873)
        XCTAssertEqual(all.flatMap { $0 }.map(\.total).max(), 873)
        for list in all { XCTAssertEqual(list.map(\.total), list.map(\.total).sorted(by: >)) }
    }

    func testWhoReadsMostOnHisOwn() {
        let lone = QiraatLoneReadings.all(in: words.places)
        XCTAssertEqual(lone.map(\.total).reduce(0, +), words.aloneImam.reduce(0, +))
        XCTAssertEqual(lone.first?.imam.index, QiraatRoster.voice(R.ibnWardan)?.imam)
        XCTAssertEqual(lone.first?.total, 104)
        XCTAssertEqual(lone.last?.total, 0)
    }

    // MARK: The hamzah

    func testEveryRiwayahHasOneHabitWithTheHamzah() {
        let listed = QiraatHamzah.Habit.allCases.flatMap(\.tags)
        XCTAssertEqual(listed.count, 20)
        XCTAssertEqual(Set(listed), Set(QiraatRoster.voices.map(\.tag)))
        XCTAssertEqual(QiraatHamzah.Habit.always.tags.count, 4)
        XCTAssertEqual(Set(QiraatHamzah.Habit.stopping.tags), [R.khalaf, R.khallad, R.hisham])
    }

    func testAHamzahIsEasedOnlyByWhoStopsThere() {
        for tag in [R.khalaf, R.khallad] {
            for word in ["مُؤۡمِنُونَ", "ٱلۡمُؤۡمِنِينَ", "ٱلسَّمَآءِ", "يَسۡتَهۡزِءُونَ"] {
                XCTAssertTrue(QiraatHamzah.easesAtStop(word, tag: tag), word)
            }
            // The word's own first hamzah, and a word with none.
            for word in ["أَنفُسَهُمۡ", "بِأَنَّ", "ٱلۡعَٰلَمِينَ"] { XCTAssertFalse(QiraatHamzah.easesAtStop(word, tag: tag), word) }
        }
        XCTAssertTrue(QiraatHamzah.easesAtStop("ٱلسَّمَآءِ", tag: R.hisham))
        XCTAssertFalse(QiraatHamzah.easesAtStop("مُؤۡمِنُونَ", tag: R.hisham))
        XCTAssertFalse(QiraatHamzah.easesAtStop("مُؤۡمِنُونَ", tag: R.hafsTag))
    }

    func testAyahsThatEndOnAnEasedHamzah() async {
        await QuranData.shared.waitUntilLoaded()
        XCTAssertEqual(QiraatHamzah.ayahsEndingOnOne(), 311)
    }

    // MARK: A real difference

    /// "for no real changes it doesn't consider hamza a real change like mu'minun versus muuminun", and "should we
    /// hide differences in just hamzatul wasl?? Cause it's just a written convention".
    func testWhatIsHeardIsReal() {
        XCTAssertTrue(QiraatLetters.isHeardApart("مُومِنُونَ", from: "مُؤۡمِنُونَ"))
        XCTAssertTrue(QiraatLetters.isHeardApart("مَلِكِ", from: "مَٰلِكِ"))
        XCTAssertTrue(QiraatLetters.isHeardApart("عَلَيۡهُمۡ", from: "عَلَيۡهِمۡ"))
        // The joining alef with the wasl sign, or with the dot of the Madinan prints.
        XCTAssertFalse(QiraatLetters.isHeardApart("اُ۬للَّهُ", from: "ٱللَّهُ"))
        XCTAssertFalse(QiraatLetters.isHeardApart("ٱلۡحَمۡدُ", from: "ٱلۡحَمۡدُ"))
        // What only the next word makes: a pronoun's meem drawn out.
        XCTAssertFalse(QiraatLetters.isHeardApart("عَلَيۡهِمُۥ", from: "عَلَيۡهِمۡ"))
    }

    /// A print's own spelling is no difference, and a last vowel is one though a stop takes it away.
    func testSpellingAloneIsNotHeard() {
        for (theirs, hafs) in [("وَجِيٓءَ", "وَجِاْيٓءَ"), ("لَإِاْلَى", "لَإِلَى"), ("اَ۬لذِينَ", "ٱلَّذِينَ"), ("اٰتَيۡنَا", "ءَاتَيۡنَا"), ("اَت۪يٰكَ", "أَتَىٰكَ")] {
            XCTAssertFalse(QiraatLetters.isHeardApart(theirs, from: hafs), theirs)
            XCTAssertFalse(QiraatLetters.endsOtherwise(theirs, than: hafs), theirs)
        }
        for (theirs, hafs) in [("كَيۡدَ", "كَيۡدِ"), ("دَرَجَٰتِ", "دَرَجَٰتٖ"), ("بَٰلِغٌ", "بَٰلِغُ")] {
            XCTAssertTrue(QiraatLetters.endsOtherwise(theirs, than: hafs), theirs)
        }
        // An open tanween and a closed one are one vowel.
        XCTAssertFalse(QiraatLetters.endsOtherwise("عَلِيمٞ", than: "عَلِيمٌ"))
    }

    // MARK: Ayahs that end inside one another

    /// The 16 places where a riwayah's ayah ends inside a Hafs ayah and its next runs on past the end: both sides are
    /// taken whole there, so no riwayah seems to lack words it reads (71:23 showed ten of them without half the ayah).
    @MainActor
    func testAyahsThatCrossAreComparedWhole() async throws {
        let quranData = QuranData.shared
        await quranData.waitUntilLoaded()
        _ = await quranData.qiraatTexts()
        let expected: [Int: Set<String>] = [
            2: ["219-220"], 3: ["3-4", "48-49"], 7: ["29-30"], 10: ["22-23"], 11: ["82-83"], 18: ["84-86", "85-86"], 20: ["88-89"],
            40: ["15-16", "71-72"], 53: ["28-30"], 56: ["49-50"], 65: ["2-3"], 71: ["23-24"], 72: ["22-23"],
        ]
        for (surah, places) in expected {
            var found = Set<String>()
            for tag in QiraatRoster.voices.map(\.tag) where !tag.isEmpty {
                guard let alignment = QiraahComparison.alignment(surahID: surah, tag: tag, quranData: quranData) else { continue }
                var owns: [ClosedRange<Int>: ClosedRange<Int>] = [:]
                for (own, span) in alignment.hafsRangeForRiwayah {
                    let whole = QiraahComparison.whole(hafs: span, owns: own...own, surahID: surah, tag: tag, quranData: quranData)
                    guard whole.hafs.count > 1, whole.owns.count > 1 else { continue }
                    found.insert("\(whole.hafs.lowerBound)-\(whole.hafs.upperBound)")
                    // The same answer from whichever of its ayahs it is asked.
                    XCTAssertEqual(owns[whole.hafs] ?? whole.owns, whole.owns, "\(tag) \(surah):\(own)")
                    owns[whole.hafs] = whole.owns
                }
            }
            XCTAssertEqual(found, places, "surah \(surah)")
        }
        // What the Explorer then shows: the one word of 71:23 the ten read in two ways, and nobody without the rest.
        let tags = QiraatRoster.voices.map(\.tag).filter { !$0.isEmpty }
        let nuh = await QiraatPlaceBuilder.build(surah: 71, hafsAyah: 23, tags: tags, everyDifference: false, quranData: quranData, annotate: false)
        XCTAssertEqual(nuh.sites.count, 1)
        XCTAssertEqual(nuh.sites.first?.readings.count, 2)
    }

    // MARK: The article's pictures

    func testTheSevenKindsHaveTheirWords() {
        XCTAssertEqual(QiraatSevenKindsBody.kinds.map(\.id), Array(1...7))
        for kind in QiraatSevenKindsBody.kinds {
            let rows = QiraatVariantsStore.shared.junctures(surah: kind.surah, ayah: kind.ayah)
            XCTAssertTrue(rows.indices.contains(kind.row), kind.title)
            XCTAssertEqual(rows[kind.row].readings.count, 2, kind.title)
            // Whether the meaning changes, as the card's own words say it.
            XCTAssertEqual(rows[kind.row].category == "A", ["A vowel, and the meaning", "A letter, and the meaning", "A letter, the writing and the meaning", "The order of the words"].contains(kind.title),
                           "\(kind.title): \(rows[kind.row].category)")
        }
    }

    func testARowOfTheTableIsACard() throws {
        let path = try XCTUnwrap(QiraatVariantsStore.shared.junctures(surah: 1, ayah: 6).first)
        let site = QiraatSite(path)
        XCTAssertTrue(site.readings.first?.tags.contains(R.hafsTag) ?? false)
        XCTAssertEqual(site.readings.flatMap(\.tags).count, 20)
        XCTAssertEqual(Set(site.readings.last?.tags ?? []), [R.qunbul, R.ruways])
    }
}
#endif
