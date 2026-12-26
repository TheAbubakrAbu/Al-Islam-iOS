import XCTest
@testable import iPhone

/// The edges of a day: what is left of a plan once today is read, the evening after a reading past midnight, a
/// pause carried into another time zone, and "100%" kept for the whole of it.
@MainActor
final class DayEdgeTests: XCTestCase {
    private func plan(_ perDay: Int) -> QuranPlan {
        QuranPlan(startDate: Date(), endDate: nil, ayahsPerDay: perDay, dayKey: "", dayStartCompleted: 0, startCompleted: 0)
    }

    private func days(_ perDay: Int, remaining: Int, doneToday: Int) -> Int? {
        QuranPlannerMath.projectedFinish(plan: plan(perDay), remaining: remaining, doneToday: doneToday).flatMap {
            Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: $0).day
        }
    }

    /// Today's own portion is today's until the day is over: reading part of it is being on the plan, and
    /// "ahead" is only what is read past it (2026-12-25). Ten days, a hundred ayahs a day, two days gone.
    func testThePaceIsAheadOnlyPastTodaysPortion() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let plan = QuranPlan(startDate: calendar.date(byAdding: .day, value: -2, to: today)!,
                             endDate: calendar.date(byAdding: .day, value: 7, to: today)!,
                             ayahsPerDay: nil, dayKey: "", dayStartCompleted: 0, startCompleted: 0)
        func pace(_ completed: Int) -> Int? { QuranPlannerMath.paceDelta(plan: plan, totalAyahs: 1_000, totalCompleted: completed) }
        XCTAssertEqual(pace(150), -50, "behind is still behind")
        XCTAssertEqual(pace(200), 0)
        XCTAssertEqual(pace(250), 0, "half of today's hundred is on the plan, not fifty ahead")
        XCTAssertEqual(pace(300), 0)
        XCTAssertEqual(pace(350), 50, "past today's portion is ahead")
    }

    /// The date can go back as well as forward (a flight west across midnight): the day returned to keeps
    /// what was read in it, and the day left keeps its own count (2026-12-25).
    func testADayReturnedToKeepsWhatWasReadInIt() {
        let settings = Settings.shared
        let saved = settings.quranPlan
        defer { settings.quranPlan = saved }
        let today = QuranPlan.dayKey(for: Date())
        let tomorrow = QuranPlan.dayKey(for: Calendar.current.date(byAdding: .day, value: 1, to: Date())!)
        settings.quranPlan = QuranPlan(startDate: Date(), endDate: nil, ayahsPerDay: 100, dayKey: tomorrow,
                                       dayStartCompleted: 340, startCompleted: 0, completedDate: nil, history: [today: 40])
        settings.settleQuranPlan(totalCompleted: 350, totalAyahs: 6_236)
        let plan = settings.quranPlan
        XCTAssertEqual(plan?.dayKey, today)
        XCTAssertEqual(plan?.dayStartCompleted, 310, "today already holds 40 of the 350")
        XCTAssertEqual(plan?.history?[tomorrow], 10, "the day left keeps what was read in it")
        XCTAssertNil(plan?.history?[today], "today is counted from the plan's own day again")
    }

    func testReadingTodaysAmountDoesNotMoveTheFinish() {
        XCTAssertEqual(days(104, remaining: 6_236, doneToday: 0), 59)
        XCTAssertEqual(days(104, remaining: 6_186, doneToday: 50), 59)
        XCTAssertEqual(days(104, remaining: 6_132, doneToday: 104), 59)
        XCTAssertEqual(days(104, remaining: 5_736, doneToday: 500), 56, "what is read ahead brings it nearer")
        XCTAssertEqual(days(104, remaining: 100, doneToday: 104), 1, "tomorrow, when today's is already done")
        XCTAssertEqual(days(104, remaining: 100, doneToday: 0), 0)
        XCTAssertNil(days(104, remaining: 0, doneToday: 104))
    }

    // MARK: Reminders

    private let calendar = Calendar.current

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    /// When the reading and streak reminders would go off, as "26 20:00".
    private func reminders(now: Date, dayEnds: Date?, read: Bool, freezeUsed: Bool = true) -> [String] {
        var config = ExtraReminderConfig()
        (config.duaEnabled, config.lastReadEnabled, config.streakEnabled) = (false, true, true)
        (config.lastReadMinutes, config.streakMinutes) = (20 * 60, 21 * 60)
        let inputs = ExtraRemindersStore.BuildInputs(
            custom: [], config: config, lastRead: (2, 255, "Al-Baqarah"), readToday: read, hadithLastRead: nil, hadithReadToday: false,
            streak: ActivityLog.Streak(current: 5, longest: 5, freezeUsed: freezeUsed, activeToday: read),
            corpus: [], surahNames: [:], dayKey: "", now: now, dayEnds: dayEnds)
        return ExtraRemindersStore.buildRequests(inputs).compactMap { request in
            guard let parts = (request.trigger as? UNCalendarNotificationTrigger)?.dateComponents,
                  let day = parts.day, let hour = parts.hour else { return nil }
            return "\(day) \(hour):00"
        }
    }

    func testReadingAfterMidnightLeavesTheEveningsReminders() {
        // Half past twelve on the 26th, still the 25th until Fajr: the 26th's evening has nothing read on it yet.
        let late = reminders(now: at(26, 0, 30), dayEnds: at(26, 5, 30), read: true)
        XCTAssertEqual(late.filter { $0.hasSuffix("20:00") }.first, "26 20:00")
        XCTAssertEqual(late.filter { $0.hasSuffix("21:00") }, ["26 21:00"], "the one evening the streak is still alive on")

        // The same reading an hour earlier asks for the same evenings.
        let evening = reminders(now: at(25, 23, 30), dayEnds: at(26, 5, 30), read: true)
        XCTAssertEqual(evening.filter { $0.hasSuffix("21:00") }, ["26 21:00"])
        XCTAssertEqual(evening.filter { $0.hasSuffix("20:00") }.first, "26 20:00")
    }

    func testTheStreakIsAskedForOnlyWhileItLives() {
        let morning = at(26, 10), midnight: Date? = nil
        XCTAssertEqual(reminders(now: morning, dayEnds: midnight, read: false).filter { $0.hasSuffix("21:00") }, ["26 21:00"])
        XCTAssertEqual(reminders(now: morning, dayEnds: midnight, read: true).filter { $0.hasSuffix("21:00") }, ["27 21:00"])
        XCTAssertEqual(reminders(now: morning, dayEnds: midnight, read: false, freezeUsed: false).filter { $0.hasSuffix("21:00") },
                       ["26 21:00", "27 21:00"])
        XCTAssertEqual(reminders(now: morning, dayEnds: midnight, read: true).filter { $0.hasSuffix("20:00") }.first, "27 20:00",
                       "quiet on an evening already read on")
    }

    // MARK: Time zones

    private func zone(_ id: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: id)!
        return calendar
    }

    func testAPauseKeepsItsFirstDayAcrossTimeZones() {
        let newYork = zone("America/New_York")
        let begun = newYork.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 21, minute: 40))!
        let stamp = Settings.pauseStamp(for: begun, calendar: newYork)
        for id in ["America/New_York", "America/Los_Angeles", "Pacific/Honolulu", "Europe/London", "Asia/Tokyo", "Pacific/Auckland", "Pacific/Kiritimati"] {
            let there = zone(id)
            let start = Settings.pauseStart(fromStamp: stamp, calendar: there)
            XCTAssertEqual(there.dateComponents([.month, .day], from: start), DateComponents(month: 12, day: 10), id)
            XCTAssertEqual(start, there.startOfDay(for: start), id)
        }
    }

    func testAPauseBegunBeforeTheUpdateReadsAsItDid() {
        for id in ["America/New_York", "Pacific/Auckland", "Asia/Kolkata", "Etc/GMT-12"] {
            let there = zone(id)
            let midnight = there.date(from: DateComponents(year: 2026, month: 7, day: 5))!
            XCTAssertEqual(Settings.pauseStart(fromStamp: midnight.timeIntervalSince1970, calendar: there), midnight, id)
        }
    }

    // MARK: Whole percents

    func testAHundredPercentIsAllOfIt() {
        XCTAssertEqual(PrayerTrackerInsights.percent(299.0 / 300), 99)
        XCTAssertEqual(PrayerTrackerInsights.percent(1), 100)
        XCTAssertEqual(PrayerTrackerInsights.percent(0), 0)
        XCTAssertEqual(PrayerTrackerInsights.percent(0.756), 76)
    }
}
