#if os(iOS)
import XCTest
@testable import iPhone

/// One figure for one thing, wherever the app prints it (Abu, 2026-12-22: "discrepancies between certain
/// Islamic resources and their stats and Hadith stats. Check for Quran stats too"). Each test holds two
/// places that used to disagree to the same source.
final class StatsAgreementTests: XCTestCase {
    // MARK: The Quran's words and letters

    /// The words as they are read and the letters as the 28 are written: the ۞ of a quarter hizb is not a
    /// word (the dataset counted 199 of them: 77,629) and the hamza on the line is not one of the 28
    /// (2,783 of them: 325,387).
    func testTheQuranHasOneCountOfWordsAndLetters() async throws {
        await QuranData.shared.waitUntilCoreLoaded()
        let quran = QuranData.shared.quran
        XCTAssertEqual(quran.count, 114)
        XCTAssertEqual(quran.reduce(0) { $0 + $1.wordCount }, 77_430)
        XCTAssertEqual(quran.reduce(0) { $0 + $1.letterCount }, 322_604)
        // Letters in the Quran prints its own table's sum, and says it is the text the surah facts count.
        XCTAssertEqual(QuranLetterCounts.total, quran.reduce(0) { $0 + $1.letterCount })
        // The words of the article and of the qiraat comparison.
        XCTAssertEqual(QuranGrammarCounts.mushafWords, 77_430)

        for surah in quran {
            // Quran Stats counts the words itself (`spokenWordCount`); the surah's facts carry the same.
            XCTAssertEqual(surah.wordCount, surah.ayahs.reduce(0) { $0 + $1.spokenWordCount }, "surah \(surah.id)")
            // The Surah Facts card reads the bundled file.
            let facts = try XCTUnwrap(SurahStatsStore.stats(for: surah.id), "surah \(surah.id)")
            XCTAssertEqual(facts.words, surah.wordCount, "surah \(surah.id) words")
            XCTAssertEqual(facts.letters, surah.letterCount, "surah \(surah.id) letters")
            XCTAssertEqual(facts.ayahs, surah.numberOfAyahs, "surah \(surah.id) ayahs")
        }
        XCTAssertEqual(quran.first { $0.id == 2 }?.wordCount, 6_117)
    }

    func testAnAyahsCountsLeaveOutTheOrnamentAndTheLoneHamza() {
        XCTAssertEqual(Ayah.counts(words: 5, letters: 20, in: "\u{06DE} قُلۡ هُوَ").words, 4)
        XCTAssertEqual(Ayah.counts(words: 2, letters: 6, in: "شَيۡء عَلِيم").letters, 5)
        // A hamza on a seat is its seat's letter, and stays.
        let seated = Ayah.counts(words: 3, letters: 9, in: "أَ إِ ؤ ئ")
        XCTAssertEqual(seated.words, 3)
        XCTAssertEqual(seated.letters, 9)
    }

    // MARK: The Hadith shelf

    /// "The size of the books" in the articles draws what the Hadith tab holds.
    func testTheBooksFigureMatchesTheShelf() throws {
        guard case let .bars(figure)? = ArticleFigures.all["hadithBooks"]?.kind else { return XCTFail("no bars") }
        let slugs = ["Musnad of Aḥmad": "ahmed", "Ṣaḥīḥ Muslim": "muslim", "Ṣaḥīḥ al-Bukhārī": "bukhari", "Sunan an-Nasāʾī": "nasai",
                     "Sunan Abī Dāwūd": "abudawud", "Sunan Ibn Mājah": "ibnmajah", "Jāmiʿ at-Tirmidhī": "tirmidhi"]
        XCTAssertEqual(figure.bars.count, slugs.count)
        for bar in figure.bars {
            let slug = try XCTUnwrap(slugs[bar.name], bar.name)
            let held = try XCTUnwrap(HadithPictureData.shared.rowCount(slug), slug)
            XCTAssertEqual(Int(bar.value), held, bar.name)
            XCTAssertEqual(bar.says, held.formatted(.number.locale(Locale(identifier: "en_US"))), bar.name)
        }
    }

