import XCTest
@testable import iPhone

/// A hadith's grading in Arabic (HadithArabicGrades.bin, built by Scripts/build_hadith_arabic_grades.py):
/// the file must hold exactly as many rows as each book has, read the script's sample rows back as the
/// script wrote them, and give every Arabic verdict an English verdict of the same row to stand for. A
/// rebuild of a book's pack without a rerun of the script fails here.
@MainActor
final class HadithArabicGradesTests: XCTestCase {
    /// By the bundled pack, as HadithChainsTests reads a book: Hisn al-Muslim's pack is bundled and
    /// has rows in the file, and is no book of the Hadith catalog.
    private var shelves: [String: HadithBookData] = [:]
    private func shelf(_ slug: String) throws -> HadithBookData {
        if let known = shelves[slug] { return known }
        let url = try XCTUnwrap(HadithPack.bundledURL(slug), slug)
        let data = HadithBookData(pack: try XCTUnwrap(HadithPack(slug: slug, url: url), slug))
        shelves[slug] = data
        return data
    }

    func testEveryBookHoldsItsRowsAndTheSamplesReadBack() throws {
        let index = HadithArabicGradeIndex.shared
        XCTAssertTrue(index.isBundled, "HadithArabicGrades.bin is not bundled")
        for (slug, lines) in HadithArabicGradeSamples.counts {
            let rows = try shelf(slug).hadiths.count
            XCTAssertEqual(index.rowCount(slug: slug), rows, "\(slug): the book's rows moved; rerun the script")
            XCTAssertEqual((0..<rows).filter { index.hasLine(slug: slug, row: $0) }.count, lines, slug)
        }
        for sample in HadithArabicGradeSamples.rows {
            let hadith = try XCTUnwrap(try shelf(sample.slug).hadith(numbered: sample.idInBook), "\(sample.slug):\(sample.idInBook)")
            XCTAssertEqual(hadith.row, sample.row, "\(sample.slug):\(sample.idInBook)")
            let verdicts = index.verdicts(slug: sample.slug, row: hadith.row)
            // The samples are written without marks.
            XCTAssertEqual(HadithArabicGradeLine.joined(verdicts).removingArabicDiacriticsAndSigns, sample.line, "\(sample.slug):\(sample.idInBook)")
            XCTAssertEqual(index.hasLine(slug: sample.slug, row: hadith.row), !sample.line.isEmpty)
        }
        // The Sahihs carry no grading in either language, by design.
        XCTAssertEqual(HadithArabicGradeSamples.counts["bukhari"], 0)
        XCTAssertEqual(HadithArabicGradeSamples.counts["muslim"], 0)
        // Outside a book: nothing, and no crash.
        XCTAssertTrue(index.verdicts(slug: "abudawud", row: -1).isEmpty)
        XCTAssertTrue(index.verdicts(slug: "abudawud", row: 1_000_000).isEmpty)
        XCTAssertTrue(index.verdicts(slug: "nowhere", row: 0).isEmpty)
        XCTAssertFalse(index.hasLine(slug: "nowhere", row: 0))
    }

    /// Every Arabic verdict stands for one English verdict of its row, in the row's order, and no Arabic
    /// is empty or carries a Latin letter (a verdict with no Arabic is left out, never passed through in
    /// English). A rung's plain term names the rung its English names, on every row but the two where
    /// sunnah.com's own Arabic and English differ.
    func testEveryArabicVerdictAnswersAnEnglishOne() throws {
        let index = HadithArabicGradeIndex.shared
        var verdictCount = 0
        var arabicOnly = 0
        var apart: [String] = []
        for (slug, lines) in HadithArabicGradeSamples.counts where lines > 0 {
            let book = try shelf(slug)
            for hadith in book.hadiths where index.hasLine(slug: slug, row: hadith.row) {
                let verdicts = index.verdicts(slug: slug, row: hadith.row)
                let english = hadith.grades
                XCTAssertFalse(verdicts.isEmpty, "\(slug):\(hadith.idInBook)")
                var last = -1
                for verdict in verdicts {
                    verdictCount += 1
                    XCTAssertFalse(verdict.grade.isEmpty || verdict.name.isEmpty, "\(slug):\(hadith.idInBook)")
                    XCTAssertFalse(verdict.grade.unicodeScalars.contains { ("a"..."z").contains($0) || ("A"..."Z").contains($0) },
                                   "\(slug):\(hadith.idInBook) \(verdict.grade)")
                    guard let place = verdict.english else {
                        arabicOnly += 1
                        XCTAssertTrue(english.isEmpty, "\(slug):\(hadith.idInBook)")
                        continue
                    }
                    XCTAssertTrue(english.indices.contains(place), "\(slug):\(hadith.idInBook)")
                    XCTAssertGreaterThan(place, last, "\(slug):\(hadith.idInBook)")
                    last = place
                    if let own = HadithArabicGradeLine.plainTerms[verdict.grade.removingArabicDiacriticsAndSigns], english.indices.contains(place),
                       HadithVerdictTier.of(english[place].grade) != own {
                        apart.append("\(slug):\(hadith.idInBook)")
                    }
                }
            }
        }
        XCTAssertGreaterThan(verdictCount, 80_000)
        XCTAssertEqual(arabicOnly, 5)
        XCTAssertEqual(apart.sorted(), ["abudawud:481", "abudawud:485"])
    }

    /// The line's colours: a verdict takes its English twin's rung, a rung's plain term its own.
    func testTheLineIsColouredByTheRungItNames() throws {
        let english: [(name: String, grade: String)] = [("Al-Albani", "Hasan Sahih"), ("Zubair Ali Zai", "Isnaad Da'if")]
        let first = HadithArabicGradeIndex.Verdict(english: 0, name: "الألباني", grade: "حسن صحيح")
        let second = HadithArabicGradeIndex.Verdict(english: 1, name: "زبير علي زئي", grade: "إسناده ضعيف")
        let alone = HadithArabicGradeIndex.Verdict(english: nil, name: "الألباني", grade: "صحيح دون قوله كذا")
        XCTAssertEqual(HadithArabicGradeLine.tier(first, english: english), .sahih)
        XCTAssertEqual(HadithArabicGradeLine.tier(second, english: english), .daif)
        XCTAssertNil(HadithArabicGradeLine.tier(alone, english: []))
        XCTAssertEqual(HadithArabicGradeLine.joined([first, second]), "حسن صحيح (الألباني) · إسناده ضعيف (زبير علي زئي)")
    }
}
