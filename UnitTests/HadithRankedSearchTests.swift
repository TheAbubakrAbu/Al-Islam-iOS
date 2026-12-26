import XCTest
@testable import iPhone

/// The ranked hadith lane (`HadithRankedSearch`), against the shipped shelf. Each test pins an order
/// that was measured WRONG before 2026-10-02, when rows of equal worth came out in book order and one
/// word in a chapter's name outranked the hadith itself.
final class HadithRankedSearchTests: XCTestCase {

    private typealias Shelf = [(book: HadithCatalogBook, data: HadithBookData)]

    private func shelf() async -> Shelf {
        var books: Shelf = []
        for book in HadithCatalogBook.all {
            if let data = await HadithStore.shared.openOffMain(book) { books.append((book, data)) }
        }
        HadithVocabulary.shared.buildIfNeeded(books: books.map(\.data))
        return books
    }

    /// The shelf, and it must open WHOLE: a pack that fails to decode is the regression this suite
    /// exists to catch, and a skip reported it as SUCCEEDED (the sibling suites fail in that case).
    private func openedShelf() async throws -> Shelf {
        let books = await shelf()
        XCTAssertEqual(books.count, HadithCatalogBook.all.count, "the shelf did not open whole")
        guard books.count == HadithCatalogBook.all.count else { throw ShelfError.incomplete }
        return books
    }

    private enum ShelfError: Error { case incomplete }

    private struct Row {
        let reference: String
        let text: String
    }

    private func search(_ query: String, in books: Shelf, cap: Int = 8) throws -> (rows: [Row], outcome: HadithRankedSearch.ShelfOutcome, query: HadithRankedSearch.Query) {
        let parsed = try XCTUnwrap(HadithRankedSearch.parse(query, vocabulary: HadithVocabulary.shared))
        let outcome = HadithRankedSearch.rankShelf(books: books, query: parsed, cap: cap)
        let rows = outcome.top.map { hit -> Row in
            let entry = books[hit.bookIndex]
            let hadith = entry.data.hadiths[hit.row]
            let text = hadith.allText
            return Row(reference: "\(entry.book.slug):\(hadith.idInBook)", text: parsed.isArabic ? text.arabic : text.text)
        }
        return (rows, outcome, parsed)
    }

    /// A short narration that is ABOUT the word leads a long one that mentions it once.
    func testShortFocusedNarrationLeads() async throws {
        let books = try await openedShelf()
        let patience = try search("patience", in: books)
        XCTAssertEqual(patience.rows.first?.reference, "bukhari:1260")
        for row in patience.rows { XCTAssertLessThan(row.text.count, 600, row.reference) }

        let honesty = try search("honesty", in: books)
        XCTAssertTrue(honesty.rows.first?.text.contains("When honesty is lost") ?? false)
    }

    /// One word of several in a chapter's name does not make the chapter about the query.
    func testPartOfAChapterNameIsNotAboutTheQuery() async throws {
        let books = try await openedShelf()
        let found = try search("actions are by intentions", in: books, cap: 5)
        XCTAssertFalse(found.outcome.relaxed)
        for row in found.rows {
            let text = row.text.lowercased()
            XCTAssertTrue(text.contains("actions") && text.contains("intention"), "\(row.reference): \(row.text.prefix(80))")
        }
    }

    /// "abu" in "The Musnad of Abu Bakr" is not a reason for its narrations to lead a search for Abu
    /// Hurayrah. Once every book spelled the name alike, the first five were all that chapter's.
    func testPartOfANameInAChapterNameEarnsNothing() async throws {
        let books = try await openedShelf()
        for query in ["abu huraira", "abu hurairah", "Abū Hurayrah", "أبي هريرة", "abu dharr", "ibn abbas", "anas bin malik", "umm salama"] {
            let found = try search(query, in: books, cap: 8)
            XCTAssertFalse(found.outcome.relaxed, query)
            print("NAMEPARTS \(query): \(found.rows.map(\.reference).joined(separator: " "))")
            let chapters = found.outcome.top.compactMap { hit -> String? in
                let data = books[hit.bookIndex].data
                let id = data.hadiths[hit.row].chapterId
                return data.chapters.first { $0.id == id }.map { "\(books[hit.bookIndex].book.slug) \($0.english)" }
            }
            XCTAssertFalse(chapters.allSatisfy { $0.hasPrefix("ahmed ") }, "\(query): \(chapters)")
        }
    }

