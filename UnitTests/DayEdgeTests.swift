import XCTest
@testable import iPhone

/// The edges of a day (a plan's own are `PlannerPortionTests`): a date that goes back, the evening after a reading past midnight, a
/// pause carried into another time zone, and "100%" kept for the whole of it.
@MainActor
final class DayEdgeTests: XCTestCase {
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
