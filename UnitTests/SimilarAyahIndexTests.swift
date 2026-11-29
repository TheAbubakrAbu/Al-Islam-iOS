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
        XCTAssertEqual(SimilarAyahCountText.full((1, 1)), "1 similar ayah in 1 surah")
        XCTAssertEqual(SimilarAyahCountText.full((4, 1)), "4 similar ayahs in 1 surah")
        XCTAssertEqual(SimilarAyahCountText.full((6, 3)), "6 similar ayahs in 3 surahs")
        XCTAssertEqual(SimilarAyahCountText.short((6, 1)), "6 similar · 1 surah")
    }
}
