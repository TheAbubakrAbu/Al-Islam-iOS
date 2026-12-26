import XCTest
@testable import iPhone

/// The six reading libraries opened as Islamic resources on 2026-11-24 (Stories of the Prophets; Sahabah,
/// Ahlul Bayt & Salaf; Refuting Religions; Preservation of the Quran; Science of Hadith; the Domino
/// Process). Each lists its own chapters beside the Pillars & Beliefs and Proving Islam pages on its
/// subject, and its search has to reach both without counting any page twice.
final class IslamLibraryCatalogTests: XCTestCase {
    private let libraries = IslamArticleHome.allCases.filter(\.isLibrary)

    @MainActor
    func testEveryLibraryHasChaptersOfItsOwn() {
        XCTAssertEqual(libraries.count, 6)
        for home in libraries {
            let owned = IslamArticleCatalog.groups(for: home).flatMap(\.entries).filter { $0.home == home }
            XCTAssertFalse(owned.isEmpty, "\(home) has no chapters")
            for entry in owned {
                XCTAssertNotNil(IslamArticleCatalog.byID[entry.id], "\(entry.id) is not in the catalog")
                XCTAssertNotNil(IslamArticles.destination(for: entry.id), "\(entry.id) does not open")
            }
        }
    }

    func testNoArticleIsCountedTwice() {
        let ids = IslamArticleCatalog.all.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count, "a borrowed row leaked into `all`")
        let keys = IslamArticleCatalog.all.map(\.linkKey)
        XCTAssertEqual(keys.count, Set(keys).count, "two articles share a shared-link key")
    }

    func testABorrowedPageKeepsItsHome() {
        let entry = IslamArticleCatalog.byID["QuranRevealedPillarView"]
        XCTAssertEqual(entry?.home, .pillars, "listing it in Preservation of the Quran must not move it")
        XCTAssertTrue(IslamArticleCatalog.members[.preservation]?.contains("QuranRevealedPillarView") == true)
        XCTAssertTrue(IslamArticleCatalog.members[.religions]?.contains("ChristianityAnswerView") == true)
        XCTAssertTrue(IslamArticleCatalog.members[.hadithScience]?.contains("HadithSciencesView") == true)
    }

    // MARK: Pages that left Pillars & Beliefs (2026-11-30)

    /// Abu: "Now that we have full Islamic resources for certain things we should remove them from where
    /// they originally were". ANSWERING OTHER PATHS, HADITH & ITS SCIENCES and the rows a library is about
    /// now belong to that library: listed there once, in the section that lists them, searched and walked
    /// there, gone from Pillars, and opened by the links that shipped before the move.
    @MainActor
    func testThePagesThatLeftPillarsLiveInTheirLibrary() {
        let moved = IslamArticleCatalog.movedFromPillars
        XCTAssertEqual(moved.count, 23)
        let pillarIDs = Set(IslamArticleCatalog.pillarsGroups.flatMap(\.entries).map(\.id))
        XCTAssertFalse(IslamArticleCatalog.pillarsGroups.contains { $0.title == "ANSWERING OTHER PATHS" })
        XCTAssertFalse(IslamArticleCatalog.pillarsGroups.contains { $0.title == "HADITH & ITS SCIENCES" })
        for page in moved {
            XCTAssertFalse(pillarIDs.contains(page.id), "\(page.id) is still in Pillars & Beliefs")
            XCTAssertEqual(IslamArticleCatalog.byID[page.id]?.home, page.home, page.id)
            XCTAssertNotEqual(page.home, .pillars, page.id)
            // Filed under the library section that lists it, which is the section its row names.
            let section = IslamArticleCatalog.groups(for: page.home).first { $0.title == page.group }
            XCTAssertTrue(section?.entries.contains { $0.id == page.id } == true, "\(page.id) is not in \(page.group)")
            XCTAssertEqual(IslamArticleCatalog.entry(linkKey: page.linkKey)?.id, page.id)
            XCTAssertNotNil(IslamArticles.destination(for: page.id), "\(page.id) does not open")
            XCTAssertTrue(ArticleReadingOrder.home(of: page.id).walks(page.id), "\(page.id) has no Previous and Next")
        }
        // The links that shipped still open their pages.
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "pillars.christianity")?.id, "ChristianityAnswerView")
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "pillars.hadith-sciences")?.id, "HadithSciencesView")
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "pillars.sahabah")?.id, "SahabahView")
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "pillars.compile")?.id, "CompileView")
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "hadithScience.qudsi")?.id, "HadithScienceQudsiView")
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "pillars.qiraat")?.id, "QiraatView")
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "pillars.riwayat-differences")?.id, "RiwayatDifferencesView")
        // Searched in its library, no longer in Pillars & Beliefs.
        XCTAssertFalse(IslamArticleSearch.titleHits("christianity", homes: [.pillars]).contains { $0.id == "ChristianityAnswerView" })
        XCTAssertTrue(IslamArticleSearch.titleHits("christianity", homes: [.religions]).contains { $0.id == "ChristianityAnswerView" })
        // Answering the Hadith Rejectors is Science of Hadith's, and Refuting Religions still lists it.
        XCTAssertEqual(IslamArticleCatalog.byID["HadithRejectorsView"]?.home, .hadithScience)
        XCTAssertTrue(IslamArticleCatalog.members[.religions]?.contains("HadithRejectorsView") == true)
    }

    /// Abu, 2026-11-30: "Put all the qiraat stuff in preservation of the Quran and in qiraat explorer". The
    /// four qiraat pages are Preservation of the Quran's own part, in their old order, Pillars' QURAN &
    /// TAFSIR keeps the rest, and the imams', narrators' and statistics pages are filed with The 10 Qiraat
    /// there.
    func testTheQiraatPagesArePreservations() {
        let qiraat = ["AhrufView", "QiraatView", "QiraatContradictView", "RiwayatDifferencesView"]
        let part = IslamArticleCatalog.preservationGroups.first { $0.title == "THE AḤRUF AND THE QIRĀʾĀT" }
        XCTAssertEqual(part?.entries.map(\.id), qiraat)
        for id in qiraat {
            XCTAssertEqual(IslamArticleCatalog.byID[id]?.home, .preservation, id)
            XCTAssertEqual(IslamArticleCatalog.byID[id]?.group, "THE AḤRUF AND THE QIRĀʾĀT", id)
        }
        let quran = IslamArticleCatalog.pillarsGroups.first { $0.title == "QURAN & TAFSĪR" }
        XCTAssertEqual(quran?.entries.map(\.id), ["TafsirView", "TajweedView", "MuqattaatPillarView", "QuranWordsPillarView", "JuzView"])
        XCTAssertFalse(IslamArticleCatalog.preservationGroups.contains { group in
            group.title != "THE AḤRUF AND THE QIRĀʾĀT" && group.entries.contains { qiraat.contains($0.id) }
        }, "a qiraat page is listed twice in Preservation of the Quran")
        XCTAssertEqual(IslamArticleCatalog.searchEntry(for: "QiraatTextAnalysisView")?.home, .preservation)
        XCTAssertEqual(IslamArticleCatalog.searchEntry(for: "RiwayahNarratorHafsView")?.home, .preservation)
    }

    func testALibrarySearchReachesTheBorrowedPages() {
        let titles = IslamArticleSearch.titleHits("christianity", homes: [.religions])
        XCTAssertTrue(titles.contains { $0.id == "ChristianityAnswerView" })
        let passages = IslamArticleSearch.contentHits("trinity", homes: [.religions], limit: 200)
        XCTAssertFalse(passages.isEmpty)
        let listed = IslamArticleCatalog.members[.religions] ?? []
        XCTAssertTrue(passages.allSatisfy { listed.contains($0.article.id) }, "a hit from outside the library")
    }

    func testTopicsAdmitTheBorrowedRowsOfTheirGroup() {
        var filters = IslamSearchFilters()
        filters.groups = ["religions/THE PEOPLE OF THE BOOK"]
        let titles = IslamArticleSearch.titleHits("answering", homes: [.religions], filters: filters)
        XCTAssertTrue(titles.contains { $0.id == "ChristianityAnswerView" })
        XCTAssertFalse(titles.contains { $0.id == "HinduismAnswerView" }, "another group's row got through")
    }

    // MARK: Prophets' facts (2026-11-24)

    /// Every prophet's story chapters and Pillars page are real catalog pages, so his tags and his doors
    /// land somewhere.
    func testEveryProphetsPagesAreInTheCatalog() {
        XCTAssertEqual(ProphetFacts.all.count, 26, "25 prophets and Maryam")
        for facts in ProphetFacts.all {
            for id in facts.stories {
                XCTAssertNotNil(IslamArticleCatalog.byID[id], "\(facts.key): \(id) is not a catalog page")
            }
            if !facts.pillars.isEmpty {
                XCTAssertNotNil(IslamArticleCatalog.byID[facts.pillars], "\(facts.key): \(facts.pillars)")
            }
        }
    }

    /// The generated counts are the ones the scholars of the Quran give: if the Quran text or the matching
    /// ever changes, this says so before a tag does.
    func testTheNamesAreCountedAsTheScholarsCountThem() {
        let expected = ["musa": 136, "ibrahim": 69, "nuh": 43, "harun": 20, "yusuf": 27, "lut": 27, "adam": 25,
                        "isa": 25, "sulayman": 17, "ishaq": 17, "yaqub": 16, "dawud": 16, "ismail": 12,
                        "shuayb": 11, "salih": 9, "hud": 7, "zakariyya": 7, "yahya": 5, "muhammad": 4,
                        "ayyub": 4, "yunus": 4, "idris": 2, "ilyas": 2, "alyasa": 2, "dhulkifl": 2, "maryam": 34]
        for (key, times) in expected {
            let facts = ProphetFacts.named(key)
            XCTAssertEqual(facts?.times, times, key)
            XCTAssertEqual(facts?.surahs.reduce(0) { $0 + $1.ayahs.count }, facts?.ayahCount, key)
        }
    }

    /// A prophet's tags are on his first chapter and his Pillars page only; his later chapters and every
    /// other library's chapters carry their own written ones, each for a real page.
    func testTagsSitOnTheRightRows() {
        XCTAssertFalse(LibraryTags.tags(for: "StoryMusaEarlyView").isEmpty)
        XCTAssertEqual(LibraryTags.arabic(for: "ProphetMusaView"), ProphetFacts.named("musa")?.arabic)
        XCTAssertNil(LibraryTags.arabic(for: "StoryMusaPharaohView"), "a later chapter is not his primary row")
        for id in LibraryTags.written.keys {
            XCTAssertNotNil(IslamArticleCatalog.byID[id], "written tags for \(id), which is no catalog page")
        }
    }

    // MARK: The prophets' own pages (2026-11-25)

    /// The 25 prophets' pages left Pillars & Beliefs for Stories of the Prophets (its Prophets view). They
    /// are searched and opened there, and a link shared before the move still opens its page.
    func testTheProphetsPagesLiveInStoriesAndKeepTheirLinks() {
        let pages = IslamArticleCatalog.prophetGroups.flatMap(\.entries)
        XCTAssertEqual(pages.count, 25)
        XCTAssertFalse(IslamArticleCatalog.pillarsGroups.contains { $0.title.contains("PROPHETS NAMED") })
        for page in pages {
            XCTAssertEqual(IslamArticleCatalog.byID[page.id]?.home, .stories, page.id)
            XCTAssertTrue(page.linkKey.hasPrefix("pillars."), "\(page.id) lost its shared link: \(page.linkKey)")
            XCTAssertEqual(IslamArticleCatalog.entry(linkKey: page.linkKey)?.id, page.id)
            XCTAssertFalse(LibraryTags.tags(for: page.id).isEmpty, "\(page.id) has no tags for its row")
        }
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "pillars.adam")?.id, "ProphetAdamView")
        XCTAssertEqual(IslamArticleCatalog.entry(linkKey: "stories.adam")?.id, "StoryAdamView")
        XCTAssertFalse(IslamArticleSearch.titleHits("adam", homes: [.pillars]).contains { $0.id == "ProphetAdamView" })
        XCTAssertTrue(IslamArticleSearch.titleHits("adam", homes: [.stories]).contains { $0.id == "ProphetAdamView" })
        // The stories' own index is the stories alone.
        XCTAssertFalse(IslamArticleCatalog.storiesGroups.contains { $0.title.contains("PROPHETS NAMED") })
    }

    /// Each name the Prophets view lists after the 25 opens a real page on a heading that page has.
    func testEveryNameBeyondTheTwentyFiveOpensARealHeading() {
        let headings: [String: [String]] = [
            "StoryIsraeliyyatView": StoryIsraeliyyatView.sections.map(\.heading),
            "StoryKhidrView": StoryKhidrView.sections.map(\.heading),
        ]
        XCTAssertEqual(Set(OtherProphet.all.map(\.id)).count, OtherProphet.all.count)
        for prophet in OtherProphet.all {
            XCTAssertNotNil(IslamArticleCatalog.byID[prophet.article], "\(prophet.id): \(prophet.article)")
            XCTAssertNotNil(headings[prophet.article], "\(prophet.id) opens a page this test does not know")
            if let section = prophet.section {
                XCTAssertTrue(headings[prophet.article]?.contains(section) == true, "\(prophet.id): no heading \(section)")
            }
        }
    }

    func testTheRootSearchStillFindsEachPageOnce() {
        let hits = IslamArticleSearch.titleHits("hadith", homes: Set(IslamArticleHome.allCases))
        let ids = hits.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count)
    }

    // MARK: Previous and Next (2026-11-26)

    /// The pair at an article's foot walks the index it was opened from, straight through its groups.
    func testThePairWalksTheIndexInItsOrder() {
        let pillars = ArticleReadingOrder(IslamArticleCatalog.pillarsGroups)
        XCTAssertEqual(pillars.ids.first, "GodPillarView")
        // Across a group's end: the last of the five pillars leads to the six's overview.
        let hajj = pillars.neighbours(of: "HajjView")
        XCTAssertEqual(hajj.previous?.id, "ZakahView")
        XCTAssertEqual(hajj.next?.id, "SixPillarsOverviewView")
        // The ends: nothing before the first page, nothing after the last, and both still walk.
        XCTAssertNil(pillars.neighbours(of: "GodPillarView").previous)
        XCTAssertNil(pillars.neighbours(of: pillars.ids.last ?? "").next)
        XCTAssertTrue(pillars.walks("GodPillarView"))
        // A page the order does not hold has no pair at all.
        XCTAssertFalse(pillars.walks("WudhuView"))
    }

    /// A page opened from anywhere but an index walks its own home; a prophet's page walks the 25, and a
    /// library lists a page twice at most once.
    func testAPageOpenedElsewhereWalksItsHome() {
        XCTAssertEqual(ArticleReadingOrder.home(of: "WudhuView"), ArticleReadingOrder(IslamArticleCatalog.guidesGroups))
        XCTAssertEqual(ArticleReadingOrder.home(of: "ProphetNuhView").ids.count, 25)
        XCTAssertEqual(ArticleReadingOrder.home(of: "StoryNuhView"), ArticleReadingOrder(IslamArticleCatalog.storiesGroups))
        XCTAssertTrue(ArticleReadingOrder.home(of: "NoSuchView").ids.isEmpty)
        for home in IslamArticleHome.allCases {
            let ids = ArticleReadingOrder(IslamArticleCatalog.groups(for: home)).ids
            XCTAssertEqual(ids.count, Set(ids).count, "\(home) walks a page twice")
        }
    }

    /// Each counted set opens on its overview, and the mixed groups have none.
    @MainActor
    func testEachCountedSetOpensOnItsOverview() {
        let heads = Dictionary(uniqueKeysWithValues: IslamArticleCatalog.pillarsGroups.map { ($0.title, $0.entries.first?.id) })
        XCTAssertEqual(heads["THE 5 PILLARS OF ISLAM"], "FivePillarsOverviewView")
        XCTAssertEqual(heads["THE 6 PILLARS OF ĪMĀN (FAITH)"], "SixPillarsOverviewView")
        XCTAssertEqual(heads["THE 3 PILLARS OF TAWḤĪD"], "ThreePillarsOverviewView")
        XCTAssertEqual(heads["THE THREE HOLY MOSQUES"], "HolyMosquesOverviewView")
        let overviews = IslamArticleCatalog.all.filter { $0.id.hasSuffix("OverviewView") }
        XCTAssertEqual(overviews.count, 4)
        for overview in overviews {
            XCTAssertTrue(overview.emphasized, "\(overview.id) is not set apart in its group")
            XCTAssertNotNil(IslamArticles.destination(for: overview.id), "\(overview.id) does not open")
            XCTAssertFalse(ArticleSources.table[overview.id]?.isEmpty ?? true, "\(overview.id) has no sources")
        }
    }

    /// Every door the old "About ..." cards offered opens a real catalog article (or Proving Islam) as an
    /// ALSO IN THE APP row (Docs/Product/Islam Tab Consistency Design.md, round 1).
    @MainActor
    func testEveryAboutDoorOpensACatalogArticle() {
        for door in SignsAboutDoor.allCases {
            switch door.articleDoor {
            case .provingIslam:
                XCTAssertEqual(door, .provingIslam)
            case .article(let id):
                XCTAssertNotNil(IslamArticleCatalog.byID[id], "\(door) opens \(id), which the catalog does not have")
            default:
                XCTFail("\(door) is not an article door")
            }
        }
    }

    /// Every page of the Islam tab has the Islam Settings gear in the same corner (Abu, 2026-12-26: "consistency
    /// everywhere whether top bar bottom bar everywhere articles foundations courses practices"; Design Grammar 9d). A
    /// new page gets it from `searchablePage`, `selectableArticleList` or `.islamPageBar()`. Read from the source, for
    /// no list of the pages exists: what has a title and none of the three has to be named here, with its reason.
    func testEveryIslamPageHasTheSettingsGear() throws {
        let without: Set<String> = [
            // Sheets: a page over the page, closed and not settled in.
            "TashkeelDetailSheet", "ReadingKeySheet", "LetterTracingChooser", "LetterShareSheet", "JournalEditorSheet",
            "JournalAttachSheet", "DuaSourceSheet", "DuaShareSheet", "DuaLinkSheet", "NameShareSheet",
            // One thing at a time over the whole screen, with its own way out.
            "LessonSlidesView", "DuaSessionView",
            // The watch has no gear in its bar.
            "GrammarLessonWatchView", "TajweedLessonWatchView",
            // An article's diagrams, inside the article's own bar.
            "ArticleVisualsPage",
        ]
        let bars = [".islamPageBar()", ".searchablePage(", ".selectableArticleList(", ".islamSettingsToolbar"]
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("iPhone")
        let page = try NSRegularExpression(pattern: #"^(?:private |fileprivate )?struct (\w+)[^\n]*\{\n.*?^\}"#,
                                           options: [.anchorsMatchLines, .dotMatchesLineSeparators])
        var read = 0
        for folder in ["Islam", "AR"] {
            let files = try XCTUnwrap(FileManager.default.enumerator(at: app.appendingPathComponent(folder), includingPropertiesForKeys: nil))
            for case let file as URL in files where file.pathExtension == "swift" {
                let source = try String(contentsOf: file, encoding: .utf8)
                for match in page.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                    let body = String(source[Range(match.range, in: source)!])
                    guard body.contains(".navigationTitle(") else { continue }
                    read += 1
                    let name = String(source[Range(match.range(at: 1), in: source)!])
                    XCTAssertTrue(without.contains(name) || bars.contains(where: body.contains),
                                  "\(file.lastPathComponent): \(name) has a title and no Settings gear: write .islamPageBar() before its title")
                }
            }
        }
        // Guards the scan itself: a renamed modifier would pass by matching nothing.
        XCTAssertGreaterThan(read, 300)
    }
}
