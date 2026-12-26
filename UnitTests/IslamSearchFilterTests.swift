import XCTest
@testable import iPhone

/// The Islam tab's search after the 2026-11-24 pass (Abu: "Searching up Arabic or for verses and
/// Hadiths in Islam shows nothing", "Support similar searching and filtering search stuff in Islam as
/// there is in Quran"): Arabic without harakat, the quotes' Arabic, references to an ayah or a hadith,
/// numbers matched whole, and the filters (Match, Words, Without, Topics).
final class IslamSearchFilterTests: XCTestCase {
    private let everyHome = Set(IslamArticleHome.allCases)

    private func hits(_ text: String, _ filters: IslamSearchFilters = IslamSearchFilters()) -> [IslamArticleSearch.ContentHit] {
        IslamArticleSearch.contentHits(IslamSearchQuery(text, filters: filters), homes: everyHome, filters: filters, limit: 500)
    }

    // MARK: Arabic

    func testArabicWithoutHarakatFindsTheVowelledPages() {
        XCTAssertFalse(hits("توحيد").isEmpty, "the pages write تَوحِيد")
        XCTAssertFalse(hits("الاستواء").isEmpty, "Imam Malik's answer writes الِاستِوَاءُ")
    }

    func testTheQuotesArabicIsSearched() {
        let found = hits("ليس كمثله شيء")
        XCTAssertTrue(found.contains { $0.article.id == "AsmaSifatView" }, "42:11 is quoted there")
        XCTAssertTrue(found.contains { $0.snippetIsArabic }, "the window is the ayah's Arabic")
    }

    func testTheMushafSpellingMeetsTheTypedOne() {
        // ٱلسَّمَٰوَٰتِ in the ayah cards: the dagger alif read as a full alif (the second lane).
        XCTAssertFalse(hits("السماوات والارض").isEmpty)
    }

    // MARK: References

    func testQuranReferences() {
        XCTAssertEqual(IslamScriptureReference.parse("2:255"), .ayahs(surah: 2, first: 255, last: 255))
        XCTAssertEqual(IslamScriptureReference.parse("Quran 52:35-36"), .ayahs(surah: 52, first: 35, last: 36))
        XCTAssertEqual(IslamScriptureReference.parse("٤٢:١١"), .ayahs(surah: 42, first: 11, last: 11))
        XCTAssertNil(IslamScriptureReference.parse("2:287"), "al-Baqarah has 286 ayahs")
        XCTAssertNil(IslamScriptureReference.parse("115:1"))
        XCTAssertNil(IslamScriptureReference.parse("mercy"))
    }

    func testAVerseReferenceListsThePassagesThatCiteIt() {
        let found = hits("42:11")
        XCTAssertFalse(found.isEmpty)
        for hit in found {
            XCTAssertTrue(hit.section.text.contains("42:11"), "\(hit.article.id) › \(hit.section.heading)")
        }
    }

