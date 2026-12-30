#if os(iOS)
import Foundation

// Fasting Reminders: what each one says and which day it is for (`FastingReminderPlan`, a value, tested), and
// the requests made of it. They join the Islamic dates' reminders in the schedule (`scheduleNotifications`),
// in the same tier and inside the same two weeks, and like them land at 6 PM the evening before, while there
// is still time to intend the fast, or half an hour before Fajr of the day itself.
//
// Ashura, the day before it, Arafah and Ramadan are the Islamic calendar's own reminders; a day one of those
// is sent for gets none from here.

struct FastingReminderPlan: Equatable {
    enum Kind: String { case weekly, whiteDays, shawwal, makeUp }

    struct Options: Equatable {
        var weekly = false
        var whiteDays = false
        var shawwal = false
        var makeUp = false
        /// The Islamic calendar's reminders are on: Ashura, Tasu'a and Arafah are theirs to announce.
        var calendarReminds = true

        var isOff: Bool { !weekly && !whiteDays && !shawwal && !makeUp }
    }

    struct Item: Equatable {
        let kind: Kind
        let day: FastingDay
        /// The white days the reminder opens (two of them in Dhul-Hijjah, whose 13th is not fasted).
        var hijriDays: [Int] = []
        /// How many of the six are fasted, or how many days are left to make up.
        var count = 0
        /// Days of Ramadan still owed, on a reminder about Shawwal.
        var owed = 0
        /// Days from this one to the first of Ramadan.
        var untilRamadan = 0
    }

    /// The days of Shawwal its six are mentioned on: the day after Eid, then once a week while days are left
    /// to fit them in. A reminder every evening of the month would be put off by the first week.
    static let shawwalDays: Set<Int> = [2, 9, 16, 23]
    /// The days of Sha'ban that say what is still owed, a month and then two weeks before Ramadan.
    static let makeUpDays: Set<Int> = [1, 15]

    /// At most one a day, the heaviest: the days owed, then Shawwal's six, the white days, the week's two.
    static func items(for days: [FastingDay], record: FastingRecord, options: Options,
                      calendar: FastingCalendar) -> [Item] {
        guard !options.isOff else { return [] }
        return days.compactMap { day in
            if options.makeUp, day.hijriMonth == 8, makeUpDays.contains(day.hijriDay), record.toMakeUp > 0,
               let ramadan = calendar.nextRamadan(after: day.date) {
                return Item(kind: .makeUp, day: day, count: record.toMakeUp,
                            untilRamadan: calendar.daysBetween(day.date, ramadan))
            }
            guard !day.isRamadan, !day.isForbidden else { return nil }
            if options.shawwal, day.hijriMonth == 10, shawwalDays.contains(day.hijriDay) {
                let done = record.sixOfShawwal(day.hijriYear, in: calendar)
                if done < 6 { return Item(kind: .shawwal, day: day, count: done, owed: record.toMakeUp) }
            }
            if options.calendarReminds, [.arafah, .ashura, .tasua].contains(day.occasions.first) { return nil }
            if options.whiteDays, day.occasions.contains(.whiteDay) {
                // Said once, on the first of them.
                let first = day.hijriMonth == 12 ? 14 : 13
                if day.hijriDay == first {
                    return Item(kind: .whiteDays, day: day, hijriDays: Array(first...15))
                }
            }
            if options.weekly, day.occasions.contains(.monday) || day.occasions.contains(.thursday) {
                return Item(kind: .weekly, day: day)
            }
            return nil
        }
    }

    /// What the notification says. `today`: it is sent on the day itself, before Fajr.
    static func body(_ item: Item, today: Bool) -> String {
        let text: String
        switch item.kind {
        case .weekly:
            let name = FastingNames.weekday(item.day.weekday)
            text = today
                ? String(localized: "Today is \(name). The Prophet ﷺ was keen to fast on Mondays and Thursdays.")
                : String(localized: "Tomorrow is \(name). The Prophet ﷺ was keen to fast on Mondays and Thursdays.")
        case .whiteDays:
            let month = FastingNames.month(item.day.hijriMonth)
            let days = ListFormatter.localizedString(byJoining: item.hijriDays.map(String.init))
            text = today
                ? String(localized: "The white days begin today: \(days) \(month). Fasting three days of each month is like fasting for a lifetime.")
                : String(localized: "The white days begin tomorrow: \(days) \(month). Fasting three days of each month is like fasting for a lifetime.")
        case .shawwal where item.owed > 0:
            text = item.owed == 1
                ? String(localized: "It is Shawwal. Make up the day you owe from Ramadan first, then fast its six days.")
                : String(localized: "It is Shawwal. Make up the \(item.owed) days you owe from Ramadan first, then fast its six days.")
        case .shawwal:
            text = item.count == 0
                ? String(localized: "It is Shawwal. Whoever fasts Ramadan and follows it with six days of Shawwal, it is as if he fasted for a lifetime.")
                : String(localized: "It is Shawwal: \(item.count) of its six days fasted so far.")
        case .makeUp:
            text = item.count == 1
                ? String(localized: "One day of Ramadan is left to make up. The next Ramadan is about \(item.untilRamadan) days away.")
                : String(localized: "\(item.count) days of Ramadan are left to make up. The next Ramadan is about \(item.untilRamadan) days away.")
        }
        return text.localizedDigits
    }
}

