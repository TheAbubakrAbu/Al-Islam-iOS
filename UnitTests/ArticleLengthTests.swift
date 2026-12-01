import SwiftUI
import XCTest
@testable import iPhone

/// Every article in two versions, Short and Full (2026-11-25): one source with parts marked for one version
/// (ArticleLength.swift), a switch at the top of each page, and the search reading the full article.
final class ArticleLengthTests: XCTestCase {
    private let sections: [ArticleSection] = [
        ArticleSection("SUMMARY", [.text("In short: both."), .facts("musa")]),
        ArticleSection("BOTH", [
            .text("one"),
            .longOnly(.text("two")),
            .shortOnly(.text("bridge")),
            .text("three"),
        ]),
        ArticleSection("DEEP", only: .long, [.text("only in full")]),
        ArticleSection("BRIEF", only: .short, [.text("only in short")]),
        ArticleSection("EMPTY IN SHORT", [.longOnly(.text("all long"))]),
    ]

    func testEachVersionShowsItsOwnParts() {
        let short = ArticleSection.shown(sections, in: .short)
        XCTAssertEqual(short.map(\.heading), ["SUMMARY", "BOTH", "BRIEF"],
                       "a section the short version shows nothing of is left out")
        XCTAssertEqual(short[1].rows.map(\.index), [0, 2, 3])

        let long = ArticleSection.shown(sections, in: .long)
        XCTAssertEqual(long.map(\.heading), ["SUMMARY", "BOTH", "DEEP", "EMPTY IN SHORT"])
        XCTAssertEqual(long[1].rows.map(\.index), [0, 1, 3])
    }

    func testRowsKeepTheirPlaceInTheArticle() {
        // A switch inserts and removes rows; the rows both versions show keep their identity.
        let short = ArticleSection.shown(sections, in: .short)
        let long = ArticleSection.shown(sections, in: .long)
        XCTAssertEqual(short.first { $0.heading == "BOTH" }?.index, long.first { $0.heading == "BOTH" }?.index)
        XCTAssertEqual(long.first { $0.heading == "DEEP" }?.index, 2)
    }

    func testAMarkIsUnwrapped() {
        guard case .text(let prose)? = ArticleBlock.longOnly(.text("x")).shown(in: .long) else {
            return XCTFail("a long-only block draws its block in the full article")
        }
        XCTAssertEqual(prose, "x")
        XCTAssertNil(ArticleBlock.longOnly(.text("x")).shown(in: .short))
        XCTAssertNil(ArticleBlock.shortOnly(.text("x")).shown(in: .long))
    }

    /// Every page with a switch is a catalog article, and its short version is the shorter.
    @MainActor
    func testTheReadingTimesAreForCatalogArticles() {
        for (id, minutes) in ArticleLengths.minutes {
            XCTAssertNotNil(IslamArticleCatalog.byID[id], "\(id) has reading times but is not in the catalog")
            XCTAssertLessThan(minutes.short, minutes.long, "\(id): the short version is not shorter")
        }
    }

    /// The search reads the full article: a page written twice has passages only the full one shows, and a
    /// hit in one of them opens the page in full (`IslamArticle.Section.only`).
    func testTheSearchKnowsWhatOnlyTheFullArticleHas() {
        let written = Set(ArticleLengths.minutes.keys)
        guard !written.isEmpty else { return }
        let flagged = IslamArticles.all.filter { written.contains($0.id) && $0.sections.contains { $0.only == .long } }
        XCTAssertGreaterThan(flagged.count, written.count / 2,
                             "the pack carries no full-only passages: rebuild it with build_islam_corpus.py")
        for article in IslamArticles.all where !written.contains(article.id) {
            XCTAssertFalse(article.sections.contains { $0.only != nil }, "\(article.id) has marks but no reading times")
        }
    }

    // MARK: Diagrams, contents and word roots (2026-11-29)

