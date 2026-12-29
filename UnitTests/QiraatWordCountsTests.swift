import XCTest
@testable import iPhone

/// The counts behind Riwayah Statistics, The Bare Letters and a surah's Qiraah Stats (QiraatWordCounts.json.xz).
final class QiraatWordCountsTests: XCTestCase {

    private func pack() throws -> QiraatWordCounts { try XCTUnwrap(QiraatWordCounts.shared) }

    func testThePackHoldsEveryRiwayahAndSurah() throws {
        let pack = try pack()
        XCTAssertEqual(pack.hafsWords, 77_430)
        XCTAssertEqual(pack.hafsSurahs.count, 114)
        XCTAssertEqual(pack.hafsSurahs.reduce(0, +), 77_430)
        XCTAssertEqual(Set(pack.riwayat.map(\.tag)), Set(QiraatRoster.voices.map(\.tag)).subtracting([Settings.Riwayah.hafsTag]))
        for riwayah in pack.riwayat {
            XCTAssertEqual(riwayah.surahs.count, 114, riwayah.tag)
            XCTAssertEqual(riwayah.surahs.reduce(.init(), +), riwayah.total, riwayah.tag)
            for (surah, count) in riwayah.surahs.enumerated() {
                XCTAssertLessThanOrEqual(count.said, pack.hafsSurahs[surah], "\(riwayah.tag) \(surah + 1)")
            }
        }
    }

    /// The Riwayah Statistics tables are typed in the page (the article index reads them there).
    func testTheStatisticsPageSaysWhatThePackCounted() throws {
        let pack = try pack()
        for (row, tag) in zip(QiraatTextAnalysis.rows, QiraatCountNumbers.rowTags) {
            guard let riwayah = pack.riwayah(tag) else {
                XCTAssertEqual(tag, Settings.Riwayah.hafsTag)
                XCTAssertEqual(row.alike, 77_430)
                continue
            }
            XCTAssertEqual(row.words, riwayah.words, tag)
            XCTAssertEqual(row.byRule, riwayah.total.rules, tag)
            XCTAssertEqual(row.otherForm, riwayah.total.word, tag)
            XCTAssertEqual(row.letters, riwayah.total.bare, tag)
            XCTAssertEqual(row.alike + row.byRule + row.otherForm, 77_430, tag)
        }
        for pair in pack.pairs {
            XCTAssertTrue(QiraatTextAnalysis.pairs.contains { $0.alike == 77_430 - pair.said && $0.otherForm == pair.word }, pair.first)
        }
    }

    /// Every place the bare letters part has its cities and its page, and each reader keeps to a copy.
    func testEveryPlaceTheLettersPartIsExplained() throws {
        let pack = try pack()
        let city = pack.places.filter { $0.kind == .city }
        XCTAssertEqual(city.count, 44)
        XCTAssertEqual(pack.places.count, 49)
        for place in city {
            XCTAssertFalse(place.cities.isEmpty, place.reference)
            XCTAssertNotNil(place.page, place.reference)
        }
        for place in pack.places {
            XCTAssertFalse(place.readers.isEmpty, place.reference)
            XCTAssertFalse(place.hafsEnglish.isEmpty, place.reference)
            XCTAssertFalse(place.otherEnglish.isEmpty, place.reference)
        }
        // 2:116: the copy of Sham has no waw, and Ibn Amir's two narrators read it so.
        let waw = try XCTUnwrap(pack.places.first { $0.reference == "2:116" })
        XCTAssertEqual(waw.cities, [.sham])
        XCTAssertEqual(Set(waw.readers), [Settings.Riwayah.hisham, Settings.Riwayah.ibnDhakwan])
        // 9:100: the copy of Makkah adds min.
        XCTAssertEqual(pack.places.first { $0.reference == "9:100" }?.cities, [.makkah])
    }

    /// Every word read as another word or form has its English somewhere.
    func testEveryReadingHasItsEnglish() throws {
        let meanings = try pack().meanings
        XCTAssertEqual(meanings.words, meanings.row + meanings.elsewhere + meanings.same)
        XCTAssertEqual(meanings.words, 2_295)
        var missing: [String] = []
        QiraatVariantsStore.shared.walk { surah, ayah, juncture, _ in
            if juncture.readings.contains(where: { $0.english.trimmingCharacters(in: .whitespaces).isEmpty }) { missing.append("\(surah):\(ayah)") }
        }
        XCTAssertEqual(missing, [])
    }

    /// A surah's list holds that surah's places and no other's.
    func testASurahsPlaces() {
        let numbers = QiraatWordNumbers.make()
        let places = QiraatPlaceSet.surah(2).places(in: numbers)
        XCTAssertFalse(places.isEmpty)
        XCTAssertTrue(places.allSatisfy { $0.surah == 2 })
        XCTAssertEqual((1...114).map { QiraatPlaceSet.surah($0).places(in: numbers).count }.reduce(0, +), numbers.places.count)
    }

    /// The Legend's notes on a riwayah: whether al-Fatihah's basmalah has a number is what its own text says,
    /// and every rule a print colors says what Hafs does there.
    @MainActor func testTheLegendNotesMatchTheTexts() async throws {
        XCTAssertTrue(QiraahOwnWay.ways(of: Settings.Riwayah.hafsTag).isEmpty)
        for voice in QiraatRoster.voices where voice.tag != Settings.Riwayah.hafsTag {
            let ways = QiraahOwnWay.ways(of: voice.tag)
            XCTAssertEqual(Set(ways.map(\.id)).count, ways.count, voice.tag)
            XCTAssertNotNil(ways.first { $0.id == "surahs" }, voice.tag)
            for entry in QiraahTajweedStore.shared.legend(for: voice.tag) {
                XCTAssertNotNil(QiraahTajweedStore.hafsBeside[entry.key], "\(voice.tag) \(entry.key)")
            }
            let numbered = QiraatTextAnalysis.countingTraditions.first { $0.1 == QiraatTextAnalysis.rows[QiraatCountNumbers.rowTags.firstIndex(of: voice.tag) ?? 0].ayahs }
            let kufanOrMakkan = [6_236, 6_220].contains(numbered?.1 ?? 0)
            XCTAssertEqual(ways.first { $0.id == "fatihah" }?.hafs == nil, kufanOrMakkan, voice.tag)
        }
    }
}
