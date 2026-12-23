import XCTest
@testable import iPhone

/// The Fortress of the Muslim's Arabic as the app's face draws it (Scripts/build_hisn_duas.py,
/// `clean_arabic`). The import stretched letters with tatweel, and the KFGQPC face drew a final ya
/// after one broken, its dots out of place (Abu, 2026-12-20, the Dua of the Day's قِنـي); it also set
/// a space before its punctuation, which left the mark alone at the edge of a line.
final class HisnDuasTextTests: XCTestCase {
    private var library: HisnDuasStore.Library!

    override func setUpWithError() throws {
        library = try XCTUnwrap(HisnDuasStore.shared.loaded(), "Fortress pack missing")
    }

    func testNoEntryStretchesItsLetters() {
        for entry in library.entries {
            XCTAssertFalse(entry.arabic.contains("\u{0640}"), "hisn \(entry.id) arabic has a tatweel")
            if let dua = entry.duaArabic {
                XCTAssertFalse(dua.contains("\u{0640}"), "hisn \(entry.id) dua words have a tatweel")
            }
        }
    }

    func testNoSpaceBeforeArabicPunctuation() throws {
        let loose = try NSRegularExpression(pattern: "[\\u0600-\\u06FF] +[.،؛:!؟]")
        for entry in library.entries {
            let text = entry.arabic
            let hit = loose.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
            XCTAssertNil(hit, "hisn \(entry.id): a space before its punctuation")
        }
    }

    /// The entry the report was about, as it now reads.
    func testBeforeSleepingDuaReadsWhole() throws {
        let entry = try XCTUnwrap(library.entries.first { $0.id == "hisn-104" })
        XCTAssertEqual(entry.arabic, "اللَّهُمَّ قِنِي عَذَابَكَ يَوْمَ تَبْعَثُ عِبَادَك.")
    }

    // MARK: Sources and grades (Scripts/hisn_grades.py, 2026-12-22)

    /// Words the book gives that are not a hadith of the Prophet, or that no grader the app knows has graded.
    private let ungraded: Set<String> = ["hisn-75a", "hisn-145", "hisn-160", "hisn-161", "hisn-204", "hisn-225"]

    /// A dua's grade is the shelf's own: the same hadith never has one grade on its card and another in the Hadith tab.
    func testEveryDuaIsGradedAsItsHadithIs() throws {
        for entry in library.entries {
            XCTAssertEqual(entry.grades.isEmpty, ungraded.contains(entry.id), "\(entry.id) \(entry.grades)")
            guard let shelf = entry.shelf else { continue }
            let reference = try XCTUnwrap(HadithQuoteReference(shelf), shelf)
            let verdicts = try XCTUnwrap(HadithQuoteSource.grades(reference), "\(entry.id): \(shelf) is not on the shelf")
            if ungraded.contains(entry.id) { continue }
            if reference.slug == "bukhari" || reference.slug == "muslim" {
                XCTAssertEqual(entry.grades.map(\.grade), ["Sahih"], entry.id)
            } else {
                // The book's own grader may follow the pack's.
                XCTAssertEqual(Array(entry.grades.prefix(verdicts.count)), verdicts.map { DuaGrade(name: $0.name, grade: $0.grade) }, "\(entry.id) \(shelf)")
            }
            XCTAssertTrue(entry.grades.contains { HadithVerdictTier.of($0.grade) != nil }, "\(entry.id): no verdict names a grade")
        }
        XCTAssertGreaterThan(library.entries.filter { $0.shelf != nil }.count, 245)
    }

    /// The nine al-Albani graded weak stay in the book under that grade, and are never the Dua of the Day.
    func testWeakDuasAreNamedAndNeverPutForward() {
        XCTAssertEqual(Set(library.entries.filter(\.isWeak).map(\.number)), ["18", "31", "80", "81", "83", "87", "89", "98", "177"])
        XCTAssertEqual(HisnDuasStore.shared.duaOfTheDay()?.isWeak, false)
    }

    /// The source notes read as English: no stray marks of the scan they came from, and none is empty.
    func testSourceNotesAreClean() throws {
        let junk = try NSRegularExpression(pattern: #"[§«»{}|\\^~]|Mdjah|Kitdb|Athkdr|Jdm|Wdbil|Hadil\b|\?[A-Z]|\s[,;:]|  |\d/ \d"#)
        for entry in library.entries {
            XCTAssertFalse(entry.reference.isEmpty, entry.id)
            XCTAssertNil(junk.firstMatch(in: entry.reference, range: NSRange(entry.reference.startIndex..., in: entry.reference)), "\(entry.id): \(entry.reference)")
        }
    }

    /// A number inside a dua is not how many times it is said: "Lord of the seven heavens" once read "Recite 7x".
    func testRepeatCountsAreTheBooksOwn() {
        let counts = Dictionary(uniqueKeysWithValues: library.entries.map { ($0.number, $0.repeatCount) })
        for once in ["74", "75a", "102", "107", "129", "140", "187", "199", "208", "225"] { XCTAssertEqual(counts[once], 1, once) }
        for (number, times) in ["83": 7, "91": 100, "92": 10, "93": 100, "96": 100, "98": 10, "148": 7, "255": 10] { XCTAssertEqual(counts[number], times, number) }
    }

    /// Every page of duas opens with a picture that is drawn.
    @MainActor func testEveryDuaPageHasAScene() {
        for category in library.categories {
            XCTAssertNotNil(DuaScenes.chapter(category.id).flatMap { ArticleScenes.all[$0] }, "\(category.number) \(category.label)")
        }
        XCTAssertEqual(DuaScenes.chapters.count, library.categories.count, "no chapter is painted that the book does not have")
        for title in library.collections.map(\.label) + DuaLibrary.shared.collections.map(\.title) {
            XCTAssertNotNil(DuaScenes.titled[title].flatMap { ArticleScenes.all[$0] }, title)
        }
    }
}