    /// By hand the chains of three narrators are al-Bukhari's twenty-two and at-Tirmidhi's one, as the articles
    /// give them, and the counts on the pages are the pack's with the misread ones put right.
    func testTheThreeNarratorChainsAreTheScholarsCount() {
        let threes = HadithKindCounts.shelf().lengthRows[3] ?? [:]
        XCTAssertEqual(threes["bukhari"]?.count, 22)
        XCTAssertEqual(threes["tirmidhi"]?.count, 1)
        XCTAssertEqual(threes["thulathiyyat"]?.count, 287)
    }

    /// By All Graders a chart counts a hadith under the grade its own badge shows, and Muslim's Introduction,
    /// which wears none, under no grade.
    @MainActor
    func testTheChartsGradeAHadithAsItsBadgeDoes() throws {
        for slug in ["ahmed", "tirmidhi", "mishkat_almasabih", "muslim"] {
            let book = try XCTUnwrap(HadithCatalogBook.bySlug[slug])
            let data = try XCTUnwrap(HadithStore.shared.book(book))
            let pack = try XCTUnwrap(HadithPictureData.shared.book(slug, rows: data.hadiths.count)).grades
            let counted = HadithGraderTable.shared.categories(slug: slug, pack: pack, grader: .all)
            for (row, hadith) in data.hadiths.enumerated() {
                let badge = HadithVerdicts(slug: slug, grades: data.pack.grades(row: row), chapterId: hadith.chapterId, grader: .all)
                let category = HadithGradeCategory(rawValue: Int(counted[row]))
                guard let badge else {
                    XCTAssertTrue(category == HadithGradeCategory.none || category == .other, "\(slug) row \(row)")
                    continue
                }
                let grades = Set(badge.tiers.map(HadithGradeCategory.init(tier:)))
                XCTAssertEqual(category, grades.count > 1 ? .differ : grades.first, "\(slug) row \(row)")
            }
        }
        let introduction = try XCTUnwrap(HadithStore.shared.book(try XCTUnwrap(HadithCatalogBook.bySlug["muslim"]))).hadiths
            .enumerated().filter { $0.element.chapterId == 0 }.map(\.offset)
        XCTAssertEqual(introduction, Array(HadithGraderTable.muslimIntroduction))
    }

    /// The seven whose count is given twice are each one man on the shelf, and no namesake is given theirs.
    func testTheSevenWhoNarratedMostHaveBothCounts() {
        let given = HadithNarratorStore.shared.allProfiles().filter { $0.countInBaqi != nil }.sorted { $0.narrations > $1.narrations }
        XCTAssertEqual(given.count, 7)
        XCTAssertEqual(Set(given.map(\.key)), Set(HadithNarratorProfile.countsInBaqi.keys))
        XCTAssertEqual(given.first?.countInBaqi, 5_374)
        XCTAssertTrue(given.allSatisfy { $0.narrations > 2_000 })
    }

    // MARK: Tajweed

