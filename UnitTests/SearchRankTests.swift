import XCTest
@testable import iPhone

/// `SearchRank`: the order of the rows a list search already matched. It may never add or drop a row.
final class SearchRankTests: XCTestCase {

    private func order(_ names: [String], for query: String) -> [String] {
        SearchRank.sorted(names, by: query) { [$0] }
    }

    func testTheNameItselfLeads() {
        XCTAssertEqual(order(["Al-Anbiya", "Maryam", "Ya-Sin", "Al-Ahqaf"], for: "ya").first, "Ya-Sin")
        XCTAssertEqual(order(["Al-Mu'minun", "An-Nur", "Nuh", "Al-Munafiqun"], for: "nuh").first, "Nuh")
        XCTAssertEqual(order(["Ali 'Imran", "Al-Isra", "Al-Mulk"], for: "al mulk").first, "Al-Mulk")
    }

    func testAnArticleIsNotPartOfTheName() {
        // "fat" starts the names of all three, article or none: the order they came in holds.
        XCTAssertEqual(order(["Al-Fatihah", "Fatir", "Al-Fath"], for: "fat"), ["Al-Fatihah", "Fatir", "Al-Fath"])
        // The whole name beats a name that merely starts with it.
        XCTAssertEqual(order(["Al-Fatihah", "Fatir", "Al-Fath"], for: "fath").first, "Al-Fath")
        XCTAssertEqual(order(["النور", "نوح", "المنافقون"], for: "نور").first, "النور")
    }

    func testTiersInOrder() {
        let names = ["Morning prayer of the traveller", "The prayer", "Prayer", "Prayers at night", "Before sleeping"]
        // "The prayer" IS the name (an article is not part of it), so it ties with "Prayer" and the
        // two keep the order they came in.
        XCTAssertEqual(order(names, for: "prayer"),
                       ["The prayer", "Prayer", "Prayers at night", "Morning prayer of the traveller", "Before sleeping"])
    }

    func testSeveralWords() {
        let names = ["Rights of the neighbour", "Neighbour rights", "The neighbour", "Rights"]
        let ranked = order(names, for: "neighbour rights")
        XCTAssertEqual(ranked.first, "Neighbour rights")
        XCTAssertEqual(ranked[1], "Rights of the neighbour")
    }

    func testAccentsCaseAndJoinersFold() {
        XCTAssertEqual(order(["Sunan Abi Dawud", "Ṣaḥīḥ al-Bukhārī"], for: "sahih al bukhari").first, "Ṣaḥīḥ al-Bukhārī")
        XCTAssertEqual(order(["Night", "AL-LAYL"], for: "al-layl").first, "AL-LAYL")
    }

    func testSecondaryNamesCountForLess() {
        struct Row { let title: String; let subtitle: String }
        let rows = [Row(title: "Morning", subtitle: "Patience"), Row(title: "Patience", subtitle: "Evening")]
        XCTAssertEqual(SearchRank.sorted(rows, by: "patience") { [$0.title, $0.subtitle] }.first?.title, "Patience")
    }

    /// The contract every call site relies on: the same rows come back, and ties keep their order.
    func testNothingIsAddedOrDropped() {
        let names = ["Zakah", "Hajj", "Fasting", "Prayer", "Faith"]
        for query in ["", "   ", "zzz", "a", "fa", "prayer", "حج"] {
            let ranked = order(names, for: query)
            XCTAssertEqual(ranked.sorted(), names.sorted(), query)
        }
        XCTAssertEqual(order(names, for: "zzz"), names)
        XCTAssertEqual(order(names, for: ""), names)
        XCTAssertEqual(order(["Fasting", "Faith"], for: "fa"), ["Fasting", "Faith"])
    }
}

/// Arabic typed with tashkeel puts the rows carrying those marks first (`TashkeelRank`, Abu,
/// 2026-11-29: "if I say بُ I wanna see that first"). Only an order: what a search finds is untouched.
final class TashkeelRankTests: XCTestCase {

