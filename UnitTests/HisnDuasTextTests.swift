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

    func testNoEntryStretchesItsLetters() throws {
        // The mushaf's own stroke carries a hamza (سَيِّـَٔاتِنَا); any other is a stretched letter.
        let stretched = try NSRegularExpression(pattern: "\\u0640(?![\\u064B-\\u0652]?\\u0654)")
        for entry in library.entries {
            for text in [entry.arabic, entry.duaArabic ?? ""] {
                XCTAssertNil(stretched.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)), "hisn \(entry.id) has a tatweel")
            }
        }
    }

    // MARK: The Quran in it (Scripts/hisn_quran_words.py, 2026-12-24)

    /// The ayahs it quotes are the reader's own text, word for word: the three surahs of refuge whole (one entry had
    /// lost the و of 112:4), and no passage in the ordinary spelling.
    func testTheAyahsItQuotesAreTheMushafs() throws {
        let quran = QuranData.shared
        func ayahs(_ surah: Int, _ range: ClosedRange<Int>) throws -> [String] {
            try range.map { try XCTUnwrap(quran.ayah(surah: surah, ayah: $0)).textArabic }
        }
        let refuge = try ayahs(112, 1...4) + ayahs(113, 1...5) + ayahs(114, 1...6)
        let quoted: [String: [String]] = try [
            "hisn-4": ayahs(3, 190...200), "hisn-70": refuge, "hisn-76": refuge, "hisn-99": refuge,
            "hisn-71": ayahs(2, 255...255), "hisn-75": ayahs(2, 255...255), "hisn-100": ayahs(2, 255...255),
            "hisn-101": ayahs(2, 285...286), "hisn-135": ayahs(57, 3...3), "hisn-235": ["رَبَّنَآ ءَاتِنَا فِي ٱلدُّنۡيَا حَسَنَةٗ وَفِي ٱلۡأٓخِرَةِ حَسَنَةٗ وَقِنَا عَذَابَ ٱلنَّارِ"],
        ]
        for (id, ayahs) in quoted {
            let entry = try XCTUnwrap(library.entryByID[id], id)
            for ayah in ayahs { XCTAssertTrue(entry.arabic.contains(ayah), "\(id) does not have \(ayah)") }
        }
        XCTAssertEqual(library.entries.filter { $0.typed != nil }.count, 16)
        for entry in library.entries where entry.typed != nil {
            XCTAssertTrue(entry.arabic.contains("\u{06E1}"), entry.id)
            // One pair of brackets for every passage: the import had { }, (( )), ﴿ ﴾ and none.
            XCTAssertTrue(entry.arabic.contains("﴿") && entry.arabic.contains("﴾"), entry.id)
            for text in [entry.arabic, entry.duaArabic ?? ""] {
                for stray in ["{", "}", "((", "))"] { XCTAssertFalse(text.contains(stray), "\(entry.id) has \(stray)") }
            }
        }
    }

    // MARK: Searching it

    /// Bare letters find a vowelled dua, and today's spelling finds an ayah the mushaf spells its own way.
    func testArabicIsFoundByItsLetters() {
        func found(_ query: String) -> Set<String> {
            let spellings = RemembranceSearch.spellings(of: query)
            return Set(library.entries.filter { $0.searchBlob.containsAny(of: spellings) }.map(\.id))
        }
        XCTAssertTrue(found("قني عذابك").contains("hisn-104"))
        for query in ["الليل والنهار لآيات", "يا أيها الذين آمنوا اصبروا", "ٱلَّيۡلِ وَٱلنَّهَارِ"] { XCTAssertTrue(found(query).contains("hisn-4"), query) }
        for query in ["الله لا إله إلا هو الحي القيوم", "ولا يؤوده حفظهما"] { XCTAssertTrue(found(query).isSuperset(of: ["hisn-71", "hisn-75", "hisn-100"]), query) }
        XCTAssertTrue(found("قِنِي عَذَابَكَ").contains("hisn-104"), "typed with its vowels")
        XCTAssertTrue(found("سبحان الذي سخر لنا هذا").isSuperset(of: ["hisn-206", "hisn-207"]))
        XCTAssertTrue(found("كلمة لا توجد هنا").isEmpty)
        XCTAssertFalse(found("travel").isEmpty, "English is searched as before")
    }

    /// The app's own duas and remembrances, searched the same way.
    func testDuasAndRemembrancesAreFoundByTheirLetters() {
        let ayah = DuaItem(arabicText: "إِنَّ ٱلَّذِينَ يَتۡلُونَ كِتَٰبَ ٱللَّهِ وَأَقَامُواْ ٱلصَّلَوٰةَ", transliteration: "", translation: "")
        for query in ["كتاب الله", "وأقاموا الصلاة", "الذين يتلون"] {
            XCTAssertTrue(ayah.searchBlob.containsAny(of: RemembranceSearch.spellings(of: query)), query)
        }
        for query in ["الحمد لله", "سبحان الله وبحمده", "حسبنا الله ونعم الوكيل"] {
            XCTAssertTrue(commonDhikrItems.contains { $0.searchBlob.containsAny(of: RemembranceSearch.spellings(of: query)) }, query)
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

    /// A shelf named like one of the Dua page's own collections is still itself. "Travel" shared that page's
    /// id, so the shelf's tile, which promises its own duas, opened the Dua page's six instead.
    @MainActor func testAShelfIsNotTheDuaPagesCollectionOfItsName() {
        let own = Set(DuaLibrary.authored.map(\.id))
        XCTAssertTrue(library.collections.contains { own.contains($0.label) }, "no shelf shares a name any more: this test checks nothing")
        for shelf in library.collections {
            let page = HisnDuaLibraryView.collection(for: shelf, library: library)
            XCTAssertFalse(own.contains(page.id), shelf.label)
            XCTAssertEqual(page.resolved().id, page.id, "the id outlives the filling in of its words")
            if !own.contains(shelf.label) { XCTAssertEqual(page.id, shelf.label, "a session's place is still found by the name") }
        }
    }

    /// A session's place is kept by its chapter's title: a title corrected since is found under its new spelling,
    /// and every new spelling is one the book has.
    func testAPlaceKeptUnderAnOlderTitleIsFound() {
        XCTAssertEqual(DuaSessionProgress.respelled(["After salam": 3, "Qunoot Al-Witr": 1, "Travel": 2]),
                       ["After salām": 3, "Qunūt Al-Witr": 1, "Travel": 2])
        XCTAssertEqual(DuaSessionProgress.respelled(["After salam": 3, "After salām": 5]), ["After salām": 5])
        let titles = Set(library.categories.map(\.label) + library.collections.map(\.label))
        for title in DuaSessionProgress.respelledTitles.values {
            XCTAssertTrue(titles.contains(title), "no chapter or shelf is called \(title)")
        }
    }

    /// Every sound dua has its day. A stride of seven round 259 of them came back to the same 37.
    func testTheDuaOfTheDayGoesRoundTheWholeBook() {
        for count in [1, 2, 7, 37, 250, 259, 268] {
            let places = Set((0 ..< count).map { HisnDuasStore.place(onDay: 20_000 + $0, of: count) })
            XCTAssertEqual(places, Set(0 ..< count), "\(count) duas")
        }
        XCTAssertTrue((0 ..< 259).contains(HisnDuasStore.place(onDay: -5, of: 259)))
    }
}