    /// The Diagrams version is the full article's cards and nothing else of it, under the summary's
    /// opening card.
    func testTheDiagramsKeepTheSummaryAndTheCards() {
        let page: [ArticleSection] = [
            ArticleSection("SUMMARY", [.text("In short: both."), .text("more summary")]),
            ArticleSection("PROSE", [.text("no card here")]),
            ArticleSection("MIXED", [
                .text("one"),
                .longOnly(.term("Niyyah", arabic: "نِيَّة", meaning: "intention")),
                .shortOnly(.stats([ArticleStat("5", "prayers")])),
                .table("T", columns: ["A", "B"], rows: [["1", "2"]]),
            ]),
            ArticleSection("DEEP", only: .long, [.root("salah"), .text("prose")]),
            ArticleSection("BRIEF", only: .short, [.root("zakah")]),
            // Links stay with the cards (2026-11-30): a door, a page's own row, and nothing of the prose.
            ArticleSection("LINKS", [
                .text("prose"),
                .door(.link("https://example.com", title: "A site", subtitle: "Somewhere")),
                .row { AnyView(EmptyView()) },
                .longOnly(.door(.link("https://example.com/full", title: "Full", subtitle: "Only in full"))),
            ]),
        ]
        let shown = ArticleSection.shown(page, in: .diagrams)
        XCTAssertEqual(shown.map(\.heading), ["SUMMARY", "MIXED", "DEEP", "LINKS"])
        XCTAssertEqual(shown[0].rows.map(\.index), [0], "only the summary's opening card")
        XCTAssertEqual(shown[1].rows.map(\.index), [1, 3], "the full article's cards, not the short version's")
        XCTAssertEqual(shown[2].rows.map(\.index), [0])
        XCTAssertEqual(shown[3].rows.map(\.index), [1, 2, 3], "the links, the full article's too, and no prose")
        // The two readings are untouched by the third.
        XCTAssertEqual(ArticleSection.shown(page, in: .long).map(\.heading), ["SUMMARY", "PROSE", "MIXED", "DEEP", "LINKS"])
        XCTAssertEqual(ArticleSection.shown(page, in: .short).map(\.heading), ["SUMMARY", "PROSE", "MIXED", "BRIEF", "LINKS"])
    }

    /// Every article lists its sections, each version its own, and a jump always has a heading to land on.
    @MainActor
    func testTheContentsFollowTheVersion() {
        for entry in IslamArticleCatalog.all {
            XCTAssertNotNil(ArticleLengths.contents[entry.id], "\(entry.id) has no contents: rebuild with build_islam_corpus.py")
        }
        let long = ArticleContents.entries(for: "SalahView", in: .long).map(\.heading)
        let short = ArticleContents.entries(for: "SalahView", in: .short).map(\.heading)
        XCTAssertFalse(long.contains("SUMMARY"), "the summary is the card right under the contents")
        XCTAssertTrue(long.contains("BENEFITS"))
        XCTAssertFalse(short.contains("BENEFITS"), "a section only the full article has is not in the short contents")
        XCTAssertTrue(Set(short).isSubset(of: Set(long)))
        for (id, table) in ArticleLengths.contents {
            for line in table.split(separator: "\n") {
                XCTAssertEqual(line.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false).count, 3, "\(id): \(line)")
            }
            let diagrams = ArticleContents.entries(for: id, in: .diagrams)
            XCTAssertTrue(diagrams.isEmpty || (ArticleLengths.visuals[id] ?? 0) > 0, "\(id) lists diagrams it does not count")
        }
    }

    /// A view-based page's Diagrams version is the list the builder wrote: as many cards as the switch says.
    func testAViewPagesCardsAreTheCountOnItsSwitch() {
        var pages = 0
        for (id, count) in ArticleLengths.visuals {
            guard let sections = ArticleVisuals.sections(for: id) else { continue }
            pages += 1
            let cards = sections.flatMap(\.blocks).filter(\.isVisual)
            XCTAssertEqual(cards.count, count, id)
            XCTAssertEqual(sections.first?.heading, "SUMMARY", "\(id): the diagrams open on the summary card")
            if case .lead? = sections.first?.blocks.first {} else {
                XCTFail("\(id): the diagrams' SUMMARY does not open on the page's lead card")
            }
        }
        XCTAssertGreaterThan(pages, 20)
    }

    /// Every word-origin card an article names is in the table, and every entry is whole.
    func testEveryWordRootIsWhole() {
        XCTAssertEqual(Set(ArticleWordRoots.all.map(\.key)).count, ArticleWordRoots.all.count, "two entries share a key")
        for entry in ArticleWordRoots.all {
            XCTAssertTrue((3...4).contains(entry.letters.count), "\(entry.key): a root is three or four letters")
            XCTAssertEqual(entry.letters.count, entry.latinLetters.count, "\(entry.key): a Latin letter for each root letter")
            XCTAssertFalse(entry.rootMeaning.isEmpty || entry.language.isEmpty || entry.islam.isEmpty, entry.key)
        }
        for id in ArticleLengths.visuals.keys {
            for case .root(let key) in (ArticleVisuals.sections(for: id) ?? []).flatMap(\.blocks) {
                XCTAssertNotNil(ArticleWordRoots.named(key), "\(id) names the root \(key), which the table lacks")
            }
        }
    }
}
