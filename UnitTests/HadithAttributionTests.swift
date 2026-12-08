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
            if let data = bookData(slug) {
                XCTAssertEqual(data.hadiths.count, rows, "\(slug): the book's rows moved; rerun the script")
            }
        }
        for sample in HadithAttributionSamples.rows {
            guard let data = bookData(sample.slug), let hadith = data.hadith(numbered: sample.idInBook) else {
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

    /// Hadith qudsi (2026-11-30): the rows the script's rule was checked on by hand, and its count.
    /// "I am as My servant thinks of Me" and "O My servants" are qudsi; the hadith of intentions, a man
    /// saying "Allah is more just than that", the prayer's "Rabbana wa lakal-hamd" and a quoted verse
    /// are not.
    func testHadithQudsi() throws {
        let index = HadithAttributionIndex.shared
        for sample in HadithAttributionSamples.qudsi {
            let book = try XCTUnwrap(HadithCatalogBook.bySlug[sample.slug])
            let data = try XCTUnwrap(HadithStore.shared.book(book))
            let hadith = try XCTUnwrap(data.hadith(numbered: sample.idInBook), "\(sample.slug):\(sample.idInBook)")
            XCTAssertEqual(index.isQudsi(slug: sample.slug, row: hadith.row), sample.isQudsi, "\(sample.slug):\(sample.idInBook)")
        }
        let total = HadithAttributionSamples.rowCounts.keys.reduce(0) { $0 + index.qudsiRows(slug: $1).count }
        XCTAssertEqual(total, HadithAttributionSamples.qudsiCount)
        XCTAssertEqual(index.qudsiRows(slug: "qudsi40").count, HadithAttributionSamples.rowCounts["qudsi40"])
        XCTAssertFalse(index.isQudsi(slug: "bukhari", row: -1))
    }

    /// Agreed upon (2026-11-30): the hadith of intentions in al-Bukhari, Muslim, Riyad and the Forty;
    /// "Islam is built on five" though Muslim's chain names its Companion "عبد الله" alone. Not Umar's
    /// hadith of Jibril (al-Bukhari has it only from Abu Hurayrah), nor Muslim's Introduction.
    func testAgreedUpon() throws {
        let index = HadithAttributionIndex.shared
        for sample in HadithAttributionSamples.agreed {
            let book = try XCTUnwrap(HadithCatalogBook.bySlug[sample.slug])
            let data = try XCTUnwrap(HadithStore.shared.book(book))
            let hadith = try XCTUnwrap(data.hadith(numbered: sample.idInBook), "\(sample.slug):\(sample.idInBook)")
            XCTAssertEqual(index.isAgreedUpon(slug: sample.slug, row: hadith.row), sample.isAgreed, "\(sample.slug):\(sample.idInBook)")
        }
        var total = 0
        for (slug, rows) in HadithAttributionSamples.rowCounts {
            total += (0..<rows).filter { index.isAgreedUpon(slug: slug, row: $0) }.count
        }
        XCTAssertEqual(total, HadithAttributionSamples.agreedCount)
        XCTAssertFalse(index.isAgreedUpon(slug: "bukhari", row: -1))
    }

    /// The grade each verdict names (`HadithVerdictTier`), and the range a row's graders come to: the
    /// hadith's own grade where a grader gives it beside the chain's, "Hasan Sahih" sahih.
    func testEachVerdictIsReadForItsRung() {
        XCTAssertEqual(HadithVerdictTier.of("Sahih"), .sahih)
        XCTAssertEqual(HadithVerdictTier.of("Hasan Sahih"), .sahih)
        XCTAssertEqual(HadithVerdictTier.of("Da'if"), .daif)
        XCTAssertEqual(HadithVerdictTier.of("Very Da'if"), .daif)
        XCTAssertEqual(HadithVerdictTier.of("Mawdu"), .mawdoo)
        XCTAssertEqual(HadithVerdictTier.of("Mawdu’"), .mawdoo)
        XCTAssertEqual(HadithVerdictTier.of("Hasan because of corroborating evidence; this is a Da'if isnad"), .hasan)
        XCTAssertEqual(HadithVerdictTier.of("Sanad Da'if wal-Hadīth Hasan"), .hasan)
        XCTAssertEqual(HadithVerdictTier.of("Sahih hadeeth; this is a Da'if isnad"), .sahih)
        XCTAssertEqual(HadithVerdictTier.of("Sahih lighairihi, but this isnad is Da'if because of the weakness of Jabir al-Ju'fi"), .sahih)
        XCTAssertEqual(HadithVerdictTier.of("Da'if Munkar, and the Sahih version is 19 days as in a previous hadith."), .daif)
        XCTAssertEqual(HadithVerdictTier.of("Mauquf Da'if"), .daif)
        XCTAssertNil(HadithVerdictTier.of("Maqtu"))
        XCTAssertNil(HadithVerdictTier.of("Mauquf"))

        let mixed = HadithVerdicts(slug: "nasai", grades: [("Al-Albani", "Da'if"), ("Darussalam", "Sahih"), ("Zubair Ali Zai", "Hasan")])
        XCTAssertEqual(mixed?.lowest, .daif)
        XCTAssertEqual(mixed?.highest, .sahih)
        XCTAssertEqual(mixed?.agree, false)
        XCTAssertEqual(HadithVerdicts(slug: "bukhari", grades: [])?.tiers, [.sahih])
        XCTAssertEqual(HadithVerdicts(slug: "muslim", grades: [], chapterId: 1)?.tiers, [.sahih])
        XCTAssertNil(HadithVerdicts(slug: "muslim", grades: [], chapterId: 0), "Muslim's Introduction is his own words")
        XCTAssertNil(HadithVerdicts(slug: "ahmed", grades: []))
        XCTAssertNil(HadithVerdicts(slug: "abudawud", grades: [("", "Maqtu")]))
        // The search's grade filter reads the same rungs.
        XCTAssertEqual(HadithSearchFilters.classes(slug: "tirmidhi", grades: [("", "Hasan because of corroborating evidence; this is a Da'if isnad")]), [.hasan])
        XCTAssertEqual(HadithSearchFilters.classes(slug: "tirmidhi", grades: [("", "Hasan Sahih")]), [.sahih, .hasan])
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
        let index = HadithAttributionIndex.shared
        // The file still holds Hisn al-Muslim, which left the shelf for the Dua screen (2026-12-06):
        // the shelf's counts are the file's less the books the shelf no longer carries.
        let offShelf = HadithAttributionSamples.rowCounts.keys.filter { HadithCatalogBook.bySlug[$0] == nil }
        XCTAssertEqual(offShelf, ["hisn_almuslim"])
        var totals = HadithAttributionSamples.totals
        for slug in offShelf {
            let byAttribution = index.counts(slug: slug)
            for kind in totals.indices { totals[kind] -= byAttribution[kind] }
        }
        let offShelfAgreed = offShelf.reduce(0) { $0 + index.rows(slug: $1, .agreed).count }
        let offShelfQudsi = offShelf.reduce(0) { $0 + index.rows(slug: $1, .qudsi).count }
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
        // The marks' sections (2026-11-30): what the attribution file marks, every book's copy.
        XCTAssertEqual(counts.count(HadithClass(.agreed)), HadithAttributionSamples.agreedCount - offShelfAgreed)
        XCTAssertEqual(counts.count(HadithClass(.qudsi)), HadithAttributionSamples.qudsiCount - offShelfQudsi)
        XCTAssertEqual(counts.marks[.qudsi]?["qudsi40"], HadithAttributionSamples.rowCounts["qudsi40"])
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
        XCTAssertEqual(HadithClass.parse("Agreed upon"), HadithClass(.agreed))
        XCTAssertEqual(HadithClass.parse("muttafaq ‘alayh"), HadithClass(.agreed))
        XCTAssertEqual(HadithClass.parse("حديث متفق عليه"), HadithClass(.agreed))
        XCTAssertEqual(HadithClass.parse("hadith qudsi"), HadithClass(.qudsi))
        XCTAssertEqual(HadithClass.parse("الأحاديث القدسية"), HadithClass(.qudsi))
        XCTAssertNotEqual(HadithClass(.agreed).id, HadithClass(.qudsi).id)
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
        // A mark's page lists by idInBook: the hadith of intentions; and since 2026-12-01, when the
        // engine's chains (sunnah.com's tags) carry al-Bukhari 50 to Abu Hurayrah as they carry Muslim 9,
        // Jibril's hadith from Abu Hurayrah too, which Mishkat cites as agreed upon.
        let agreed = HadithClass(.agreed).rows(in: bukhari)
        XCTAssertTrue(agreed.contains(1))
        XCTAssertTrue(agreed.contains(8))
        XCTAssertTrue(agreed.contains(50))
        let qudsi40 = try XCTUnwrap(HadithCatalogBook.bySlug["qudsi40"])
        XCTAssertEqual(HadithClass(.qudsi).rows(in: qudsi40).count, HadithAttributionSamples.rowCounts["qudsi40"])
    }

    /// A book's rows: through the shelf, or straight from its pack for a book the pack still counts
    /// but the shelf has left (Hisn al-Muslim, 2026-12-06, now on the Dua screen only).
    private func bookData(_ slug: String) -> HadithBookData? {
        if let book = HadithCatalogBook.bySlug[slug] { return HadithStore.shared.book(book) }
        guard let url = HadithPack.bundledURL(slug), let pack = HadithPack(slug: slug, url: url) else { return nil }
        return HadithBookData(pack: pack)
    }

    private func attribution(_ slug: String, _ idInBook: Int) -> HadithAttribution? {
        guard let book = HadithCatalogBook.bySlug[slug], let data = HadithStore.shared.book(book),
              let hadith = data.hadith(numbered: idInBook) else { return nil }
        return HadithAttributionIndex.shared.attribution(slug: slug, row: hadith.row)
    }
}