    func testAHadithReferenceIsExact() throws {
        guard case let .hadith(slug, number, _)? = IslamScriptureReference.parse("bukhari 1") else {
            return XCTFail("bukhari 1 is a hadith reference")
        }
        XCTAssertEqual(slug, "bukhari")
        XCTAssertEqual(number, 1)
        let found = hits("bukhari 1")
        XCTAssertFalse(found.isEmpty, "Bukhari 1 (actions are by intentions) is quoted")
        let exact = try NSRegularExpression(pattern: #"Bukh[aā]{1,2}r[iī] 1\b(?![\d])"#)
        for hit in found {
            let text = hit.section.text
            XCTAssertNotNil(exact.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                            "\(hit.article.id) › \(hit.section.heading) does not cite Bukhari 1")
        }
        XCTAssertFalse(hits("Sahih Muslim 867").isEmpty)
    }

    // MARK: Words

    func testNumbersMatchWhole() {
        XCTAssertEqual(IslamSearchQuery.count("1", in: "bukhari 1385 and 1", rule: .contains), 1)
        XCTAssertEqual(IslamSearchQuery.count("25", in: "the 25 prophets 2501", rule: .contains), 1)
    }

    func testMatchRules() {
        let text = IslamArticles.fold("The prayer of those who pray, and spray.")
        XCTAssertEqual(IslamSearchQuery.count("pray", in: text, rule: .contains), 3)
        XCTAssertEqual(IslamSearchQuery.count("pray", in: text, rule: .startsWith), 2)
        XCTAssertEqual(IslamSearchQuery.count("pray", in: text, rule: .wholeWord), 1)
    }

    func testPhraseStepsOverPunctuation() {
        var filters = IslamSearchFilters()
        filters.combine = .phrase
        let text = IslamArticles.fold("Allah, the Most High; and the Most Great.")
        XCTAssertTrue(IslamSearchQuery("allah the most", filters: filters).matches(text))
        XCTAssertFalse(IslamSearchQuery("the allah", filters: filters).matches(text))
        filters.combine = .allWords
        XCTAssertTrue(IslamSearchQuery("great allah", filters: filters).matches(text))
        filters.combine = .anyWord
        XCTAssertTrue(IslamSearchQuery("zzqx great", filters: filters).matches(text))
    }

    func testWithoutLeavesAPassageOut() {
        var filters = IslamSearchFilters()
        filters.excluded = "fire"
        let text = IslamArticles.fold("Paradise and the Fire")
        XCTAssertFalse(IslamSearchQuery("paradise", filters: filters).matches(text))
        XCTAssertTrue(IslamSearchQuery("paradise", filters: filters).matches(IslamArticles.fold("Paradise and its gardens")))
    }

    // MARK: Filters

    func testTopicsNarrowTheArticles() {
        var filters = IslamSearchFilters()
        filters.groups = ["stories/THE 25 PROPHETS NAMED IN THE QURAN"]
        let found = hits("mercy", filters)
        XCTAssertFalse(found.isEmpty)
        XCTAssertTrue(found.allSatisfy { $0.entry?.group == "THE 25 PROPHETS NAMED IN THE QURAN" })
        let titles = IslamArticleSearch.titleHits("ibrahim", homes: everyHome, filters: filters)
        XCTAssertTrue(titles.allSatisfy { $0.group == "THE 25 PROPHETS NAMED IN THE QURAN" })
    }

    // MARK: Several words, and terms between commas (2026-11-30)

    /// Abu: "if I did Bukhari Shia or Shia Bukhari I can see Bukhari quote about Shias/rafidha". A passage
    /// takes a word from its article's name, and the one most ABOUT the query leads.
    func testAWordFromTheArticlesNameCounts() {
        let imams = "AL-BUKHĀRĪ AND THE IMĀMS ON THE RĀFIḌAH"
        for query in ["Bukhari Shia", "Shia Bukhari", "bukhari rafidha", "rafidah bukhari"] {
            let first = hits(query).first
            XCTAssertEqual(first?.article.id, "ShiaAnswerView", query)
            XCTAssertEqual(first?.section.heading, imams, query)
        }
        XCTAssertEqual(hits("Tirmidhi Shia").first?.section.heading, "AT-TIRMIDHĪ'S NARRATIONS ON ABŪ BAKR AND ʿUMAR")
        XCTAssertTrue(hits("Shia Bukhari").first?.snippet.contains("al-Bukhārī") ?? false, "the window is about al-Bukhari")
    }

    func testCommasAskForEveryTerm() {
        let query = IslamSearchQuery("abu bakr, umar")
        XCTAssertEqual(query.terms ?? [], [["abu", "bakr"], ["umar"]])
        XCTAssertNotNil(query.score("abu bakr and umar"))
        XCTAssertNil(query.score("abu umar bakr"), "abu bakr is one term, its words together")
        XCTAssertFalse(hits("abu bakr, umar").isEmpty)
    }

    func testBestMatchPutsTheStrongestFirst() {
        var filters = IslamSearchFilters()
        filters.sort = .relevance
        let query = IslamSearchQuery("mercy", filters: filters)
        let found = IslamArticleSearch.contentHits(query, homes: everyHome, filters: filters)
        let scores = found.compactMap { query.score($0.section.folded, $0.section.foldedArabic) }
        XCTAssertEqual(scores, scores.sorted(by: >))
    }

    // MARK: The duas themselves (`DuaSearch`, 2026-12-24)

    private func duas(_ text: String, _ filters: IslamSearchFilters = IslamSearchFilters()) async -> [DuaSearch.Hit] {
        let collections = await DuaLibrary.shared.loaded()
        return DuaSearch.hits(text, collections: collections, filters: filters)
    }

    func testADuaIsFoundByItsWordsInAnyOfItsThreeForms() async throws {
        // The dua of travel (43:13), by its Arabic without marks, its transliteration and its meaning. The mushaf writes
        // سُبۡحَٰنَ with a small alif; it is typed with a full one or with none.
        for typed in ["سبحان الذي سخر لنا هذا", "سبحن الذي سخر لنا هذا", "sakhkhara lana hadha", "has provided this for us though"] {
            let found = await duas(typed)
            let first = try XCTUnwrap(found.first, typed)
            XCTAssertTrue(first.item.arabicText.removingArabicDiacriticsAndSigns.contains("سخر"), typed)
        }
        // The line under each is cut around the words, in the mushaf's spelling of them too.
        for hit in await duas("سبحان الذي سخر") {
            XCTAssertTrue(hit.arabic.removingArabicDiacriticsAndSigns.contains("سخر"), "\(hit.id): \(hit.arabic)")
        }
    }

    func testASearchOfBothDuaLibrariesListsADuaOnce() async {
        let found = await duas("سخر لنا هذا")
        let said = found.map { IslamArticles.fold($0.item.arabicText).filter(\.isLetter) }
        XCTAssertEqual(said.count, Set(said).count)
        XCTAssertEqual(found.map(\.id).count, Set(found.map(\.id)).count)
    }

    func testEveryDuaFoundOpensAPageThatHoldsIt() async throws {
        let library = try XCTUnwrap(HisnDuasStore.shared.loaded())
        let found = await duas("allahumma")
        XCTAssertGreaterThan(found.count, 40)
        var shelves = 0, chapters = 0
        for hit in found {
            switch hit.place {
            case .collection(let collection):
                shelves += 1
                XCTAssertTrue(collection.items.contains { $0.id == hit.id }, hit.id)
            case .chapter(let chapter):
                chapters += 1
                XCTAssertTrue(HisnDuaLibraryView.collection(for: chapter, library: library).items.contains { $0.id == hit.id }, hit.id)
            }
        }
        XCTAssertGreaterThan(shelves, 0)
        XCTAssertGreaterThan(chapters, 0)
    }

    func testTheDuaSearchFollowsTheFilters() async {
        let open = await duas("forgive")
        XCTAssertFalse(open.isEmpty)

        var without = IslamSearchFilters()
        without.excluded = "parents"
        let left = await duas("forgive", without)
        XCTAssertLessThan(left.count, open.count)
        XCTAssertFalse(left.contains { $0.item.translation.lowercased().contains("parents") })

        var hidden = IslamSearchFilters()
        hidden.hiddenKinds = [.duas]
        let none = await duas("forgive", hidden)
        XCTAssertTrue(none.isEmpty)

        // A reference is the scripture row's, and a citation is not a dua's words.
        let reference = await duas("2:255")
        XCTAssertTrue(reference.isEmpty)
        let cited = await duas("tirmidhi")
        XCTAssertTrue(cited.allSatisfy { IslamArticles.fold($0.item.translation).contains("tirmidhi") })
    }
}
