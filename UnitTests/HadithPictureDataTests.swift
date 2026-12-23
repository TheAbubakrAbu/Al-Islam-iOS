import XCTest
@testable import iPhone

/// The counts the Hadith pictures draw (`HadithPictureData`, Scripts/build_hadith_pictures.py), held to the
/// packs they were counted from: a ribbon that says 1,062 narrations opens 1,062 narrations. They fail
/// when a pack is rebuilt and the pictures' file is not.
final class HadithPictureDataTests: XCTestCase {

    private var data: HadithPictureData { HadithPictureData.shared }
    private var store: HadithNarratorStore { HadithNarratorStore.shared }

    func testTheFileShipsAndBelongsToTheseNarrators() {
        XCTAssertTrue(data.isBundled)
        XCTAssertFalse(data.heardFrom(3).isEmpty, "the links were counted on other narrators")
    }

    /// Every stream of some narrators, the busy and the rare: its count is the length of the list a tap opens.
    func testALinkOpensAsManyNarrationsAsItCounts() throws {
        for narrator in [1, 3, 250, 2_000, 9_000] {
            for link in data.heardFrom(narrator).prefix(4) + data.heardFrom(narrator).suffix(2) {
                XCTAssertEqual(HadithRoad.link(teacher: link.id, student: narrator).narrations().count, link.count,
                               "\(link.id) to \(narrator)")
            }
            for link in data.passedOn(narrator).prefix(4) {
                XCTAssertEqual(HadithRoad.link(teacher: narrator, student: link.id).narrations().count, link.count,
                               "\(narrator) to \(link.id)")
                XCTAssertEqual(data.count(from: narrator, to: link.id), link.count)
            }
        }
    }

    func testARoadOpensAsManyNarrationsAsItCounts() {
        let roads = data.roads
        XCTAssertGreaterThanOrEqual(roads.count, 10)
        XCTAssertEqual(roads.map(\.count), roads.map(\.count).sorted(by: >))
        for road in roads {
            XCTAssertEqual(HadithRoad.road(road.narrators).narrations().count, road.count, "\(road.narrators)")
            XCTAssertEqual(store.profile(id: road.narrators[0])?.generation, 1, "a road starts at a Companion")
        }
    }

    /// The Prophet ﷺ first, a book for every compiler taught, and the rest run together without losing any.
    func testTheRiverLosesNoNarration() throws {
        for id in [1, 3] {
            let profile = try XCTUnwrap(store.profile(id: id))
            let streams = NarratorStream.all(of: profile)
            if profile.fromProphet > 0 {
                XCTAssertEqual(streams.from.first?.end, .prophet)
                XCTAssertEqual(streams.from.first?.count, HadithRoad.fromProphet(id).narrations().count)
            }
            for (side, all) in [(NarratorStream.Side.from, streams.from), (.onto, streams.onto)] {
                let drawn = NarratorStream.folded(all, side: side)
                XCTAssertLessThanOrEqual(drawn.count, NarratorStream.drawn + 1)
                XCTAssertEqual(drawn.reduce(0) { $0 + $1.count }, all.reduce(0) { $0 + $1.count })
            }
            let books = streams.onto.compactMap { stream -> (String, Int)? in
                if case let .book(slug) = stream.end { return (slug, stream.count) }
                return nil
            }
            XCTAssertEqual(books.reduce(0) { $0 + $1.1 }, profile.teacher)
            for (slug, count) in books {
                XCTAssertEqual(HadithRoad.taught(id, slug: slug).narrations().count, count)
            }
        }
    }

    /// Every book's lengths and grades, row for row with the book; the two Sahihs sahih throughout.
    @MainActor
    func testEveryBookHasItsLengthsAndGrades() throws {
        for book in HadithCatalogBook.all {
            let rows = try XCTUnwrap(HadithStore.shared.book(book)).hadiths.count
            let counted = try XCTUnwrap(data.book(book.slug, rows: rows), "\(book.slug) was counted on other rows")
            XCTAssertEqual(counted.words.count, rows)
            XCTAssertEqual(counted.grades.count, rows)
            XCTAssertNil(data.book(book.slug, rows: rows + 1), "a file of other rows must not be drawn")
            let grades = try XCTUnwrap(HadithBookGrades.make(book, hadiths: rows))
            XCTAssertEqual(grades.counts.reduce(0) { $0 + $1.count }, rows)
            if book.slug == "bukhari" { XCTAssertEqual(grades.counts.map(\.category), [.sahih]) }
            // Muslim's Introduction wears no badge and counts under no grade.
            if book.slug == "muslim" {
                XCTAssertEqual(grades.counts.map(\.category), [.sahih, .none])
                XCTAssertEqual(grades.counts.last?.count, 91)
            }
        }
    }