    /// A chapter whose name IS the query still lifts its narrations, but never a stub with no text.
    func testChapterAboutTheQueryLeadsWithoutStubs() async throws {
        let books = try await openedShelf()
        let anger = try search("anger", in: books)
        XCTAssertTrue(anger.rows.first?.reference.hasPrefix("aladab_almufrad:") ?? false)
        for row in anger.rows {
            XCTAssertFalse(row.text.hasPrefix("A variant of the previous hadith"), row.reference)
        }
    }

    /// A chapter that names a GROUP of narrators (the Musnad's books: "the Women", "the Ansar") is
    /// not about its name. Before the rule "النساء" gave 194 of its first 200 places to rows of the
    /// Women's musnad that never mention women; its rows are found by their own words now. A
    /// Companion's own musnad keeps its worth, as it always had.
    func testNarratorGroupChaptersAreNotAboutTheirNames() async throws {
        let books = try await openedShelf()
        let ahmed = try XCTUnwrap(books.first { $0.book.slug == "ahmed" })
        // every book of the Musnad after the Ten is a group, and the musnads of the Ten are not
        for chapter in ahmed.data.chapters {
            let ownMusnad = (1...7).contains(chapter.id) || (108...111).contains(chapter.id)
            XCTAssertEqual(HadithRankedSearch.namesNarratorGroup(chapterID: chapter.id, slug: "ahmed"), !ownMusnad,
                           "\(chapter.id) \(chapter.english)")
        }
        XCTAssertFalse(HadithRankedSearch.namesNarratorGroup(chapterID: 31, slug: "bukhari"))

        for query in ["النساء", "الأنصار", "الصحابة"] {
            let found = try search(query, in: books, cap: 200)
            XCTAssertEqual(found.rows.count, 200, query)
            XCTAssertLessThan(found.rows.filter { $0.reference.hasPrefix("ahmed:") }.count, 20, query)
        }
        let umar = try search("umar", in: books)
        XCTAssertFalse(umar.rows.isEmpty)
        for row in umar.rows { XCTAssertTrue(row.reference.hasPrefix("ahmed:"), row.reference) }
    }

    func testSeveralWordsAndTypos() async throws {
        let books = try await openedShelf()
        let anger = try search("controlling anger", in: books)
        XCTAssertFalse(anger.outcome.relaxed)
        XCTAssertEqual(anger.rows.first?.reference, "bukhari:5882")

        let typo = try search("intetion", in: books)
        XCTAssertEqual(typo.query.corrections.map(\.to), ["intention"])
        XCTAssertTrue(typo.rows.first?.text.lowercased().contains("intention") ?? false)

        // The phrase as typed, small words included, is what a narration says.
        let parents = try search("kindness to parents", in: books)
        XCTAssertTrue(parents.rows.first?.text.lowercased().contains("kindness to parents") ?? false)
    }

    func testArabicPhrase() async throws {
        let books = try await openedShelf()
        let found = try search("إنما الأعمال بالنيات", in: books)
        XCTAssertEqual(found.rows.first?.reference, "bukhari:1")
    }

    /// A stem is matched at the START of a word: "kindness" reaches "kind", never "mankind".
    func testStemMatchesAtAWordStartOnly() throws {
        let query = try XCTUnwrap(HadithRankedSearch.parse("kindness", vocabulary: nil))
        let token = try XCTUnwrap(query.tokens.first)
        func worth(_ text: String) -> Int {
            var bytes = Array(text.utf8)
            return bytes.withUnsafeMutableBufferPointer { HadithRankedSearch.tokenHit(token, in: UnsafeBufferPointer($0), weight: 3) }
        }
        XCTAssertEqual(worth("the lord of mankind"), 0)
        XCTAssertGreaterThan(worth("be kind to your neighbour"), 0)
        XCTAssertGreaterThan(worth("kindness is from faith"), worth("be kind to your neighbour"))
    }

    // MARK: Search In (`HadithTextPart`)

    /// Every book on the shelf has its cuts, measured on the rows it ships with.
    func testEveryBookHasItsSearchParts() async throws {
        for entry in try await openedShelf() {
            XCTAssertNotNil(HadithSearchParts.shared.book(entry.book.slug, rows: entry.data.hadiths.count),
                            "\(entry.book.slug): rebuild with Scripts/build_hadith_search_parts.py")
        }
    }

