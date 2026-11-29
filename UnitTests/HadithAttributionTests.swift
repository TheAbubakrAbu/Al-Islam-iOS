import XCTest
@testable import iPhone

/// Whose words each hadith ends with (HadithAttribution.bin, built by
/// Scripts/build_hadith_attribution.py): the file must place the script's sample rows as the script
/// did, through the app's own row numbers, and hold exactly as many rows as each book has. A rebuild
/// of a book's pack without a rerun of the script fails here.
@MainActor
final class HadithAttributionTests: XCTestCase {
    func testEveryBookHoldsItsRowsAndTheSamplesArePlaced() throws {
        let index = HadithAttributionIndex.shared
        XCTAssertTrue(index.isBundled, "HadithAttribution.bin is not bundled")
        for (slug, rows) in HadithAttributionSamples.rowCounts {
            XCTAssertEqual(index.rowCount(slug: slug), rows, slug)
            if let book = HadithCatalogBook.bySlug[slug], let data = HadithStore.shared.book(book) {
                XCTAssertEqual(data.hadiths.count, rows, "\(slug): the book's rows moved; rerun the script")
            }
        }
        for sample in HadithAttributionSamples.rows {
            guard let book = HadithCatalogBook.bySlug[sample.slug], let data = HadithStore.shared.book(book),
                  let hadith = data.hadith(numbered: sample.idInBook) else {
                XCTFail("\(sample.slug):\(sample.idInBook) is not on the shelf")
                continue
            }
            XCTAssertEqual(index.attribution(slug: sample.slug, row: hadith.row)?.rawValue ?? 0, sample.kind,
                           "\(sample.slug):\(sample.idInBook)")
        }
        // The checked rows (the script's CHECKED): the hadith of intentions is raised, Ibn Umar's word
        // on the sun's decline stops at him, Ibrahim an-Nakha'i's on the wasq is his own.
        XCTAssertEqual(attribution("bukhari", 1), .marfoo)
        XCTAssertEqual(attribution("malik", 19), .mawqoof)
        XCTAssertEqual(attribution("abudawud", 1561), .maqtoo)
        // Outside a book: nothing, and no crash.
        XCTAssertNil(index.attribution(slug: "bukhari", row: -1))
        XCTAssertNil(index.attribution(slug: "bukhari", row: 1_000_000))
        XCTAssertNil(index.attribution(slug: "nowhere", row: 0))
    }

    func testTheTotalsAndTheRowsOfAKind() {
        let index = HadithAttributionIndex.shared
        var totals = [0, 0, 0, 0]
        for (slug, rows) in HadithAttributionSamples.rowCounts {
            for row in 0..<rows {
                totals[index.attribution(slug: slug, row: row)?.rawValue ?? 0] += 1
            }
            let mawqoof = index.rows(slug: slug, [.mawqoof])
            XCTAssertTrue(mawqoof.allSatisfy { index.attribution(slug: slug, row: $0) == .mawqoof }, slug)
        }
        XCTAssertEqual(totals, HadithAttributionSamples.totals)
    }

    /// The Kinds of Hadith page's counts (`HadithKindCounts`): the attribution file's totals, and the
    /// four names by the narrowest point plus the rows without one cover the shelf once.
    func testTheKindsPageCountsAddUp() {
        let counts = HadithKindCounts.shelf()
        let totals = HadithAttributionSamples.totals
        XCTAssertEqual(counts.unplaced, totals[0])
        XCTAssertEqual(counts.count(HadithClass(.marfoo)), totals[1])
        XCTAssertEqual(counts.count(HadithClass(.mawqoof)), totals[2])
        XCTAssertEqual(counts.count(HadithClass(.maqtoo)), totals[3])
        let named = HadithNarrowness.allCases.reduce(0) { $0 + counts.count(HadithClass($1)) }
        XCTAssertEqual(named + counts.notCounted, totals.reduce(0, +))
        XCTAssertEqual(counts.count(.aaHaad), named - counts.count(HadithClass(.mutawaatir)))
        // The shelf's total, which the Hadith tab and the Kinds page state.
        XCTAssertEqual(counts.total, totals.reduce(0, +))
        XCTAssertEqual(counts.total, HadithCatalogBook.all.reduce(0) { $0 + (HadithAttributionIndex.shared.rowCount(slug: $1.slug) ?? 0) })
        XCTAssertGreaterThan(counts.count(HadithClass(.mutawaatir)), 0)
    }

    /// A kind typed alone opens its page; anything else searches its words.
    func testAKindTypedAloneIsReadAndListed() throws {
        XCTAssertEqual(HadithClass.parse("mutawaatir"), HadithClass(.mutawaatir))
        XCTAssertEqual(HadithClass.parse("Mutawatir hadiths"), HadithClass(.mutawaatir))
        XCTAssertEqual(HadithClass.parse("حديث متواتر"), HadithClass(.mutawaatir))
        XCTAssertEqual(HadithClass.parse("mawquf"), HadithClass(.mawqoof))
        XCTAssertEqual(HadithClass.parse("Marfu‘"), HadithClass(.marfoo))
        XCTAssertEqual(HadithClass.parse("maqtoo'"), HadithClass(.maqtoo))
        XCTAssertEqual(HadithClass.parse("ahad"), HadithClass.aaHaad)
        XCTAssertNil(HadithClass.parse("prayer"))
        XCTAssertNil(HadithClass.parse("mutawaatir prayer at night"))
        XCTAssertNil(HadithClass.parse(""))

        let bukhari = try XCTUnwrap(HadithCatalogBook.bySlug["bukhari"])
        let mutawaatir = HadithClass(.mutawaatir).rows(in: bukhari)
        XCTAssertFalse(mutawaatir.isEmpty)
        for id in mutawaatir {
            XCTAssertEqual(HadithIsnadTreeStore.shared.reach(slug: "bukhari", idInBook: id)?.narrowness, .mutawaatir, "bukhari:\(id)")
        }
        let malik = try XCTUnwrap(HadithCatalogBook.bySlug["malik"])
        XCTAssertTrue(HadithClass(.mawqoof).rows(in: malik).contains(19))
    }

    private func attribution(_ slug: String, _ idInBook: Int) -> HadithAttribution? {
        guard let book = HadithCatalogBook.bySlug[slug], let data = HadithStore.shared.book(book),
              let hadith = data.hadith(numbered: idInBook) else { return nil }
        return HadithAttributionIndex.shared.attribution(slug: slug, row: hadith.row)
    }
}
