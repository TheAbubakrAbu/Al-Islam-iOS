import XCTest
@testable import iPhone

/// The Fasting Tracker's rules (FastingLog.swift) and its reminders (FastingReminders.swift): which day carries
/// which fast, what is owed, a Merge of two devices' logs, and what is said the evening before.
final class FastingLogTests: XCTestCase {
    private func calendar(offset: Int = 0, zone: String = "America/New_York") -> FastingCalendar {
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = TimeZone(identifier: zone)!
        var civil = Calendar(identifier: .gregorian)
        civil.timeZone = TimeZone(identifier: zone)!
        return FastingCalendar(hijri: hijri, offset: offset, civil: civil)
    }

    /// The civil day a Hijri date falls on.
    private func day(_ year: Int, _ month: Int, _ day: Int, in calendar: FastingCalendar) -> FastingDay {
        calendar.days(ofHijriYear: year, month: month)[day - 1]
    }

    private func entries(_ marks: [(FastingDay, FastMark)]) -> [String: FastEntry] {
        Dictionary(uniqueKeysWithValues: marks.map { ($0.0.key, FastEntry(mark: $0.1, at: 1)) })
    }

    // MARK: Days

    func testAMonthReadsBackAsItself() {
        for offset in [-2, 0, 1] {
            let calendar = calendar(offset: offset)
            for month in 1...12 {
                let days = calendar.days(ofHijriYear: 1448, month: month)
                XCTAssertTrue((29...30).contains(days.count), "month \(month)")
                XCTAssertEqual(days.map(\.hijriDay), Array(1...days.count), "month \(month), offset \(offset)")
                XCTAssertTrue(days.allSatisfy { $0.hijriMonth == month && $0.hijriYear == 1448 })
                XCTAssertEqual(Set(days.map(\.key)).count, days.count)
            }
        }
    }

    func testTheOffsetMovesTheDay() {
        let plain = calendar(), ahead = calendar(offset: 1)
        let ramadan = day(1448, 9, 1, in: plain)
        // A day ahead, the same civil day is already the second.
        XCTAssertEqual(ahead.day(for: ramadan.date).hijriDay, 2)
        XCTAssertEqual(ahead.daysBetween(day(1448, 9, 1, in: ahead).date, ramadan.date), 1)
    }

    func testNoFastIsRecommendedOnAForbiddenDay() {
        let calendar = calendar()
        for (month, date) in [(10, 1), (12, 10), (12, 11), (12, 12), (12, 13)] {
            let day = day(1448, month, date, in: calendar)
            XCTAssertTrue(day.isForbidden, "\(month)/\(date)")
            XCTAssertFalse(day.isRecommended)
            XCTAssertEqual(day.occasions.count, 1, "a forbidden day carries nothing else")
        }
        // The 13th of Dhul-Hijjah is no white day; the 14th and 15th still are.
        XCTAssertTrue(day(1448, 12, 14, in: calendar).occasions.contains(.whiteDay))
    }

    func testTheNamedDays() {
        let calendar = calendar()
        XCTAssertEqual(day(1448, 12, 9, in: calendar).occasions.first, .arafah)
        XCTAssertEqual(day(1448, 1, 10, in: calendar).occasions.first, .ashura)
        XCTAssertEqual(day(1448, 1, 9, in: calendar).occasions.first, .tasua)
        XCTAssertEqual(day(1448, 12, 1, in: calendar).occasions.first, .dhulHijjah)
        for date in 13...15 { XCTAssertEqual(day(1448, 7, date, in: calendar).occasions.first, .whiteDay) }
        XCTAssertTrue(calendar.days(ofHijriYear: 1448, month: 9).allSatisfy { $0.isRamadan && $0.occasions == [.ramadan] })
    }

    func testMondaysAndThursdays() {
        let days = calendar().days(ofHijriYear: 1448, month: 5)
        for day in days {
            XCTAssertEqual(day.occasions.contains(.monday), day.weekday == 2)
            XCTAssertEqual(day.occasions.contains(.thursday), day.weekday == 5)
        }
    }