extension Settings {
    var fastingReminderOptions: FastingReminderPlan.Options {
        .init(weekly: fastingRemindWeekly, whiteDays: fastingRemindWhiteDays, shawwal: fastingRemindShawwal,
              makeUp: fastingRemindMakeUp, calendarReminds: dateNotifications)
    }

    /// Every fasting reminder inside the adhan horizon, for the schedule's third tier.
    func makeFastingReminderRequests(now: Date = Date(), horizonDays: Int) -> [(spec: PendingNotificationSpec, date: Date)] {
        let options = fastingReminderOptions
        guard !options.isOff else { return [] }
        let calendar = fastingCalendar
        let beforeFajr = fastingRemindBeforeFajr
        let days = ((beforeFajr ? 0 : 1)...max(1, horizonDays)).map { calendar.day($0, after: now) }

        return FastingReminderPlan.items(for: days, record: fastingRecord, options: options, calendar: calendar).compactMap { item in
            let civil = calendar.civil
            let fireDate: Date?
            if beforeFajr {
                // Found by name, as the Islamic dates do; 5 AM where there are no times yet.
                let fajr = getPrayerTimes(for: civil.startOfDay(for: item.day.date), fullPrayers: true)?
                    .first { $0.nameTransliteration == "Fajr" }?.time
                fireDate = fajr.flatMap { civil.date(byAdding: .minute, value: -30, to: $0) }
                    ?? civil.date(bySettingHour: 5, minute: 0, second: 0, of: item.day.date)
            } else {
                fireDate = civil.date(byAdding: .day, value: -1, to: item.day.date)
                    .flatMap { civil.date(bySettingHour: 18, minute: 0, second: 0, of: $0) }
            }
            guard let fireDate, fireDate > now else { return nil }
            var comps = civil.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            // Zone and calendar pinned, as on every event request (`makeEventNotificationRequest`).
            comps.timeZone = civil.timeZone
            comps.calendar = civil
            // Under "Event-", so the owned-prefix prune clears it. The counts are part of the name: a fast marked
            // since then makes another request, not a stale one kept under the same name.
            let id = "Event-Fast-\(item.kind.rawValue)-\(item.count)-\(item.owed)-\(item.day.key)"
            return (PendingNotificationSpec(identifier: id, body: FastingReminderPlan.body(item, today: beforeFajr),
                                            soundFile: nil, categoryIdentifier: nil, intendedFireDate: fireDate, trigger: comps),
                    fireDate)
        }
    }
}

/// The names the tracker and its reminders share.
enum FastingNames {
    static func weekday(_ number: Int) -> String {
        let symbols = FastingCalendar.gregorian.weekdaySymbols
        return symbols.indices.contains(number - 1) ? symbols[number - 1] : ""
    }

    static func month(_ number: Int) -> String {
        hijriMonths.first { $0.number == number }?.english.localizedDisplay ?? ""
    }

    static func occasion(_ occasion: FastingDay.Occasion) -> String {
        switch occasion {
        case .ramadan: return String(localized: "Ramadan")
        case .eidFitr: return String(localized: "Eid Al-Fitr")
        case .eidAdha: return String(localized: "Eid Al-Adha")
        case .tashreeq: return String(localized: "Days of Tashreeq")
        case .arafah: return String(localized: "Day of Arafah")
        case .ashura: return String(localized: "Day of Ashura")
        case .tasua: return String(localized: "Day Before Ashura")
        case .dhulHijjah: return String(localized: "First Days of Dhul-Hijjah")
        case .whiteDay: return String(localized: "White Days")
        case .shawwal: return String(localized: "Six Days of Shawwal")
        case .monday: return weekday(2)
        case .thursday: return weekday(5)
        }
    }
}
#endif
