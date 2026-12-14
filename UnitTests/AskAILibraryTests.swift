import XCTest
@testable import iPhone

/// What Ask AI reads beyond the Quran, the hadith books and the article catalog (AskAILibrary.swift):
/// the Sunnahs, Prophecies and Miracles libraries, the Tajweed and grammar lessons, the Alphabet, the
/// dhikr list and the Hadith Encyclopedia. Every page is read, found by its words, and opens and
/// links back to the page its library shows.
@MainActor
final class AskAILibraryTests: XCTestCase {

    func testEveryShelfHasPages() async {
        let pages = await AskAILibrary.pages()
        var counts: [AskAILibrary.Shelf: Int] = [:]
        for page in pages {
            guard let shelf = AskAILibrary.shelf(of: page.id) else {
                XCTFail("\(page.id) is on no shelf")
                continue
            }
            counts[shelf, default: 0] += 1
            XCTAssertFalse(page.sections.isEmpty, page.id)
        }
        var shelves: [AskAILibrary.Shelf] = [.sunnah, .prophecy, .prophetMiracle, .lesson, .grammar, .letter, .alphabet]
        #if HAS_QURAN
        shelves.append(.miracle)
        #endif
        for shelf in shelves {
            XCTAssertGreaterThan(counts[shelf] ?? 0, 0, "\(shelf) has no pages")
        }
        XCTAssertGreaterThanOrEqual(counts[.letter] ?? 0, 28)
        XCTAssertEqual(Set(pages.map(\.id)).count, pages.count, "two pages share an id")
    }

    func testEveryPageOpensAndLinksToItsOwnPage() async {
        for page in await AskAILibrary.pages() {
            XCTAssertTrue(AskAILibrary.opens(page.id), page.id)
            let link = AskAILibrary.link(for: page.id)
            XCTAssertNotNil(link, page.id)
            if let link {
                XCTAssertEqual(AppLink(url: link.url), link, "\(page.id): \(link.url)")
            }
        }
    }

    func testTheSunnahLibraryAnswersASunnahQuestion() async {
        let hits = await AskAILibrary.search("sunnah waking up", limit: 3)
        XCTAssertTrue(hits.contains { AskAILibrary.shelf(of: $0.article.id) == .sunnah },
                      hits.map(\.article.id).joined(separator: ", "))
    }

    /// A page found by its title or aliases alone: the Byzantines prophecy says "Byzantines", a reader
    /// asks about the Romans. And a grammar topic whose lesson is not written yet still has its page.
    func testAPageIsFoundByItsAliasesAndEveryGrammarTopicHasAPage() async {
        let romans = await AskAILibrary.search("foretell romans", limit: 3)
        XCTAssertEqual(romans.first?.article.id, "Prophecy-byzantines", romans.map(\.article.id).joined(separator: ", "))
        let ids = Set(await AskAILibrary.pages().map(\.id))
        for topic in ArabicGrammarTopic.allCases where topic != .terms {
            XCTAssertTrue(ids.contains(topic.pageID), "\(topic) has no page for Ask AI")
        }
        let idaafah = await AskAILibrary.search("idaafah", limit: 3)
        XCTAssertEqual(idaafah.first?.article.id, ArabicGrammarTopic.idaafah.pageID)
    }

    func testALoneLetterInTheQuestionFindsItsPage() async {
        let page = await AskAILibrary.letterPage(asked: "How is \u{0636} pronounced?")
        XCTAssertEqual(page.map { AskAILibrary.shelf(of: $0.id) }, .letter)
        let word = await AskAILibrary.letterPage(asked: "What does \u{0627}\u{0644}\u{0644}\u{0647} mean?")
        XCTAssertNil(word)
    }

    func testAShelfNamedInTheQuestionIsPreferred() {
        XCTAssertEqual(AskAILibrary.shelvesNamed(in: ["sunnah", "sleeping"]), [.sunnah])
        XCTAssertEqual(AskAILibrary.shelvesNamed(in: ["prophecies"]), [.prophecy])
        XCTAssertTrue(AskAILibrary.shelvesNamed(in: ["tajweed", "rule"]).contains(.lesson))
        XCTAssertTrue(AskAILibrary.shelvesNamed(in: ["charity"]).isEmpty)
    }

    func testTheDhikrListIsASourceAndSitsWithTheDuas() throws {
        let dhikr = try XCTUnwrap(commonDhikrItems.first)
        let source = try XCTUnwrap(AskAISourceFactory.dhikr(dhikr, number: 1))
        XCTAssertEqual(source.kind, .dhikr(number: 1))
        XCTAssertFalse(source.text.isEmpty)
        XCTAssertTrue(AskAIScope.duas.admits(source.kind))
        XCTAssertFalse(AskAIScope.hadith.admits(source.kind))
    }

    func testEncyclopediaPagesSitWithTheHadith() {
        let page = AskAISource.Kind.article(id: IslamArticle.encyclopediaPrefix + "5907", heading: "")
        XCTAssertTrue(AskAIScope.hadith.admits(page))
        XCTAssertEqual(AskAILibrary.shelf(of: IslamArticle.encyclopediaPrefix + "5907"), .encyclopedia)
    }
}