    /// No voluntary fast is begun after the 15th of Sha'ban (IslamQA 13726).
    func testLateShabanIsNotRecommended() {
        let days = calendar().days(ofHijriYear: 1448, month: 8)
        XCTAssertTrue(days.filter { $0.hijriDay > 15 }.allSatisfy { !$0.isRecommended && !$0.isFridayAlone })
        XCTAssertTrue(days[13].isRecommended)
    }

    func testFridayAloneIsNotAWhiteDayOrArafah() {
        let calendar = calendar()
        for month in [2, 7, 12] {
            for day in calendar.days(ofHijriYear: 1448, month: month) where day.weekday == 6 {
                XCTAssertEqual(day.isFridayAlone, !day.isRecommended && !day.isForbidden, day.key)
            }
        }
        XCTAssertFalse(calendar.days(ofHijriYear: 1448, month: 9).contains(where: \.isFridayAlone))
    }

    /// Civil days counted across both clock changes, in zones either side of the date line.
    func testClockChangesLoseNoDay() {
        for zone in ["America/New_York", "Asia/Beirut", "Pacific/Auckland", "Africa/Cairo"] {
            let calendar = calendar(zone: zone)
            let start = calendar.date(forKey: "2026-01-01")!
            let keys = (0..<730).map { calendar.day($0, after: start).key }
            XCTAssertEqual(Set(keys).count, 730, zone)
            XCTAssertEqual(keys, keys.sorted(), zone)
        }
    }

    func testMonthsTurnTheYear() {
        XCTAssertTrue(FastingCalendar.month(1, from: 1448, 12) == (1449, 1))
        XCTAssertTrue(FastingCalendar.month(-1, from: 1448, 1) == (1447, 12))
        XCTAssertTrue(FastingCalendar.month(-14, from: 1448, 1) == (1446, 11))
        XCTAssertTrue(FastingCalendar.month(0, from: 1448, 12) == (1448, 12))
    }

    func testNextRamadan() {
        let calendar = calendar()
        let first = day(1448, 9, 1, in: calendar)
        XCTAssertEqual(calendar.key(for: calendar.nextRamadan(after: day(1448, 8, 1, in: calendar).date)!), first.key)
        // While it is on, and after it, the next is next year's.
        let next = day(1449, 9, 1, in: calendar).key
        XCTAssertEqual(calendar.key(for: calendar.nextRamadan(after: first.date)!), next)
        XCTAssertEqual(calendar.key(for: calendar.nextRamadan(after: day(1448, 10, 2, in: calendar).date)!), next)
    }

    // MARK: What is coming

    func testComingUpGroupsTheWhiteDaysAndKeepsOneOfEach() {
        let calendar = calendar()
        let rows = calendar.comingUp(after: day(1448, 7, 1, in: calendar).date)
        XCTAssertEqual(rows.filter { $0.occasion == .whiteDay }.count, 1)
        XCTAssertEqual(rows.first { $0.occasion == .whiteDay }?.days.map(\.hijriDay), [13, 14, 15])
        XCTAssertEqual(rows.filter { $0.occasion == .monday || $0.occasion == .thursday }.count, 1)
        XCTAssertEqual(rows.map(\.first.key), rows.map(\.first.key).sorted())
        XCTAssertFalse(rows.contains { $0.days.contains(where: \.isLateShaban) })
    }

    func testComingUpInDhulHijjah() {
        let calendar = calendar()
        let rows = calendar.comingUp(after: day(1448, 11, 29, in: calendar).date, within: 25)
        XCTAssertEqual(rows.first { $0.occasion == .dhulHijjah }?.days.last?.hijriDay, 8)
        XCTAssertNotNil(rows.first { $0.occasion == .arafah })
        XCTAssertEqual(rows.first { $0.occasion == .whiteDay }?.days.map(\.hijriDay), [14, 15])
    }

    // MARK: The record