    private func score(_ query: String, _ text: String) throws -> Int {
        TashkeelRank.score(try XCTUnwrap(TashkeelRank.Query(query), query), text: text)
    }

    /// Without a mark there is nothing to rank by, and nothing is reordered.
    func testOnlyMarkedArabicRanks() {
        XCTAssertNil(TashkeelRank.Query("ملك"))
        XCTAssertNil(TashkeelRank.Query("malik"))
        XCTAssertNil(TashkeelRank.Query("   "))
        XCTAssertTrue(TashkeelRank.carriesMarks("بُ"))
        XCTAssertFalse(TashkeelRank.carriesMarks("ملك"))
        XCTAssertFalse(TashkeelRank.carriesMarks("ُ"), "A mark on no letter is no query")
        let rows = ["مُلۡكُ", "مَلِكِ", "مَلَكٌ"]
        XCTAssertEqual(TashkeelRank.sorted(rows, by: "ملك") { [$0] }, rows)
    }

    /// The count of typed marks the best occurrence agrees with: مَلَك is the angel, not the king or
    /// the dominion, and partly right still beats wrong.
    func testMarksAgreeingAreCounted() throws {
        XCTAssertEqual(try score("مَلَك", "إِنۡ هَٰذَآ إِلَّا مَلَكٞ كَرِيمٞ"), 2)
        XCTAssertEqual(try score("مَلَك", "مَٰلِكِ يَوۡمِ ٱلدِّينِ"), 1, "The dagger alif is passed over; only the meem's fatha agrees")
        XCTAssertEqual(try score("مَلَك", "مَلِكِ ٱلنَّاسِ"), 1)
        XCTAssertEqual(try score("مَلَك", "لَهُۥ مُلۡكُ ٱلسَّمَٰوَٰتِ"), 0)
        XCTAssertEqual(try score("مَلَك", "ملك"), 0, "A text with no marks agrees with none")
        XCTAssertEqual(try score("مَلَك", "كتاب"), 0, "The letters are not there at all")
    }

    /// The mushaf spells some marks its own way (sukoon ۡ, open tanween), writes small letters a
    /// typed query leaves out (the dagger alif), and seats hamzas the fold reads as their letters.
    func testMushafSpellingsLineUp() throws {
        XCTAssertEqual(try score("مُلْك", "لَهُۥ مُلۡكُ ٱلسَّمَٰوَٰتِ"), 2, "ْ is the mushaf's ۡ")
        XCTAssertEqual(try score("الرَّحْمَن", "بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ"), 4, "The dagger alif may be passed over")
        XCTAssertEqual(try score("الرَّحْمَان", "بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ"), 4, "...or typed as an alif")
        XCTAssertEqual(try score("عَلِيمٌ", "وَٱللَّهُ سَمِيعٌ عَلِيمٌ"), 3)
        XCTAssertEqual(try score("عَلِيمٌ", "إِنَّهُۥ عَلِيمُۢ"), 3, "A damma under the small meem is the tanween, before a baa")
        XCTAssertEqual(try score("عَلِيمٌ", "ٱلۡعَلِيمُ"), 2, "A plain damma is not")
        XCTAssertEqual(try score("بِسْمِ اللَّهِ", "بِسۡمِ ٱللَّهِ"), 6, "Words apart line up across the space")
    }

    /// The rows carrying the typed marks first, most first; the rest, ties included, in the order they came.
    func testMarkedRowsLeadTheRest() {
        let rows = ["مُلۡكُ", "ملك", "مَلِكِ", "مَلَكٌ", "مَلِكُ"]
        XCTAssertEqual(TashkeelRank.sorted(rows, by: "مَلَك") { [$0] }, ["مَلَكٌ", "مَلِكِ", "مَلِكُ", "مُلۡكُ", "ملك"])
        let b = ["بَيۡت", "كتاب", "بُيُوت", "بِسۡم", "بُرۡهَٰن"]
        XCTAssertEqual(TashkeelRank.sorted(b, by: "بُ") { [$0] }, ["بُيُوت", "بُرۡهَٰن", "بَيۡت", "كتاب", "بِسۡم"])
    }

