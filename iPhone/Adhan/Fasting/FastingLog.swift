#if os(iOS)
import Foundation

// The Fasting Tracker's rules and its record (App Store suggestion, 2025-06-30: "fasting tracker
// (obligatory and sunnah fasting like ayyamul bidh)"). Nothing here draws; FastingViews.swift does.
//
// Which day carries which fast, each read on its page before it was written (IslamQA, 2026-12-29), and every
// hadith number checked in the app's own collections, whose numbers these are:
// - 21979: the voluntary fasts. Mondays and Thursdays (an-Nasai 2320, 2358), the white days (an-Nasai
//   2424), Ashura (al-Bukhari 2006), Arafah and Monday (Muslim 1162), Muharram (Muslim 1163).
// - 69781: three days of each month; the 13th, 14th and 15th are the best of them (at-Tirmidhi 761).
// - 40389, 41901: the six of Shawwal (Muslim 1164) earn their reward only after the days owed from
//   Ramadan are made up. Other voluntary fasts may be kept while days are owed, if time is left.
// - 13726: after the 15th of Sha'ban no voluntary fast is begun, but someone who usually fasts those days, a
//   Monday or a Thursday, keeps to them, to the last day (al-Bukhari 1914, Muslim 1082).
// - 49884, 26860: a day owed may be made up in all of Sha'ban, the last days before Ramadan included.
// - 41901, 128256: a make-up fast kept on Arafah or Ashura is hoped to earn that day's reward too.
// - 98334: Arafah for whoever is not on Hajj, and the first nine days of Dhul-Hijjah.
// - 42106, 32469, 21049: no fast of any kind, a make-up included, on the two Eids (al-Bukhari 1990) or
//   on the 11th, 12th and 13th of Dhul-Hijjah (Muslim 1141); the pilgrim with no animal is excepted (1997).
// - 107124, 20049: Friday is not singled out (al-Bukhari 1985, Muslim 1144), unless it is a day someone
//   usually fasts, Arafah, Ashura or a day being made up.
// - 26865: days owed are made up before the next Ramadan (al-Bukhari 1950, Muslim 1146).
// - 112102: fasts missed in menstruation are made up, prayers are not (al-Bukhari 321, Muslim 335).

/// What a day's fast was. Kept as an entry even when cleared (`none`): a Merge restore takes the newer
/// entry of each day, and a day that had simply been deleted would come back from the other device.
enum FastMark: String, Codable {
    /// Ramadan's own fast on a day of Ramadan, a voluntary one on any other.
    case fasted
    /// A day of Ramadan made up on another day.
    case makeUp
    /// A day of Ramadan not fasted: owed.
    case missed
    case none

    var isFast: Bool { self == .fasted || self == .makeUp }
}

struct FastEntry: Codable, Equatable {
    var mark: FastMark
    /// Seconds since 1970: when it was marked. The merge's stamp.
    var at: Double

    init(mark: FastMark, at: Double) {
        self.mark = mark
        self.at = at
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // A mark a newer build added reads as none here, rather than losing the whole log.
        mark = FastMark(rawValue: try container.decodeIfPresent(String.self, forKey: .mark) ?? "") ?? .none
        at = try container.decodeIfPresent(Double.self, forKey: .at) ?? 0
    }
}

/// The days of Ramadan someone owed before they began tracking here.
struct FastsOwed: Codable, Equatable {
    var count: Int
    var setAt: Double
}

// MARK: - The days

/// One civil day as fasting sees it. A fast runs from Fajr to Maghrib, inside one civil day, so the day
/// carries the Hijri date of its daylight; the calendar's turn at Maghrib plays no part.
struct FastingDay: Equatable, Identifiable {
    enum Occasion: String, CaseIterable {
        case ramadan
        case eidFitr, eidAdha, tashreeq
        case arafah, ashura, tasua, dhulHijjah
        case whiteDay, shawwal, monday, thursday

        var isForbidden: Bool { self == .eidFitr || self == .eidAdha || self == .tashreeq }
    }

