#if os(iOS)
import Foundation

// Iqamah: when the prayer itself starts at the reader's mosque (App Store suggestion, 2026-12-29: "advanced
// notifications settings for Iqamah and counter settings after Adhan").
//
// No number of minutes between the two calls is proven from the Sunnah (Islam Q&A 97009, citing al-Bukhari's
// chapter on it), and a mosque may fix its own times (Islam Q&A 185568). So the app never works an iqamah out: the
// reader copies their mosque's times in, and the minutes below are only where the steppers start.
//
// Jumuah has none here: that prayer follows the khutbah. Neither does a combined or shortened prayer on a journey:
// the times are one mosque's, and the traveler is not at it.

/// The five iqamahs as the reader set them. A value: the rules are tested without the app (IqamahTimesTests).
struct IqamahTimes: Equatable {
    enum Rule: Equatable {
        /// Minutes after the adhan.
        case after(Int)
        /// The same clock time every day, as minutes after midnight.
        case clock(Int)
        /// This prayer has no iqamah here.
        case off
    }

    static let prayers = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]
    static let minutesRange = 1...90
    /// A fixed time further than this from the adhan belongs to another part of the day.
    private static let longestGap: TimeInterval = 4 * 60 * 60

    private(set) var rules: [String: Rule] = [:]

    init() {}

    static func starting(_ prayer: String) -> Rule {
        switch prayer {
        case "Fajr": return .after(20)
        case "Maghrib": return .after(10)
        default: return .after(15)
        }
    }

    subscript(prayer: String) -> Rule {
        get { rules[prayer] ?? Self.starting(prayer) }
        set { rules[prayer] = newValue == Self.starting(prayer) ? nil : newValue }
    }

    // MARK: Stored as one line: "Dhuhr=13:30;Fajr=+25;Isha=off"

    init(stored: String) {
        for part in stored.split(separator: ";") {
            let pair = part.split(separator: "=", maxSplits: 1).map(String.init)
            guard pair.count == 2, Self.prayers.contains(pair[0]), let rule = Self.rule(from: pair[1]) else { continue }
            self[pair[0]] = rule
        }
    }

    var stored: String {
        Self.prayers.compactMap { prayer in
            guard let rule = rules[prayer] else { return nil }
            switch rule {
            case let .after(minutes): return "\(prayer)=+\(minutes)"
            case let .clock(minutes): return "\(prayer)=\(minutes / 60):\(minutes % 60)"
            case .off: return "\(prayer)=off"
            }
        }
        .joined(separator: ";")
    }

    private static func rule(from text: String) -> Rule? {
        if text == "off" { return .off }
        if text.hasPrefix("+") {
            return Int(text.dropFirst()).flatMap { minutesRange.contains($0) ? .after($0) : nil }
        }
        let clock = text.split(separator: ":").compactMap { Int($0) }
        guard clock.count == 2, (0..<24).contains(clock[0]), (0..<60).contains(clock[1]) else { return nil }
        return .clock(clock[0] * 60 + clock[1])
    }

    // MARK: The moment

    /// When the iqamah of `prayer` is, for an adhan at `adhan`. Nil when it has none, or when a fixed time falls
    /// outside this prayer: before its adhan (the season moved past it), or after `next`, the time that follows it.
    func iqamah(of prayer: String, adhan: Date, next: Date?, calendar: Calendar = .current) -> Date? {
        guard Self.prayers.contains(prayer) else { return nil }
        let found: Date?
        switch self[prayer] {
        case .off:
            return nil
        case let .after(minutes):
            found = adhan.addingTimeInterval(TimeInterval(minutes) * 60)
        case let .clock(minutes):
            func onDay(_ day: Date) -> Date? {
                calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
            }
            // An Isha before midnight can have its iqamah after it.
            let sameDay = onDay(adhan)
            found = sameDay.map { $0 > adhan } == true
                ? sameDay
                : calendar.date(byAdding: .day, value: 1, to: adhan).flatMap(onDay)
        }
        guard let found, found > adhan, found.timeIntervalSince(adhan) <= Self.longestGap else { return nil }
        if let next, found >= next { return nil }
        return found
    }

    /// When the reminder for an iqamah is sent: `lead` minutes before it, and never at or before the adhan, whose own
    /// notification is there already. Too little room, and it comes halfway between the two.
    static func reminder(for iqamah: Date, adhan: Date, lead: Int) -> Date {
        guard lead > 0 else { return iqamah }
        let asked = iqamah.addingTimeInterval(-TimeInterval(lead) * 60)
        guard asked <= adhan else { return asked }
        let minutes = (iqamah.timeIntervalSince(adhan) / 120).rounded(.down)
        return adhan.addingTimeInterval(max(1, minutes) * 60)
    }
}

