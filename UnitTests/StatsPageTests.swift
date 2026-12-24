import XCTest
@testable import iPhone

/// The tabs' Stats pages (2026-12-16): which badges stand under a tab and which three it shows, and the
/// clock its day charts are drawn on. With them, where "Pause for Today" ends (2026-12-19).
final class StatsPageTests: XCTestCase {

    // MARK: - The three badges a tab shows

    private let prayer: [AlIslamBadge] = [.firstPrayer, .threeDayStreak, .weekOfSalah, .fortnightOfSalah, .monthOfSalah]

    private func shown(_ count: Int = 3, stamps: [AlIslamBadge: Double] = [:], fractions: [AlIslamBadge: Double] = [:]) -> [AlIslamBadge] {
        TabProgress.highlights(prayer, count: count, isUnlocked: { stamps[$0] != nil }, unlockedAt: { stamps[$0] ?? 0 },
                               fraction: { fractions[$0] ?? 0 })
    }

    /// Nothing done yet: the easiest three, in the catalog's order.
    func testWithNothingEarnedTheEasiestLead() {
        XCTAssertEqual(shown(), [.firstPrayer, .threeDayStreak, .weekOfSalah])
    }

    /// The one earned last, then the two nearest to being earned.
    func testTheLastEarnedThenTheNearest() {
        XCTAssertEqual(shown(stamps: [.firstPrayer: 100, .threeDayStreak: 300],
                             fractions: [.weekOfSalah: 0.4, .fortnightOfSalah: 0.2, .monthOfSalah: 0.9]),
                       [.threeDayStreak, .monthOfSalah, .weekOfSalah])
    }

    /// Badges earned before the app kept dates all carry 0: the hardest of them leads.
    func testUndatedBadgesLeadWithTheHardest() {
        XCTAssertEqual(shown(stamps: [.firstPrayer: 0, .threeDayStreak: 0, .weekOfSalah: 0]).first, .weekOfSalah)
    }

    /// Everything earned still fills the row, latest first, and no badge is shown twice.
    func testWithEverythingEarnedTheRowIsFull() {
        let stamps = Dictionary(uniqueKeysWithValues: prayer.enumerated().map { ($1, Double($0 + 1)) })
        XCTAssertEqual(shown(stamps: stamps), [.monthOfSalah, .fortnightOfSalah, .weekOfSalah])
        XCTAssertEqual(Set(shown(5, stamps: stamps)).count, 5)
    }

    /// Every badge belongs to exactly one tab, so "3 of 18 earned" across the tabs adds up to the whole.
    func testEveryBadgeStandsUnderOneTab() {
        let placed = TutorialTab.allCases.flatMap(TabProgress.badges)
        XCTAssertEqual(placed.count, AlIslamBadge.allCases.count)
        XCTAssertEqual(Set(placed).count, placed.count)
    }

    // MARK: - The day charts' clock

    private func day(from start: Date, hours: Double, anchor: Date) -> SunDay {
        SunDay(start: start, end: start.addingTimeInterval(hours * 3600), anchor: anchor, samples: [], markers: [], nextFajr: nil,
               spans: [], windows: [], midnight: nil, latitude: 0, longitude: 0, qibla: nil)
    }

    /// The axis names 12 and 6 o'clock, at 12 and 6 o'clock, wherever the charts' own hours begin: in a
    /// zone half an hour off UTC `start` is half past.
    func testTheAxisStandsOnTheClocksHours() {
        let calendar = Calendar.current
        let anchor = calendar.startOfDay(for: calendar.date(from: DateComponents(year: 2026, month: 12, day: 10))!)
        let day = day(from: anchor.addingTimeInterval(4.5 * 3600), hours: 26, anchor: anchor)
        XCTAssertEqual(day.sixHours.map { calendar.component(.hour, from: $0) }, [6, 12, 18, 0, 6])
        XCTAssertEqual(Set(day.sixHours.map { calendar.component(.minute, from: $0) }), [0])
    }

    // MARK: - Where "Pause for Today" ends

    private var newYork: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        newYork.date(from: DateComponents(year: 2026, month: 6, day: day, hour: hour, minute: minute))!
    }

    /// Where a pause taken at `now` ends, with Fajr at 4:30 every morning.
    private func pauseEnd(_ now: Date, fajr: (Int, Int)? = (4, 30)) -> Date {
        Settings.endOfTodayForPause(from: now, calendar: newYork) { day in
            fajr.flatMap { newYork.date(bySettingHour: $0.0, minute: $0.1, second: 0, of: day) }
        }
    }

    /// At 11 PM the coming Fajr is five and a half hours off. It was passed over for the one after it,
    /// and all of the next day was silent.
    func testLateInTheEveningItEndsAtTheComingFajr() {
        XCTAssertEqual(pauseEnd(date(10, 23)), date(11, 4, 30))
        XCTAssertEqual(pauseEnd(date(10, 9)), date(11, 4, 30))
    }

    /// After midnight, "today" is the day ahead and not the last hours of the night.
    func testAfterMidnightItCoversTheDayAhead() {
        XCTAssertEqual(pauseEnd(date(11, 0, 5)), date(12, 4, 30))
        XCTAssertEqual(pauseEnd(date(11, 3, 59)), date(12, 4, 30))
    }

    /// With no prayer times to go by it ends at midnight.
    func testWithoutPrayerTimesItEndsAtMidnight() {
        XCTAssertEqual(pauseEnd(date(10, 15), fajr: nil), date(11, 0))
    }

    // MARK: - The parts of a page

    /// Each part's foot opens the next one and the last has none, every part has a chip and a symbol, and
    /// every part that can be next says what it shows.
    private func checkParts<Topic: StatsTopic>(_: Topic.Type, first: Topic, file: StaticString = #filePath, line: UInt = #line) {
        let all = Array(Topic.allCases)
        XCTAssertEqual(all.first, first, file: file, line: line)
        XCTAssertEqual(all.map(\.next), all.dropFirst().map(Optional.some) + [nil], file: file, line: line)
        XCTAssertEqual(Set(all.map(\.title)).count, all.count, file: file, line: line)
        for part in all {
            XCTAssertFalse(part.title.isEmpty, file: file, line: line)
            XCTAssertNotNil(UIImage(systemName: part.systemImage), part.systemImage, file: file, line: line)
        }
        for part in all.dropFirst() { XCTAssertFalse(part.summary.isEmpty, part.title, file: file, line: line) }
    }

    func testTheQuranAndAdhanPagesComeInParts() {
        checkParts(QuranNumbersTopic.self, first: .mushaf)
        checkParts(AdhanStatsTopic.self, first: .today)
    }
}
