#if os(iOS)
import XCTest
@testable import iPhone

/// The longest and the shortest day in Adhan Stats, checked against dates and lengths any almanac gives, in the
/// north, the south, by the equator and past the Arctic Circle; and the drawings that came with it (2026-12-30).
final class SeasonsTests: XCTestCase {
    private let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? Date()
    }

    private func monthAndDay(_ date: Date) -> (Int, Int) {
        let parts = utc.dateComponents([.month, .day], from: date)
        return (parts.month ?? 0, parts.day ?? 0)
    }

    func testNewYorkHasItsLongestDayInJune() {
        let year = SeasonsYear.make(latitude: 40.7128, longitude: -74.006, now: date(2026, 12, 30))
        XCTAssertEqual(monthAndDay(year.longest.noon).0, 6)
        XCTAssertTrue((20...22).contains(monthAndDay(year.longest.noon).1))
        XCTAssertEqual(monthAndDay(year.shortest.noon).0, 12)
        XCTAssertTrue((20...22).contains(monthAndDay(year.shortest.noon).1))
        // 15 h 5 m and 9 h 15 m, as the U.S. Naval Observatory has them.
        XCTAssertEqual(year.longest.light, 15.09, accuracy: 0.05)
        XCTAssertEqual(year.shortest.light, 9.25, accuracy: 0.05)
        XCTAssertEqual(year.longest.peak, 90 - 40.71 + 23.44, accuracy: 0.3)
        XCTAssertEqual(year.shortest.peak, 90 - 40.71 - 23.44, accuracy: 0.3)
        XCTAssertEqual(year.grows, true, "the days grow after the December solstice")
        XCTAssertFalse(year.isEven)
    }

    func testTheSouthHasItInDecember() {
        let year = SeasonsYear.make(latitude: -33.8688, longitude: 151.2093, now: date(2026, 12, 30))
        XCTAssertEqual(monthAndDay(year.longest.noon).0, 12)
        XCTAssertEqual(monthAndDay(year.shortest.noon).0, 6)
        XCTAssertGreaterThan(year.longest.light, year.shortest.light + 4)
        XCTAssertEqual(year.grows, false, "and there the days shrink after it")
    }

    func testByTheEquatorNoDayIsLongerThanAnother() {
        XCTAssertTrue(SeasonsYear.make(latitude: 0.0, longitude: 32.58, now: date(2026, 12, 30)).isEven)
    }

    func testPastTheArcticCircleTheSunStaysUpAndStaysDown() {
        let year = SeasonsYear.make(latitude: 69.6492, longitude: 18.9553, now: date(2026, 12, 30))
        XCTAssertEqual(year.longest.light, 24)
        XCTAssertEqual(year.shortest.light, 0)
        XCTAssertNil(year.longest.riseAzimuth)
    }

    func testTheYearShownAlwaysHoldsBothSolsticesAndToday() {
        for month in 1 ... 12 {
            for day in [1, 15, 28] {
                let now = date(2027, month, day)
                let year = SeasonsYear.make(latitude: 30.04, longitude: 31.24, now: now)
                for held in [year.june.noon, year.december.noon, year.today.noon] {
                    XCTAssertTrue(year.start ... year.end ~= held, "\(month)/\(day)")
                    XCTAssertTrue(year.days.contains { $0.noon == held }, "\(month)/\(day)")
                }
                XCTAssertEqual(year.days.map(\.noon), year.days.map(\.noon).sorted())
                XCTAssertTrue(year.equinoxes.allSatisfy { year.start ... year.end ~= $0 }, "\(month)/\(day)")
            }
        }
    }

    // MARK: The drawings beside it

    func testEveryPaintingAPageNamesIsDrawn() {
        var named: [String] = Array(ArticleScenes.cut.keys)
        named += AdhanStatsTopic.allCases.map(\.scene) + QuranNumbersTopic.allCases.map(\.scene)
        named += HadithNumbersTopic.allCases.map(\.scene) + IslamStatsTopic.allCases.map(\.scene) + YouTopic.allCases.map(\.scene)
        named += FaithPictures.allCases.map(\.scene) + TutorialTab.allCases.map(\.aboutScene)
        for name in named { XCTAssertNotNil(ArticleScenes.all[name], "\(name) is not drawn") }
        // The parts of one page never open on the same painting.
        XCTAssertEqual(Set(AdhanStatsTopic.allCases.map(\.scene)).count, AdhanStatsTopic.allCases.count)
        XCTAssertEqual(Set(FaithPictures.allCases.map(\.scene)).count, FaithPictures.allCases.count)
    }

    func testTheFastingYearColorsEachDayByItsRuling() {
        let calendar = FastingCalendar(hijri: Settings.shared.hijriCalendar, offset: 0)
        func kind(_ month: Int, _ day: Int) -> FastingYearMap.Kind? {
            calendar.days(ofHijriYear: 1448, month: month).first { $0.hijriDay == day }.map(FastingYearMap.Kind.init)
        }
        XCTAssertEqual(kind(1, 9), .best)
        XCTAssertEqual(kind(1, 10), .best)
        XCTAssertEqual(kind(8, 15), .best)
        // Muharram is the best month after Ramadan, and he fasted most in Sha'ban: neither is just "any other day".
        for day in 1 ... 8 { XCTAssertEqual(kind(1, day), .weekly, "\(day) Muharram") }
        for day in 1 ... 12 { XCTAssertEqual(kind(8, day), .weekly, "\(day) Sha'ban") }
        XCTAssertEqual(kind(8, 20), .late)
        XCTAssertEqual(kind(9, 1), .ramadan)
        XCTAssertEqual(kind(10, 1), .forbidden)
        XCTAssertEqual(kind(12, 9), .best)
        for day in 10 ... 13 { XCTAssertEqual(kind(12, day), .forbidden, "\(day) Dhul-Hijjah") }
        XCTAssertEqual(kind(12, 14), .best)
    }

    func testTheNoonShadowFollowsTheSun() throws {
        let place = Location(city: "New York", latitude: 40.7128, longitude: -74.006)
        let summer = try XCTUnwrap(ShadowDay.noonRatio(on: date(2026, 6, 21, hour: 17), at: place))
        let winter = try XCTUnwrap(ShadowDay.noonRatio(on: date(2026, 12, 21, hour: 17), at: place))
        XCTAssertEqual(summer, 0.31, accuracy: 0.02)
        XCTAssertEqual(winter, 2.05, accuracy: 0.05)
        XCTAssertNil(ShadowDay.noonRatio(on: date(2026, 12, 21), at: Location(city: "Tromsø", latitude: 69.65, longitude: 18.96)))
    }

    func testTheNumbersOnAModelStandInItsPictureAndApart() {
        for site in HolySite.allCases {
            let places = SitePicture.places(site)
            XCTAssertGreaterThanOrEqual(places.count, 4, site.rawValue)
            XCTAssertTrue(Set(places.map(\.id)).isSubset(of: Set(site.parts.map(\.id))))
            let size = CGSize(width: 361, height: 361 / SitePicture.shape)
            let spots = SiteNumbers.apart(places.map { CGPoint(x: $0.point.x * size.width, y: $0.point.y * size.height) }, in: size)
            for a in spots.indices {
                XCTAssertTrue(CGRect(origin: .zero, size: size).contains(spots[a]), site.rawValue)
                for b in spots.indices where b > a {
                    XCTAssertGreaterThan(hypot(spots[a].x - spots[b].x, spots[a].y - spots[b].y), 21, "\(site.rawValue) \(a) \(b)")
                }
            }
        }
    }
}
#endif