/// What the Adhan tab counts once an adhan has been called.
enum AdhanCounterStyle: String, CaseIterable, Identifiable {
    /// Down to the iqamah: nothing to show until the iqamah times are on.
    case iqamah
    /// Up from the adhan, for its first hour.
    case adhan
    case off

    var id: String { rawValue }

    var title: String {
        switch self {
        case .iqamah: return String(localized: "Until the Iqamah")
        case .adhan: return String(localized: "Since the Adhan")
        case .off: return String(localized: "Off")
        }
    }
}

/// The counter as it stands at one moment. A value, tested with the times.
struct AdhanCounter: Equatable {
    let prayer: String
    let displayName: String
    let adhan: Date
    let iqamah: Date?
    let style: AdhanCounterStyle

    /// How long the count since the adhan stays up.
    static let sinceAdhanLasts: TimeInterval = 60 * 60

    /// When the row goes away.
    var ends: Date {
        style == .iqamah ? (iqamah ?? adhan) : adhan.addingTimeInterval(Self.sinceAdhanLasts)
    }

    /// The counter for `current`, the prayer whose time it is, or nil when there is nothing to count.
    static func at(_ now: Date, current: Prayer?, next: Prayer?, times: IqamahTimes?, style: AdhanCounterStyle,
                   calendar: Calendar = .current) -> AdhanCounter? {
        guard style != .off, let current, Settings.adhanEligiblePrayerNames.contains(current.nameTransliteration) else { return nil }
        // Past midnight the list still names last night's Isha, on today's date.
        var adhan = current.time
        if adhan > now { adhan = calendar.date(byAdding: .day, value: -1, to: adhan) ?? adhan }
        var following = next?.time
        if let time = following, time <= adhan { following = calendar.date(byAdding: .day, value: 1, to: time) }

        let iqamah = times?.iqamah(of: current.nameTransliteration, adhan: adhan, next: following, calendar: calendar)
        if style == .iqamah, iqamah == nil { return nil }
        let counter = AdhanCounter(prayer: current.nameTransliteration, displayName: current.displayName,
                                   adhan: adhan, iqamah: iqamah, style: style)
        return adhan <= now && now < counter.ends ? counter : nil
    }
}

extension Settings {
    /// The iqamah times in force: nil while they are off, and on a journey.
    var iqamahTimesInForce: IqamahTimes? {
        iqamahEnabled && !travelingMode ? IqamahTimes(stored: iqamahTimes) : nil
    }

    var adhanCounterStyle: AdhanCounterStyle { AdhanCounterStyle(rawValue: adhanCounter) ?? .iqamah }

    /// The iqamah reminders for one day's list, for the schedule's reminder tiers.
    func makeIqamahRequests(for list: [Prayer], now: Date = Date()) -> [(spec: PendingNotificationSpec, date: Date)] {
        guard iqamahNotification, let times = iqamahTimesInForce else { return [] }
        return list.enumerated().compactMap { index, prayer in
            let name = prayer.nameTransliteration
            let next = list.indices.contains(index + 1) ? list[index + 1].time : nil
            guard let iqamah = times.iqamah(of: name, adhan: prayer.time, next: next) else { return nil }
            let fires = IqamahTimes.reminder(for: iqamah, adhan: prayer.time, lead: iqamahNotificationLead)
            guard fires > now, !areNotificationsPaused(at: fires), !isTrackerExempt(on: prayer.time) else { return nil }

            var comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fires)
            // Pinned to its zone, as every prayer's request is.
            comps.timeZone = Calendar.current.timeZone
            let minutes = Int((iqamah.timeIntervalSince(fires) / 60).rounded())
            let at = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: iqamah)
            // The iqamah's own time is in the name: a time changed since then makes another request.
            let id = "\(Self.iqamahNotificationPrefix)\(name)-\(minutes)-\(at.year ?? 0)-\(at.month ?? 0)-\(at.day ?? 0)-\(at.hour ?? 0)-\(at.minute ?? 0)"
                + Self.notificationContentSignature(self)
            return (PendingNotificationSpec(identifier: id, body: iqamahBody(prayer: prayer.displayName, iqamah: iqamah, minutes: minutes),
                                            soundFile: alertToneSoundFilename(for: alertToneSound), categoryIdentifier: nil,
                                            intendedFireDate: fires, trigger: comps), fires)
        }
    }

    func iqamahBody(prayer: String, iqamah: Date, minutes: Int) -> String {
        let time = formatDate(iqamah)
        switch minutes {
        case ..<1: return String(localized: "It is time for the \(prayer) iqamah (\(time)).")
        case 1: return String(localized: "The \(prayer) iqamah is in 1 minute, at \(time).").localizedDigits
        default: return String(localized: "The \(prayer) iqamah is in \(minutes) minutes, at \(time).").localizedDigits
        }
    }
}
#endif