    /// "yyyy-MM-dd", the prayer tracker's own keys.
    let key: String
    /// Noon of the day, so no clock change moves it to another.
    let date: Date
    let hijriYear: Int
    let hijriMonth: Int
    let hijriDay: Int
    /// 1 is Sunday, as `Calendar` counts.
    let weekday: Int
    /// The heaviest first. A forbidden day carries nothing else: the 13th of Dhul-Hijjah is no white day.
    let occasions: [Occasion]

    var id: String { key }
    var isRamadan: Bool { occasions.first == .ramadan }
    var isForbidden: Bool { occasions.first?.isForbidden ?? false }
    /// Past the middle of Sha'ban, where a voluntary fast is only for someone who usually fasts that day.
    var isLateShaban: Bool { hijriMonth == 8 && hijriDay > 15 }
    /// A day a voluntary fast is recommended on, to anyone. Shawwal alone is not one: any six of its days do.
    var isRecommended: Bool { !isRamadan && !isForbidden && !isLateShaban && occasions.contains { $0 != .shawwal } }
    /// A Friday with nothing else to fast it for.
    var isFridayAlone: Bool { weekday == 6 && !isRamadan && !isForbidden && !isRecommended && !isLateShaban }
}

/// Civil days read through the Hijri calendar, moved by the reader's own adjustment. A value: the
/// calendars come from the caller, so the tests pin them.
struct FastingCalendar {
    let hijri: Calendar
    let offset: Int
    let civil: Calendar

    init(hijri: Calendar, offset: Int, civil: Calendar = Self.gregorian) {
        self.hijri = hijri
        self.offset = offset
        self.civil = civil
    }

    static let gregorian: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale.current
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    private func noon(_ date: Date) -> Date {
        civil.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
    }

    func key(for date: Date) -> String {
        let parts = civil.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    func date(forKey key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = civil.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) else { return nil }
        return date
    }

    func day(for date: Date) -> FastingDay {
        let noon = noon(date)
        let shifted = hijri.date(byAdding: .day, value: offset, to: noon) ?? noon
        let parts = hijri.dateComponents([.year, .month, .day], from: shifted)
        let year = parts.year ?? 1, month = parts.month ?? 1, day = parts.day ?? 1
        let weekday = civil.component(.weekday, from: noon)
        return FastingDay(key: key(for: noon), date: noon, hijriYear: year, hijriMonth: month, hijriDay: day,
                          weekday: weekday, occasions: Self.occasions(month: month, day: day, weekday: weekday))
    }

    func day(_ days: Int, after date: Date) -> FastingDay {
        day(for: civil.date(byAdding: .day, value: days, to: noon(date)) ?? date)
    }

    static func occasions(month: Int, day: Int, weekday: Int) -> [FastingDay.Occasion] {
        if month == 9 { return [.ramadan] }
        if month == 10, day == 1 { return [.eidFitr] }
        if month == 12, day == 10 { return [.eidAdha] }
        if month == 12, (11...13).contains(day) { return [.tashreeq] }

        var found: [FastingDay.Occasion] = []
        if month == 12, day == 9 { found.append(.arafah) }
        if month == 12, day < 9 { found.append(.dhulHijjah) }
        if month == 1, day == 10 { found.append(.ashura) }
        if month == 1, day == 9 { found.append(.tasua) }
        if (13...15).contains(day) { found.append(.whiteDay) }
        if weekday == 2 { found.append(.monday) }
        if weekday == 5 { found.append(.thursday) }
        if month == 10 { found.append(.shawwal) }
        return found
    }

    /// The civil days of one Hijri month as the reader's calendar has it.
    func days(ofHijriYear year: Int, month: Int) -> [FastingDay] {
        guard let first = hijri.date(from: DateComponents(year: year, month: month, day: 1, hour: 12)),
              let length = hijri.range(of: .day, in: .month, for: first)?.count,
              let start = hijri.date(byAdding: .day, value: -offset, to: first) else { return [] }
        return (0..<length).map { day($0, after: start) }
    }

