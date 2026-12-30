import XCTest
@testable import iPhone

/// The iqamah times (IqamahTimes.swift): when each one is, when its reminder comes, and what the Adhan tab counts.
final class IqamahTimesTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()

    private func at(_ hour: Int, _ minute: Int, day: Int = 10, month: Int = 6) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    private func prayer(_ name: String, _ time: Date) -> Prayer {
        Prayer(nameArabic: "", nameTransliteration: name, nameEnglish: "", time: time, image: "", rakah: "", sunnahBefore: "", sunnahAfter: "")
    }

    private func iqamah(_ times: IqamahTimes, _ prayer: String, _ adhan: Date, next: Date? = nil) -> Date? {
        times.iqamah(of: prayer, adhan: adhan, next: next, calendar: calendar)
    }

    // MARK: Stored

    func testWhatIsStoredReadsBack() {
        var times = IqamahTimes()
        XCTAssertEqual(times.stored, "", "the starting minutes are not stored")
        times["Fajr"] = .after(25)
        times["Dhuhr"] = .clock(13 * 60 + 5)
        times["Isha"] = .off
        XCTAssertEqual(times.stored, "Fajr=+25;Dhuhr=13:5;Isha=off")
        XCTAssertEqual(IqamahTimes(stored: times.stored), times)
        times["Fajr"] = IqamahTimes.starting("Fajr")
        XCTAssertEqual(times.stored, "Dhuhr=13:5;Isha=off")
    }

    func testABadLineIsIgnored() {
        let times = IqamahTimes(stored: "Fajr=+0;Dhuhr=25:00;Asr=;Jumuah=+5;Maghrib=+7;=;x")
        XCTAssertEqual(times.stored, "Maghrib=+7")
        XCTAssertEqual(times["Fajr"], IqamahTimes.starting("Fajr"))
    }

    // MARK: The moment

    func testMinutesAfterTheAdhan() {
        XCTAssertEqual(iqamah(IqamahTimes(), "Asr", at(16, 58)), at(17, 13))
        XCTAssertNil(iqamah(IqamahTimes(stored: "Asr=off"), "Asr", at(16, 58)))
    }

    func testAFixedTime() {
        let times = IqamahTimes(stored: "Dhuhr=13:30")
        XCTAssertEqual(iqamah(times, "Dhuhr", at(12, 56), next: at(16, 58)), at(13, 30))
        // The season moved the adhan past it: none that day, and not the next day's either.
        XCTAssertNil(iqamah(times, "Dhuhr", at(13, 30), next: at(16, 58)))
        XCTAssertNil(iqamah(times, "Dhuhr", at(13, 41), next: at(16, 58)))
        // A time that is another prayer's.
        XCTAssertNil(iqamah(IqamahTimes(stored: "Dhuhr=17:10"), "Dhuhr", at(12, 56), next: at(16, 58)))
        XCTAssertNil(iqamah(IqamahTimes(stored: "Dhuhr=17:10"), "Dhuhr", at(12, 56)))
    }

    func testAnIshaPastMidnight() {
        XCTAssertEqual(iqamah(IqamahTimes(stored: "Isha=0:10"), "Isha", at(23, 40)), at(0, 10, day: 11))
        XCTAssertEqual(iqamah(IqamahTimes(), "Isha", at(23, 50)), at(0, 5, day: 11))
    }

    func testAFixedTimeKeepsItsClockWhenTheClocksChange() {
        // 8 November 2026: the clocks go back at 2 AM.
        let times = IqamahTimes(stored: "Fajr=6:0")
        XCTAssertEqual(iqamah(times, "Fajr", at(5, 10, day: 8, month: 11)), at(6, 0, day: 8, month: 11))
    }

    func testJumuahAndAJourneysPrayersHaveNone() {
        for name in ["Jumuah", "Dhuhr/Asr", "Maghrib/Isha", "Shurooq", "Duhaa"] {
            XCTAssertNil(iqamah(IqamahTimes(), name, at(13, 0)), name)
        }
    }

    // MARK: The reminder

    func testTheReminderNeverComesBeforeTheAdhan() {
        let adhan = at(20, 0)
        XCTAssertEqual(IqamahTimes.reminder(for: at(20, 30), adhan: adhan, lead: 10), at(20, 20))
        XCTAssertEqual(IqamahTimes.reminder(for: at(20, 30), adhan: adhan, lead: 0), at(20, 30))
        XCTAssertEqual(IqamahTimes.reminder(for: at(20, 10), adhan: adhan, lead: 10), at(20, 5), "halfway")
        XCTAssertEqual(IqamahTimes.reminder(for: at(20, 5), adhan: adhan, lead: 30), at(20, 2))
        for gap in 1...40 {
            for lead in [0, 5, 10, 15, 20, 30] {
                let iqamah = adhan.addingTimeInterval(TimeInterval(gap * 60))
                let reminder = IqamahTimes.reminder(for: iqamah, adhan: adhan, lead: lead)
                XCTAssertGreaterThan(reminder, adhan, "\(gap) \(lead)")
                XCTAssertLessThanOrEqual(reminder, iqamah, "\(gap) \(lead)")
            }
        }
    }

    // MARK: The counter

    private func counter(_ now: Date, _ current: Prayer, next: Prayer?, times: IqamahTimes? = IqamahTimes(),
                         style: AdhanCounterStyle = .iqamah) -> AdhanCounter? {
        AdhanCounter.at(now, current: current, next: next, times: times, style: style, calendar: calendar)
    }

    func testTheCountToTheIqamahLastsUntilIt() {
        let asr = prayer("Asr", at(16, 58)), maghrib = prayer("Maghrib", at(20, 26))
        XCTAssertEqual(counter(at(16, 58), asr, next: maghrib)?.ends, at(17, 13))
        XCTAssertNotNil(counter(at(17, 12), asr, next: maghrib))
        XCTAssertNil(counter(at(17, 13), asr, next: maghrib))
        XCTAssertNil(counter(at(17, 0), asr, next: maghrib, times: nil), "iqamah times are off")
        XCTAssertNil(counter(at(17, 0), asr, next: maghrib, style: .off))
    }

    func testTheCountSinceTheAdhanLastsAnHour() {
        let asr = prayer("Asr", at(16, 58)), maghrib = prayer("Maghrib", at(20, 26))
        let counted = counter(at(17, 40), asr, next: maghrib, times: nil, style: .adhan)
        XCTAssertEqual(counted?.adhan, at(16, 58))
        XCTAssertNil(counted?.iqamah)
        XCTAssertNil(counter(at(17, 58), asr, next: maghrib, times: nil, style: .adhan))
        XCTAssertNotNil(counter(at(13, 10), prayer("Jumuah", at(12, 56)), next: asr, times: nil, style: .adhan))
        XCTAssertNil(counter(at(6, 0), prayer("Shurooq", at(5, 40)), next: asr, times: nil, style: .adhan))
    }

    func testPastMidnightTheIshaIsLastNights() {
        // The list of the new day names Isha at 11:50 tonight, and Fajr this morning.
        let isha = prayer("Isha", at(23, 50, day: 11)), fajr = prayer("Fajr", at(3, 40, day: 11))
        let counted = counter(at(0, 1, day: 11), isha, next: fajr)
        XCTAssertEqual(counted?.adhan, at(23, 50))
        XCTAssertEqual(counted?.iqamah, at(0, 5, day: 11))
    }

    // MARK: The requests

    func testTheRequestsOfADay() throws {
        let settings = Settings.shared
        let kept = (settings.iqamahEnabled, settings.iqamahTimes, settings.iqamahNotification, settings.iqamahNotificationLead, settings.travelingMode)
        defer {
            settings.iqamahEnabled = kept.0
            settings.iqamahTimes = kept.1
            settings.iqamahNotification = kept.2
            settings.iqamahNotificationLead = kept.3
            settings.travelingMode = kept.4
        }
        try XCTSkipIf(settings.areNotificationsPaused(at: Date().addingTimeInterval(86_400)))
        settings.iqamahEnabled = true
        settings.iqamahTimes = "Isha=off"
        settings.iqamahNotification = true
        settings.iqamahNotificationLead = 10
        settings.travelingMode = false

        let start = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date().addingTimeInterval(2 * 86_400))!
        let list = zip(["Fajr", "Shurooq", "Dhuhr", "Asr", "Maghrib", "Isha"], 0...).map {
            prayer($0.0, start.addingTimeInterval(TimeInterval($0.1) * 3_600))
        }
        let requests = settings.makeIqamahRequests(for: list)
        XCTAssertEqual(requests.map(\.date), [
            list[0].time.addingTimeInterval(10 * 60), list[2].time.addingTimeInterval(5 * 60),
            list[3].time.addingTimeInterval(5 * 60), list[4].time.addingTimeInterval(5 * 60),
        ])
        XCTAssertTrue(requests.allSatisfy { $0.spec.identifier.hasPrefix(Settings.iqamahNotificationPrefix) })
        XCTAssertEqual(Set(requests.map(\.spec.identifier)).count, requests.count)
        XCTAssertTrue(requests[0].spec.body.contains("10"))
        XCTAssertNil(Settings.tappedPrayerNotification(from: Settings.buildNotificationRequest(from: requests[0].spec), deliveredAt: Date()),
                     "an iqamah reminder asks nothing")

        // One changed time makes another request, so the old one is pruned.
        settings.iqamahTimes = "Isha=off;Fajr=+30"
        let changed = settings.makeIqamahRequests(for: list)
        XCTAssertNotEqual(changed[0].spec.identifier, requests[0].spec.identifier)

        settings.travelingMode = true
        XCTAssertTrue(settings.makeIqamahRequests(for: list).isEmpty)
        settings.travelingMode = false
        settings.iqamahNotification = false
        XCTAssertTrue(settings.makeIqamahRequests(for: list).isEmpty)
    }
}