    /// The figures the wheel, the course and the frequency page share, counted again from the text.
    func testARuleComesAsOftenWhereverItIsCounted() async throws {
        await QuranData.shared.waitUntilCoreLoaded()
        let quran = QuranData.shared.quran
        let book = RuleWheelBook.make(quran)
        func times(_ wheel: RuleWheelBook.Wheel, _ rule: RuleWheelBook.Rule) -> Int {
            RuleWheelBook.letters(wheel).filter { $0.rule == rule }.reduce(0) { $0 + (book.entries[wheel]?[$1.letter]?.count ?? 0) }
        }
        let given = TajweedRuleTimes.byRule.mapValues(\.times)
        XCTAssertEqual(given["iqlab"], times(.noon, .turn))
        XCTAssertEqual(given["idgham_ghunnah"], times(.noon, .mergeNasal))
        XCTAssertEqual(given["idgham_no_ghunnah"], times(.noon, .merge))
        XCTAssertEqual(given["ikhfa"], times(.noon, .hide))
        XCTAssertEqual(given["idgham_shafawi"], times(.meem, .mergeNasal))
        XCTAssertEqual(given["ikhfa_shafawi"], times(.meem, .hide))
        XCTAssertEqual(given["lam_shamsiyyah"], times(.laam, .sun))

        // The colors of the frequency page are those rules, a color to one or two of them.
        let loaded = await QuranVocabularyStore.shared.loaded()
        let vocabulary = try XCTUnwrap(loaded)
        let colors = Dictionary(uniqueKeysWithValues: vocabulary.tajweed.map { ($0.category, $0.count) })
        XCTAssertEqual(colors[.iqlaab], times(.noon, .turn) + times(.meem, .hide))
        XCTAssertEqual(colors[.idghamGhunnah], times(.meem, .mergeNasal))
        XCTAssertEqual((colors[.ikhfaaLight] ?? 0) + (colors[.ikhfaaHeavy] ?? 0), times(.noon, .hide))
        let received = (book.entries[.noon]?["ي"]?.count ?? 0) + (book.entries[.noon]?["و"]?.count ?? 0)
        XCTAssertEqual(given["ghunnah"], (colors[.generalGhunnah] ?? 0) - received)
        XCTAssertEqual(given["qalqalah"], colors[.qalqalah])
        XCTAssertEqual(given["madd_tabii"], (colors[.maddNatural] ?? 0) + (colors[.maddNaturalMiniature] ?? 0))
        XCTAssertEqual(given["madd_muttasil"], colors[.maddConnected])
        XCTAssertEqual(given["madd_munfasil"], colors[.maddSeparated])
        XCTAssertEqual(given["madd_arid"], colors[.maddSukoon])
        XCTAssertEqual(given["madd_lazim"], colors[.maddNecessary])

        // Every rule a lesson teaches has its figure.
        let course = try XCTUnwrap(TajweedLessonsStore.shared.course())
        for code in course.lessons.compactMap(\.ruleCode) { XCTAssertNotNil(given[code], code) }
    }

    // MARK: The Quran's parts

    /// The words said only once are as many as the page says, each with its place.
    func testTheOnceOnlyListIsAsLongAsItsCount() async throws {
        let loaded = await QuranVocabularyStore.shared.loaded()
        let vocabulary = try XCTUnwrap(loaded)
        XCTAssertEqual(vocabulary.once.count, vocabulary.totals.usedOnce)
    }

    /// A page belongs to one juz, on the juz's card as in the mosaic: the thirty add up to 604.
    func testTheJuzShareOutThePages() async {
        await QuranData.shared.waitUntilCoreLoaded()
        let pages = QuranData.juzList.map { QuranData.shared.juzStats(for: $0).pageCount }
        XCTAssertEqual(pages.count, 30)
        XCTAssertEqual(pages.reduce(0, +), 604)
        XCTAssertEqual(pages[6], 20)
    }

    /// The badge for the whole shelf asks for every book on it.
    func testTheWholeShelfBadgeAsksForEveryBook() {
        XCTAssertEqual(HadithCatalogBook.all.count, 19)
    }

    // MARK: The Hijri calendar

    /// A reader who moves the calendar a day meets each Hijri date a day earlier, in every picture.
    func testAShiftedHijriDateFallsThatManyDaysEarlier() {
        let plain = HijriDates.date(1448, 7, 12)
        XCTAssertEqual(HijriDates.date(1448, 7, 12, shift: 0), plain)
        XCTAssertEqual(HijriDates.date(1448, 7, 12, shift: 1).timeIntervalSince(plain), -86_400, accuracy: 3_700)
        XCTAssertEqual(HijriDates.date(1448, 7, 12, shift: -2).timeIntervalSince(plain), 172_800, accuracy: 3_700)
    }
}
#endif
