import XCTest
@testable import iPhone

/// The compilers' chapter headings (HadithChapterHeadings.bin, built by
/// Scripts/build_hadith_chapter_headings.py): the file must hold exactly as many rows as each book has,
/// read the script's sample rows back as the script wrote them, and agree with itself (a row's heading
/// is the last one standing above it). A rebuild of a book's pack without a rerun of the script fails here.
@MainActor
final class HadithChapterHeadingsTests: XCTestCase {
    private var shelves: [String: HadithBookData] = [:]
    private func shelf(_ slug: String) throws -> HadithBookData {
        if let known = shelves[slug] { return known }
        let url = try XCTUnwrap(HadithPack.bundledURL(slug), slug)
        let data = HadithBookData(pack: try XCTUnwrap(HadithPack(slug: slug, url: url), slug))
        shelves[slug] = data
        return data
    }

    func testEveryBookHoldsItsRowsAndTheSamplesReadBack() throws {
        let index = HadithChapterHeadingIndex.shared
        XCTAssertTrue(index.isBundled, "HadithChapterHeadings.bin is not bundled")
        XCTAssertEqual(HadithChapterHeadingSamples.counts.count, 9)
        for (slug, count) in HadithChapterHeadingSamples.counts {
            XCTAssertEqual(index.rowCount(slug: slug), try shelf(slug).hadiths.count, "\(slug): the book's rows moved; rerun the script")
            XCTAssertEqual(index.rowCount(slug: slug), count.rows, slug)
            XCTAssertEqual(index.headingCount(slug: slug), count.headings, slug)
            XCTAssertEqual(index.anchorCount(slug: slug), count.anchors, slug)
        }
        for sample in HadithChapterHeadingSamples.rows {
            let book = try shelf(sample.slug)
            let name = "\(sample.slug) \(sample.citation)"
            XCTAssertTrue(book.hadiths.indices.contains(sample.row), name)
            XCTAssertEqual(book.hadiths[sample.row].citation, sample.citation, name)
            let above = index.headingsAbove(slug: sample.slug, row: sample.row)
            XCTAssertEqual(above.map(\.english).joined(separator: " | "), sample.above, name)
            XCTAssertEqual(index.heading(slug: sample.slug, row: sample.row)?.english ?? "", sample.belongsTo, name)
            XCTAssertEqual(above.first?.hasOpening ?? false, sample.opens, name)
        }
        // Bulugh al-Maram is left out; outside a book, nothing and no crash.
        XCTAssertFalse(index.covers(slug: "bulugh_almaram"))
        XCTAssertNil(index.heading(slug: "bukhari", row: -1))
        XCTAssertNil(index.heading(slug: "bukhari", row: 1_000_000))
        XCTAssertNil(index.heading(slug: "nowhere", row: 0))
        XCTAssertTrue(index.headingsAbove(slug: "nowhere", row: 0).isEmpty)
        XCTAssertTrue(index.placements(slug: "bukhari", rows: 5..<5).isEmpty)
    }

    /// A row a heading stands above belongs to the last heading standing there, every heading has an
    /// English title, and no text carries the abbreviated honorifics
    /// the builder writes as the hadiths do ("(ﷺ)").
    func testEveryPlacementAgreesWithItsRows() throws {
        let index = HadithChapterHeadingIndex.shared
        for slug in HadithChapterHeadingSamples.counts.keys {
            let rows = try XCTUnwrap(index.rowCount(slug: slug))
            let placements = index.placements(slug: slug, rows: 0..<rows)
            XCTAssertEqual(placements.values.filter { !$0.above.isEmpty }.count, index.anchorCount(slug: slug), slug)
            for (row, placement) in placements {
                if let last = placement.above.last {
                    XCTAssertEqual(index.heading(slug: slug, row: row), last, "\(slug) row \(row)")
                }
                for heading in placement.above + placement.trailing + placement.closing {
                    // English always (some have no Arabic, and show their English alone), except al-Bukhari's
                    // three untitled ones, which are his opening words alone. None says only "Chapter".
                    XCTAssertTrue(!heading.english.isEmpty || (heading.arabic.isEmpty && heading.hasOpening),
                                  "\(slug) heading \(heading.id)")
                    XCTAssertNotEqual(heading.english, "Chapter", "\(slug) heading \(heading.id)")
                    XCTAssertNotEqual(heading.arabic, "باب", "\(slug) heading \(heading.id)")
                    for text in [heading.english, heading.openingEnglish, heading.closingEnglish] {
                        XCTAssertFalse(text.contains("(pbuh)") || text.contains("[SAW]"), "\(slug) heading \(heading.id): \(text)")
                    }
                }
            }
            // A chapter's placements are the book's, cut to it.
            let book = try shelf(slug)
            for chapter in book.chapters.prefix(3) {
                let range = chapter.firstRow..<(chapter.firstRow + chapter.rowCount)
                let part = index.placements(slug: slug, rows: range)
                XCTAssertEqual(part, placements.filter { range.contains($0.key) }, "\(slug) chapter \(chapter.id)")
            }
        }
    }