    /// A word in the hadith's text is not in its chain, a narrator's name is, and the two parts
    /// together find what the whole search finds.
    func testChainAndTextAreSearchedApart() async throws {
        let books = try await openedShelf()
        func count(_ query: String, _ part: HadithTextPart) -> Int {
            books.reduce(0) {
                $0 + $1.data.matchingRows(in: 0..<$1.data.hadiths.count, query: HadithFold.query(query), limit: .max, part: part).count
            }
        }
        // Nine rows carry the letters (Uzair, and words such as تعزير around them), every one in its text.
        XCTAssertEqual(count("عزير", .whole), 9)
        XCTAssertEqual(count("عزير", .text), 9)
        XCTAssertEqual(count("عزير", .chain), 0)
        for query in ["سفيان الثوري", "أبي هريرة", "Narrated Abu Huraira", "camel", "Ibn Abbas"] {
            let whole = count(query, .whole), chain = count(query, .chain), text = count(query, .text)
            XCTAssertLessThanOrEqual(max(chain, text), whole, query)
            // Only words lying across the cut are in neither part.
            XCTAssertGreaterThanOrEqual(chain + text, whole * 98 / 100, "\(query): \(chain) + \(text) of \(whole)")
        }
        XCTAssertGreaterThan(count("Narrated Abu Huraira", .chain), count("Narrated Abu Huraira", .text) * 20)
        XCTAssertGreaterThan(count("camel", .text), count("camel", .chain) * 20)
    }

    /// A chain goes on past what interrupts it: "نحوه قال أخبرني" after a second road (al-Bukhari 6), a
    /// "قال الليث حدثني" opening (al-Bukhari 4), and a dash with no partner (al-Bukhari 22).
    func testAChainIsReadToItsCompanion() async throws {
        let books = try await openedShelf()
        let bukhari = try XCTUnwrap(books.first { $0.book.slug == "bukhari" }).data
        for (number, companion) in [(6, "عن ابن عباس"), (4, "أن جابر بن عبد الله الأنصاري"), (22, "أبي سعيد الخدري")] {
            let row = try XCTUnwrap(bukhari.hadiths.first { $0.idInBook == number }).row
            let query = HadithFold.query(companion)
            XCTAssertEqual(bukhari.matchingRows(in: row..<(row + 1), query: query, limit: .max, part: .chain).count, 1, "\(number)")
            XCTAssertEqual(bukhari.matchingRows(in: row..<(row + 1), query: query, limit: .max, part: .text).count, 0, "\(number)")
        }
    }

    /// The ranked lane keeps to the part as well, and a chapter's name is neither the chain nor the text.
    func testRankedLaneKeepsToThePart() async throws {
        let books = try await openedShelf()
        let parsed = try XCTUnwrap(HadithRankedSearch.parse("عزير", vocabulary: HadithVocabulary.shared))
        XCTAssertEqual(HadithRankedSearch.rankShelf(books: books, query: parsed, cap: 8, part: .chain).total, 0)
        XCTAssertGreaterThanOrEqual(HadithRankedSearch.rankShelf(books: books, query: parsed, cap: 8, part: .text).total, 3)
        let ablution = try XCTUnwrap(HadithRankedSearch.parse("ablution", vocabulary: HadithVocabulary.shared))
        for hit in HadithRankedSearch.rankShelf(books: books, query: ablution, cap: 40, part: .text).top {
            let text = books[hit.bookIndex].data.hadiths[hit.row].allText.text.lowercased()
            XCTAssertTrue(text.contains("ablution") || text.contains("wud"), String(text.prefix(120)))
        }
    }

    /// The highlight's range covers the display text's own words up to the matn.
    func testDisplayRangeEndsWithTheChain() async throws {
        let books = try await openedShelf()
        let entry = try XCTUnwrap(books.first { $0.book.slug == "bukhari" })
        let hadith = try XCTUnwrap(entry.data.hadiths.first)
        let arabic = hadith.allText.arabic
        let chain = try XCTUnwrap(HadithSearchParts.shared.arabicDisplayRange(
            of: .chain, slug: "bukhari", rows: entry.data.hadiths.count, row: hadith.row, arabic: arabic))
        let text = try XCTUnwrap(HadithSearchParts.shared.arabicDisplayRange(
            of: .text, slug: "bukhari", rows: entry.data.hadiths.count, row: hadith.row, arabic: arabic))
        XCTAssertEqual(NSMaxRange(chain), text.location)
        XCTAssertEqual(NSMaxRange(text), (arabic as NSString).length)
        let intentions = HadithFold.arabic((arabic as NSString).substring(with: text))
        XCTAssertTrue(intentions.contains("انما الاعمال بالنيات"), intentions)
        XCTAssertFalse(intentions.contains("الحميدي"), intentions)
    }
}