    /// The Hijri month `delta` months from this one.
    static func month(_ delta: Int, from year: Int, _ month: Int) -> (year: Int, month: Int) {
        let index = year * 12 + (month - 1) + delta
        return (index / 12, index % 12 + 1)
    }

    /// The first day of the next Ramadan after `date`; while Ramadan is on, next year's.
    func nextRamadan(after date: Date) -> Date? {
        let today = day(for: date)
        let year = today.hijriMonth >= 9 ? today.hijriYear + 1 : today.hijriYear
        return days(ofHijriYear: year, month: 9).first?.date
    }

    func daysBetween(_ from: Date, _ to: Date) -> Int {
        civil.dateComponents([.day], from: civil.startOfDay(for: from), to: civil.startOfDay(for: to)).day ?? 0
    }
}

// MARK: - What is coming

/// A recommended fast ahead, the white days as one: a row of COMING UP, and what a reminder is about.
struct FastingAhead: Equatable, Identifiable {
    let occasion: FastingDay.Occasion
    let days: [FastingDay]
    var id: String { occasion.rawValue + (days.first?.key ?? "") }
    var first: FastingDay { days[0] }
}

extension FastingCalendar {
    /// The recommended fasts in the `within` days after `date`, soonest first, each day under its
    /// heaviest reason. The eight days before Arafah are one row and so are the white days.
    func ahead(after date: Date, within: Int) -> [FastingAhead] {
        var rows: [FastingAhead] = []
        for step in 1...max(1, within) {
            let day = day(step, after: date)
            guard day.isRecommended, let occasion = day.occasions.first else { continue }
            if occasion == .whiteDay || occasion == .dhulHijjah,
               let index = rows.lastIndex(where: { $0.occasion == occasion && $0.first.hijriMonth == day.hijriMonth
                   && $0.first.hijriYear == day.hijriYear }) {
                rows[index] = FastingAhead(occasion: occasion, days: rows[index].days + [day])
            } else {
                rows.append(FastingAhead(occasion: occasion, days: [day]))
            }
        }
        return rows
    }

    /// The page's list: the next of each, the week's two days as one, so a month of Mondays and Thursdays never
    /// hides Arafah.
    func comingUp(after date: Date, within: Int = 60) -> [FastingAhead] {
        var seen: Set<FastingDay.Occasion> = []
        return ahead(after: date, within: within).filter { row in
            seen.insert(row.occasion == .thursday ? .monday : row.occasion).inserted
        }
    }
}

// MARK: - The record

/// The log and what was owed before it, and everything read from them.
struct FastingRecord: Equatable {
    var entries: [String: FastEntry] = [:]
    var owedBefore = 0

    func mark(_ key: String) -> FastMark { entries[key]?.mark ?? .none }

    var isEmpty: Bool { owedBefore == 0 && !entries.values.contains { $0.mark != .none } }

    private func count(_ mark: FastMark) -> Int { entries.values.reduce(0) { $0 + ($1.mark == mark ? 1 : 0) } }

    /// Days of Ramadan owed in all: from before the log, and marked in it.
    var owed: Int { owedBefore + count(.missed) }
    var madeUp: Int { count(.makeUp) }
    /// What is left. Never below zero: making up more than was owed is not a debt the other way.
    var toMakeUp: Int { max(0, owed - madeUp) }

    /// The voluntary fasts kept in Shawwal of a Hijri year, the six at most.
    func sixOfShawwal(_ year: Int, in calendar: FastingCalendar) -> Int {
        min(6, calendar.days(ofHijriYear: year, month: 10).filter { !$0.isForbidden && mark($0.key) == .fasted }.count)
    }

    struct Year: Equatable {
        var ramadan = 0
        var voluntary = 0
        var madeUp = 0
        var total: Int { ramadan + voluntary + madeUp }
    }

    /// The fasts of one Hijri year, by kind.
    func year(_ year: Int, in calendar: FastingCalendar) -> Year {
        var result = Year()
        for (key, entry) in entries where entry.mark.isFast {
            guard let date = calendar.date(forKey: key) else { continue }
            let day = calendar.day(for: date)
            guard day.hijriYear == year else { continue }
            if entry.mark == .makeUp {
                result.madeUp += 1
            } else if day.isRamadan {
                result.ramadan += 1
            } else {
                result.voluntary += 1
            }
        }
        return result
    }