    /// The book search finds a heading by its English and by its Arabic, without marks, and points at
    /// the row it stands above.
    func testSearchFindsAHeadingInEitherScript() throws {
        let index = HadithChapterHeadingIndex.shared
        let english = index.search(slug: "bukhari", query: HadithFold.query("divine revelation started"), limit: 5)
        XCTAssertEqual(english.matches.first?.row, 0)
        XCTAssertGreaterThanOrEqual(english.total, 1)
        // Words the shared fold leaves alone: sunnah.com writes this title's "الوحى" with alif maqsura,
        // which the fold reads as alif, so a query spelled "الوحي" misses it here as in the hadiths.
        let arabic = index.search(slug: "bukhari", query: HadithFold.query("كَيْفَ كانَ بَدْءُ"), limit: 5)
        XCTAssertEqual(arabic.matches.first?.row, 0)
        // al-Bukhari's Book of Tafsir puts Surat Maryam's hadiths back under Maryam's own headings.
        let maryam = index.search(slug: "bukhari", query: HadithFold.query("Surat Maryam"), limit: 5)
        let row = try XCTUnwrap(maryam.matches.first?.row)
        XCTAssertEqual(try shelf("bukhari").hadiths[row].citation, "4730")
        XCTAssertTrue(index.search(slug: "bukhari", query: HadithFold.query("zzqqxx"), limit: 5).matches.isEmpty)
        XCTAssertTrue(index.search(slug: "nowhere", query: HadithFold.query("prayer"), limit: 5).matches.isEmpty)
    }

    /// ad-Darimi's source names no chapter in English, so the app does (`addedEnglishChapterNames`): each name
    /// is on the chapter whose Arabic says the same, and a search for it finds that chapter.
    func testDarimisChaptersHaveEnglishNames() throws {
        let darimi = try shelf("darimi")
        XCTAssertEqual(darimi.chapters.count, 24)
        XCTAssertEqual(Set(darimi.chapters.map(\.id)), Set(try XCTUnwrap(HadithBookData.addedEnglishChapterNames["darimi"]).keys))
        XCTAssertEqual(darimi.chapters[0].english, "Introduction")
        XCTAssertEqual(darimi.position(of: darimi.chapters[0]), 0)
        for (word, name) in [("الطهارة", "Purification"), ("الزكاة", "Zakāt"), ("الصوم", "Fasting"), ("المناسك", "The Rites of Ḥajj"),
                             ("الرؤيا", "Dreams"), ("السير", "Military Expeditions"), ("الرقاق", "Softening the Heart"),
                             ("الوصايا", "Wills"), ("القرآن", "Virtues of the Quran")] {
            let chapter = try XCTUnwrap(darimi.chapters.first { $0.foldArabic.contains(HadithFold.arabic(word)) }, word)
            XCTAssertEqual(chapter.english, name)
            XCTAssertEqual(chapter.foldEnglish, HadithFold.english(name))
        }
        for chapter in darimi.chapters { XCTAssertFalse(chapter.english.isEmpty, chapter.arabic) }
    }

    /// A chapter is never called by its book's title: with no English name, the Arabic one is the title.
    func testAChapterWithNoEnglishNameIsCalledByItsArabicOne() throws {
        let unnamed = HadithBookData.Chapter(id: 4, arabic: "كِتَابُ الصَّوم", english: "", foldArabic: "", foldEnglish: "",
                                             firstRow: 0, rowCount: 1)
        XCTAssertTrue(unnamed.titleIsArabic)
        XCTAssertEqual(unnamed.displayTitle, unnamed.arabic)
        for book in HadithCatalogBook.all {
            let data = try shelf(book.slug)
            for chapter in data.chapters where data.chapters.count > 1 {
                XCTAssertFalse(chapter.displayTitle.isEmpty, "\(book.slug) \(chapter.id)")
                XCTAssertNotEqual(chapter.displayTitle(in: book), book.displayTitle, "\(book.slug) \(chapter.id)")
            }
        }
        let bukhari = try XCTUnwrap(shelf("bukhari").chapters.first)
        XCTAssertEqual(bukhari.titleIsArabic, AppLanguage.isArabicScript)
    }
}