    /// The list searches' ranker puts typed marks before its name tiers, and a dua's Arabic body counts.
    func testSearchRankPutsTypedMarksFirst() {
        struct Row { let title: String; let arabic: String }
        let rows = [Row(title: "Sovereign", arabic: "مَلِكِ ٱلنَّاسِ"), Row(title: "Angel", arabic: "مَلَكٞ كَرِيمٞ")]
        let ranked = SearchRank.sorted(rows, by: "مَلَك", names: { [$0.title] }, texts: { [$0.arabic] })
        XCTAssertEqual(ranked.map(\.title), ["Angel", "Sovereign"])
        XCTAssertEqual(SearchRank.sorted(rows, by: "ملك", names: { [$0.title] }, texts: { [$0.arabic] }).map(\.title),
                       ["Sovereign", "Angel"], "No marks typed: the order it came in")
    }
}

/// The ranked lanes put typed tashkeel first across the WHOLE corpus, not just their first page.
final class TashkeelRankedLaneTests: XCTestCase {

    @MainActor
    func testQuranLaneLeadsWithTheTypedVowels() async throws {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        data.ensureVerseSearchIndex()
        for await ready in data.$isVerseSearchReady.values where ready { break }
        let snapshot = try XCTUnwrap(data.verseSearchSnapshot())
        let marked = try XCTUnwrap(TashkeelRank.Query("مَلَك"))
        let outcome = QuranRankedSearch.search("مَلَك", snapshot: snapshot, limit: 5)
        XCTAssertEqual(outcome.hits.count, 5)
        for hit in outcome.hits {
            XCTAssertEqual(TashkeelRank.score(marked, text: snapshot.arabicText(of: hit)), 2,
                           "\(hit.surah):\(hit.ayah) leads without مَلَك (the angel)")
        }
        let plain = QuranRankedSearch.search("ملك", snapshot: snapshot, limit: 400)
        XCTAssertEqual(plain.total, outcome.total, "The marks reorder; they never change what is found")
    }

    /// Across the shelf the deeper list is re-sorted, then cut: the first page carries the typed marks
    /// wherever a hadith does, and the count is the unmarked query's.
    func testHadithShelfLeadsWithTheTypedVowels() async throws {
        var books: [(book: HadithCatalogBook, data: HadithBookData)] = []
        for book in HadithCatalogBook.all {
            if let data = await HadithStore.shared.openOffMain(book) { books.append((book, data)) }
        }
        XCTAssertEqual(books.count, HadithCatalogBook.all.count, "the shelf did not open whole")
        HadithVocabulary.shared.buildIfNeeded(books: books.map(\.data))
        let parsed = try XCTUnwrap(HadithRankedSearch.parse("عَلَّمَ", vocabulary: HadithVocabulary.shared))
        let marked = try XCTUnwrap(TashkeelRank.Query("عَلَّمَ"))
        let outcome = HadithRankedSearch.rankShelf(books: books, query: parsed, cap: 8, marked: marked)
        let plain = HadithRankedSearch.rankShelf(books: books, query: parsed, cap: 8)
        XCTAssertEqual(outcome.total, plain.total, "The marks reorder; they never change what is found")
        XCTAssertEqual(outcome.top.count, 8)
        func agreed(_ top: [HadithRankedSearch.ShelfHit]) -> [Int] {
            top.map { TashkeelRank.score(marked, text: books[$0.bookIndex].data.hadiths[$0.row].arabic) }
        }
        let scores = agreed(outcome.top)
        XCTAssertEqual(scores, scores.sorted(by: >), "Most marks first")
        XCTAssertEqual(scores.first, marked.markCount, "عَلَّمَ as typed leads")
        XCTAssertGreaterThan(scores.reduce(0, +), agreed(plain.top).reduce(0, +),
                             "The typed marks lift rows the plain order left lower")
    }
}