    func testToMakeUp() {
        let calendar = calendar()
        let ramadan = calendar.days(ofHijriYear: 1448, month: 9)
        var record = FastingRecord(entries: entries([(ramadan[0], .fasted), (ramadan[1], .missed), (ramadan[2], .missed),
                                                     (day(1448, 10, 5, in: calendar), .makeUp)]), owedBefore: 4)
        XCTAssertEqual(record.owed, 6)
        XCTAssertEqual(record.toMakeUp, 5)
        record.entries[ramadan[1].key] = FastEntry(mark: .none, at: 2)
        XCTAssertEqual(record.toMakeUp, 4)
        record.owedBefore = 0
        record.entries[ramadan[2].key] = nil
        XCTAssertEqual(record.toMakeUp, 0, "never below zero")
    }

    func testSixOfShawwalLeaveOutEidAndMakeUps() {
        let calendar = calendar()
        let shawwal = calendar.days(ofHijriYear: 1448, month: 10)
        var marks: [(FastingDay, FastMark)] = [(shawwal[0], .fasted), (shawwal[1], .makeUp)]
        marks += shawwal[2...4].map { ($0, .fasted) }
        XCTAssertEqual(FastingRecord(entries: entries(marks)).sixOfShawwal(1448, in: calendar), 3)
        marks += shawwal[5...12].map { ($0, .fasted) }
        XCTAssertEqual(FastingRecord(entries: entries(marks)).sixOfShawwal(1448, in: calendar), 6)
        XCTAssertEqual(FastingRecord(entries: entries(marks)).sixOfShawwal(1447, in: calendar), 0)
    }

    func testTheYearByKind() {
        let calendar = calendar()
        let record = FastingRecord(entries: entries([
            (day(1448, 9, 1, in: calendar), .fasted), (day(1448, 9, 2, in: calendar), .missed),
            (day(1448, 7, 13, in: calendar), .fasted), (day(1448, 7, 20, in: calendar), .makeUp),
            (day(1447, 7, 13, in: calendar), .fasted),
        ]))
        XCTAssertEqual(record.year(1448, in: calendar), .init(ramadan: 1, voluntary: 1, madeUp: 1))
        XCTAssertEqual(record.year(1447, in: calendar), .init(ramadan: 0, voluntary: 1, madeUp: 0))
    }

    func testExemptDaysOfRamadanAreAskedAboutOnce() {
        let calendar = calendar()
        let ramadan = calendar.days(ofHijriYear: 1448, month: 9)
        let exempt: Set<String> = [ramadan[4].key, ramadan[5].key, ramadan[6].key, day(1448, 7, 4, in: calendar).key]
        var record = FastingRecord()
        XCTAssertEqual(record.unansweredExempt(exempt, in: calendar), ramadan[4...6].map(\.key))
        record.entries = entries([(ramadan[4], .missed), (ramadan[5], .none)])
        XCTAssertEqual(record.unansweredExempt(exempt, in: calendar), [ramadan[6].key])
    }