    /// No book shares more hadiths with another than it has, and the two Sahihs share many.
    @MainActor
    func testTheBooksShareNoMoreThanTheyHold() throws {
        for book in HadithCatalogBook.all {
            let rows = try XCTUnwrap(HadithStore.shared.book(book)).hadiths.count
            for (other, count) in data.shared(book.slug) {
                // Hisn al-Muslim is the Islam tab's, not the shelf's: counted, and left out of the pictures.
                XCTAssertTrue(HadithCatalogBook.bySlug[other] != nil || other == "hisn_almuslim", other)
                XCTAssertLessThanOrEqual(count, rows, "\(book.slug) in \(other)")
            }
        }
        XCTAssertGreaterThan(data.shared("bukhari")["muslim"] ?? 0, 2_500)
    }

    /// The stories named by hand are the longest hadiths of the two Sahihs: any row longer than the last of
    /// them is another telling of one already there.
    @MainActor
    func testTheLongestStoriesAreStillTheLongest() throws {
        let otherTellings: Set<String> = ["bukhari 4418", "muslim 2770a", "bukhari 4750", "bukhari 2661"]
        var words: [String: Int] = [:]
        for slug in ["bukhari", "muslim"] {
            let opened = try XCTUnwrap(HadithStore.shared.book(try XCTUnwrap(HadithCatalogBook.bySlug[slug])))
            let counted = try XCTUnwrap(data.book(slug, rows: opened.hadiths.count))
            for (row, hadith) in opened.hadiths.enumerated() {
                guard let citation = hadith.citation else { continue }
                words["\(slug) \(citation)"] = max(words["\(slug) \(citation)"] ?? 0, Int(counted.words[row]))
            }
        }
        let named = HadithLongStory.all.map { "\($0.slug) \($0.number)" }
        let counts = try named.map { try XCTUnwrap(words[$0], "\($0) is not in the book") }
        XCTAssertEqual(counts, counts.sorted(by: >), "the stories are listed longest first")
        let shortest = try XCTUnwrap(counts.last)
        let longer = Set(words.filter { $0.value >= shortest }.keys)
        XCTAssertEqual(longer, Set(named).union(otherTellings))
    }

    /// The rows of the five generations: each narrator in his own, every run joining two rows that stop at
    /// a stop drawn, and no run counted above what the link holds.
    func testTheGenerationsJoinTeacherToStudent() {
        let narrators = store.allProfiles().filter { $0.generation > 0 && $0.narrations > 0 }.map {
            HadithNumbers.NarratorDot(id: $0.id, arabic: $0.name, english: $0.english, generation: $0.generation,
                                      narrations: $0.narrations, fromProphet: $0.fromProphet)
        }
        let flow = GenerationFlow.make(narrators)
        XCTAssertEqual(flow.rows, GenerationFlow.generations + 2)
        for row in 1...GenerationFlow.generations {
            XCTAssertEqual(flow.stops.filter { $0.row == row }.count, GenerationFlow.across)
        }
        for run in flow.runs {
            XCTAssertEqual(flow.stops[run.lower].row, flow.stops[run.upper].row + 1)
            XCTAssertGreaterThan(run.count, 0)
        }
        XCTAssertTrue(flow.stops.contains { if case .book("muslim") = $0.kind { return true } else { return false } })
    }

    /// A narrator's page is whole on its first frame (no spinner), so what the river reads is timed: the
    /// first page opens the links, every later one only its own.
    func testAPageOpensItsRiverQuickly() throws {
        let profile = try XCTUnwrap(store.profile(id: 1))
        data.purge()
        let clock = ContinuousClock()
        let first = clock.measure { _ = NarratorStream.all(of: profile) }
        let later = clock.measure { _ = NarratorStream.all(of: profile) }
        print("river: first \(first), later \(later)")
        XCTAssertLessThan(later, .milliseconds(60))
    }
}