/// Terms between commas, every one required (Abu, 2026-11-30: "separate key terms by tags. Like buraq,
/// Aisha and it searches for stuff that has both").
final class SearchTagsTests: XCTestCase {
    func testCommasMakeTerms() {
        XCTAssertEqual(SearchTags.terms("buraq, Aisha"), ["buraq", "Aisha"])
        XCTAssertEqual(SearchTags.terms("night journey ، عائشة"), ["night journey", "عائشة"], "the Arabic comma too")
        XCTAssertNil(SearchTags.terms("buraq"))
        XCTAssertNil(SearchTags.terms("buraq,"), "one term with a comma at its end is one term")
        XCTAssertNil(SearchTags.terms("2:43, 110"), "a reference, not terms")
        XCTAssertNil(SearchTags.terms("bukhari 1, 2"))
        XCTAssertEqual(SearchTags.plain("buraq, aisha"), "buraq aisha")
    }

    func testTheQuranAsksForEveryTerm() {
        let compiled = QuranSearchFilters().compile("mercy, patience")
        XCTAssertEqual(compiled.exact, "mercy & patience", "an AND of the terms, each as typed")
        XCTAssertNil(compiled.ranked, "the loose-word lane sits terms out")
        XCTAssertEqual(compiled.semantic, "mercy patience")
        XCTAssertEqual(QuranSearchFilters().compile("mercy patience").exact, "mercy patience", "no commas, no change")
    }

    func testTheHadithSweepNeedsEveryTerm() {
        let needles = HadithSearchFilters().needles(for: "buraq, gabriel")
        XCTAssertEqual(needles.queries.count, 2)
        XCTAssertTrue(needles.requireAll)
        XCTAssertEqual(HadithSearchFilters().needles(for: "buraq gabriel").queries.count, 1, "no commas: one phrase")
    }
}

/// The TOP results only when they match better than the list under them (Abu, 2026-11-30: "ONLY SHOW
/// TOP RESULTS IF THERE IS A NEED ... show ميزان over الميزان cause exact match ... in this case they're
/// all the same so there's no point").
final class TopResultsNeedTests: XCTestCase {

    @MainActor
    func testQuranTopOnlyWhenItMatchesBetter() async throws {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        data.ensureVerseSearchIndex()
        for await ready in data.$isVerseSearchReady.values where ready { break }
        let snapshot = try XCTUnwrap(data.verseSearchSnapshot())
        let bare = QuranRankedSearch.search("ميزان", snapshot: snapshot, limit: 5)
        XCTAssertGreaterThan(bare.total, 5)
        XCTAssertEqual(bare.lead, 0, "every ayah carries ميزان inside a longer word alike: no Top")
        let marked = QuranRankedSearch.search("مِيزَانِ", snapshot: snapshot, limit: 5)
        XCTAssertGreaterThan(marked.lead, 0, "the typed kasra picks ayahs out")
        XCTAssertLessThan(marked.lead, marked.total)
    }

    func testHadithTopLeadsWithTheWordStandingAlone() async throws {
        var books: [(book: HadithCatalogBook, data: HadithBookData)] = []
        for book in HadithCatalogBook.all {
            if let data = await HadithStore.shared.openOffMain(book) { books.append((book, data)) }
        }
        HadithVocabulary.shared.buildIfNeeded(books: books.map(\.data))
        let parsed = try XCTUnwrap(HadithRankedSearch.parse("ميزان", vocabulary: HadithVocabulary.shared))
        let outcome = HadithRankedSearch.rankShelf(books: books, query: parsed, cap: 40)
        let lead = outcome.top.prefix { $0.lead }
        XCTAssertFalse(lead.isEmpty, "ميزان standing alone beats والميزان")
        XCTAssertLessThan(lead.count, outcome.top.count)
        XCTAssertGreaterThan(lead.last!.quality, outcome.top[lead.count].quality)
    }
}