    /// Days of Ramadan the Prayer Tracker has as exempt (menses, postpartum) and nothing is marked on: fasts
    /// that are made up, unlike the prayers of those days (al-Bukhari 321, Muslim 335).
    func unansweredExempt(_ exemptKeys: Set<String>, in calendar: FastingCalendar) -> [String] {
        exemptKeys.filter { key in
            // One cleared by hand was answered: only a day never marked is asked about.
            entries[key] == nil && (calendar.date(forKey: key).map { calendar.day(for: $0).isRamadan } ?? false)
        }
        .sorted()
    }

    /// The days of a month of Ramadan, up to today, that nothing was said about.
    func unanswered(_ days: [FastingDay], until today: FastingDay) -> [FastingDay] {
        days.filter { $0.isRamadan && $0.key <= today.key && mark($0.key) == .none }
    }
}

// MARK: - Storage and actions

extension Settings {
    private static var fastingMemo: (log: Data, owed: Data, record: FastingRecord)?
    private static let fastingEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    /// The record as stored, decoded once per change. A log this build cannot read is kept beside it
    /// before anything is written over it (`UserDataRescue`), like the qada log.
    var fastingRecord: FastingRecord {
        let log = fastingLogData, owed = fastingOwedData
        if Thread.isMainThread, let memo = Self.fastingMemo, memo.log == log, memo.owed == owed { return memo.record }
        let decoder = JSONDecoder()
        let record = FastingRecord(
            entries: UserDataRescue.decode([String: FastEntry].self, from: log, key: "fastingLogData", decoder: decoder) ?? [:],
            owedBefore: max(0, UserDataRescue.decode(FastsOwed.self, from: owed, key: "fastingOwedData", decoder: decoder)?.count ?? 0)
        )
        if Thread.isMainThread { Self.fastingMemo = (log, owed, record) }
        return record
    }

    /// Cheap: whether anything was ever recorded, without decoding it.
    var hasFastingRecord: Bool { !fastingLogData.isEmpty || !fastingOwedData.isEmpty }

    var fastingCalendar: FastingCalendar { FastingCalendar(hijri: hijriCalendar, offset: hijriOffset) }

    func setFast(_ mark: FastMark, onKeys keys: [String], now: Date = Date()) {
        guard !keys.isEmpty else { return }
        var entries = fastingRecord.entries
        for key in keys { entries[key] = FastEntry(mark: mark, at: now.timeIntervalSince1970) }
        if let data = try? Self.fastingEncoder.encode(entries) { fastingLogData = data }
    }

    func setFast(_ mark: FastMark, on day: FastingDay, now: Date = Date()) {
        // No fast is recorded on a day none is valid on.
        guard !(day.isForbidden && mark.isFast) else { return }
        setFast(mark, onKeys: [day.key], now: now)
    }

    /// The Prayer Tracker's exempt days, a pause still on included, up to today.
    func fastingExemptKeys(now: Date = Date()) -> Set<String> {
        let snapshot = trackerSnapshot()
        guard let start = snapshot.activePauseStartKey else { return snapshot.exemptDays }
        let calendar = fastingCalendar
        guard var day = calendar.date(forKey: start) else { return snapshot.exemptDays }
        var keys = snapshot.exemptDays
        let today = calendar.key(for: now)
        while calendar.key(for: day) <= today, keys.count < 4_000 {
            keys.insert(calendar.key(for: day))
            guard let next = calendar.civil.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return keys
    }

    func setFastsOwedBefore(_ count: Int, now: Date = Date()) {
        let owed = FastsOwed(count: max(0, count), setAt: now.timeIntervalSince1970)
        if let data = try? Self.fastingEncoder.encode(owed) { fastingOwedData = data }
    }

    func resetFasting() {
        fastingLogData = Data()
        fastingOwedData = Data()
    }
}
#endif