    func testAnUnknownMarkFromANewerBuildReadsAsNone() throws {
        let data = Data(#"{"2027-02-10":{"mark":"vow","at":5},"2027-02-11":{"mark":"fasted","at":6}}"#.utf8)
        let log = try JSONDecoder().decode([String: FastEntry].self, from: data)
        XCTAssertEqual(log["2027-02-10"]?.mark, FastMark.none)
        XCTAssertEqual(log["2027-02-11"]?.mark, .fasted)
    }

    // MARK: Reminders

    private func plan(_ days: [FastingDay], _ options: FastingReminderPlan.Options, record: FastingRecord = .init(),
                      in calendar: FastingCalendar) -> [FastingReminderPlan.Item] {
        FastingReminderPlan.items(for: days, record: record, options: options, calendar: calendar)
    }

    func testNoReminderIsSentUntilAskedFor() {
        let calendar = calendar()
        XCTAssertTrue((1...12).allSatisfy { plan(calendar.days(ofHijriYear: 1448, month: $0), .init(), in: calendar).isEmpty })
    }

    func testAtMostOneReminderADayAndNoneToFastWhereNoneIsValid() {
        let calendar = calendar()
        let options = FastingReminderPlan.Options(weekly: true, whiteDays: true, shawwal: true, makeUp: true)
        let record = FastingRecord(owedBefore: 3)
        for month in 1...12 {
            let items = plan(calendar.days(ofHijriYear: 1448, month: month), options, record: record, in: calendar)
            XCTAssertEqual(Set(items.map(\.day.key)).count, items.count)
            XCTAssertFalse(items.contains { $0.day.isForbidden || $0.day.isRamadan })
        }
    }

    func testWhiteDaysAreSaidOnceAndOpenOnThe14thInDhulHijjah() {
        let calendar = calendar()
        let options = FastingReminderPlan.Options(whiteDays: true)
        XCTAssertEqual(plan(calendar.days(ofHijriYear: 1448, month: 7), options, in: calendar).map(\.hijriDays), [[13, 14, 15]])
        XCTAssertEqual(plan(calendar.days(ofHijriYear: 1448, month: 12), options, in: calendar).map(\.hijriDays), [[14, 15]])
    }

    func testAshuraAndArafahAreLeftToTheCalendarsOwnReminders() {
        let calendar = calendar()
        var options = FastingReminderPlan.Options(weekly: true, whiteDays: true)
        // A year whose Arafah or Ashura is a Monday or a Thursday, so the week's reminder would double it.
        let doubled = (1440...1470).flatMap { [day($0, 12, 9, in: calendar), day($0, 1, 10, in: calendar)] }
            .filter { $0.occasions.contains(.monday) || $0.occasions.contains(.thursday) }
        XCTAssertFalse(doubled.isEmpty)
        XCTAssertTrue(plan(doubled, options, in: calendar).isEmpty)
        options.calendarReminds = false
        XCTAssertEqual(plan(doubled, options, in: calendar).count, doubled.count)
    }

    func testShawwalStopsAtSixAndMentionsWhatIsOwed() {
        let calendar = calendar()
        let shawwal = calendar.days(ofHijriYear: 1448, month: 10)
        let options = FastingReminderPlan.Options(shawwal: true)
        XCTAssertEqual(plan(shawwal, options, in: calendar).map(\.day.hijriDay), [2, 9, 16, 23])
        XCTAssertEqual(plan(shawwal, options, record: .init(owedBefore: 2), in: calendar).first?.owed, 2)
        let done = FastingRecord(entries: entries(shawwal[1...6].map { ($0, .fasted) }))
        XCTAssertTrue(plan(shawwal, options, record: done, in: calendar).isEmpty)
    }

    func testMakeUpRemindersComeInShabanWhileDaysAreOwed() {
        let calendar = calendar()
        let shaban = calendar.days(ofHijriYear: 1448, month: 8)
        let options = FastingReminderPlan.Options(makeUp: true)
        XCTAssertTrue(plan(shaban, options, in: calendar).isEmpty)
        let items = plan(shaban, options, record: .init(owedBefore: 2), in: calendar)
        XCTAssertEqual(items.map(\.day.hijriDay), [1, 15])
        XCTAssertEqual(items.first?.untilRamadan, shaban.count)
    }

    func testEveryReminderHasWords() {
        let calendar = calendar()
        let options = FastingReminderPlan.Options(weekly: true, whiteDays: true, shawwal: true, makeUp: true)
        for owed in [0, 1, 4] {
            for month in [7, 8, 10] {
                for item in plan(calendar.days(ofHijriYear: 1448, month: month), options, record: .init(owedBefore: owed), in: calendar) {
                    for today in [true, false] {
                        let body = FastingReminderPlan.body(item, today: today)
                        XCTAssertFalse(body.isEmpty)
                        XCTAssertFalse(body.contains("\u{2014}"))
                    }
                }
            }
        }
    }
}
