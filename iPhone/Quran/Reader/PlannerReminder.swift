#if os(iOS)
import SwiftUI
import UserNotifications

/// The planner's daily reminder: what to read today, by name and page.
///
/// Abu, 2026-12-29: "I want it to remind me every day read these surahs or read these surahs (x-y pages)". A single
/// repeating notification cannot do that: its words are fixed when it is scheduled, so it said the amount of the last
/// day the planner was opened. There is one for each weekday instead, each with that day's own words, worked out as if
/// nothing more had been marked by then. That is right on a day the app was not opened before it, and every change
/// (an ayah read, a tick, a new day) writes the seven again. Today's leaves once today is done.
enum QuranPlannerReminder {
    /// The planner's Daily Reminder switch, and its time as minutes past midnight.
    static let enabledKey = "quranPlannerReminderEnabled"
    static let minutesKey = "quranPlannerReminderMinutes"
    static let defaultMinutes = 12 * 60
    /// What it was until 2027, and still is for a reminder turned on then whose time was never chosen.
    private static let oldDefaultMinutes = 18 * 60

    static let category = "QURAN_PLANNER"
    static let doneAction = "QURAN_PLANNER_DONE"
    static let laterAction = "QURAN_PLANNER_LATER"

    /// The seven, then the one asked for again in an hour. The first is also the whole name of the single daily
    /// request the app kept before, which goes the next time these are written.
    private static let prefix = "quran-planner-daily"
    private static let laterIdentifier = "quran-planner-later"
    private static func identifier(_ weekday: Int) -> String { "\(prefix)-\(weekday)" }
    private static var identifiers: [String] { [prefix, laterIdentifier] + (1...7).map(identifier) }

    static func owns(_ identifier: String) -> Bool { identifier.hasPrefix(prefix) || identifier == laterIdentifier }

    /// A reminder that is on always has its time saved, since `turnOn`. One without is from before noon became the time
    /// it starts on, here or in a backup that was brought back: it stays at the hour it has been ringing at.
    static func keepOldTime(in defaults: UserDefaults = .standard) {
        guard defaults.bool(forKey: enabledKey), defaults.object(forKey: minutesKey) == nil else { return }
        defaults.set(oldDefaultMinutes, forKey: minutesKey)
    }

    /// On, at this time or the one it had. The time is saved with the switch (`keepOldTime`).
    @MainActor
    static func turnOn(minutes: Int? = nil) {
        UserDefaults.standard.set(minutes ?? Self.minutes, forKey: minutesKey)
        UserDefaults.standard.set(true, forKey: enabledKey)
        refresh()
    }

    /// Minutes past midnight as the `Date` a time picker holds. By the hour and minute on the clock, not as minutes added
    /// to midnight: on the day the clocks change the picker showed the reminder an hour off its real time (2026-12-25).
    static func clock(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(get: { moment(Calendar.current.startOfDay(for: Date()), min(max(minutes.wrappedValue, 0), 1439)) }, set: { date in
            let time = Calendar.current.dateComponents([.hour, .minute], from: date)
            minutes.wrappedValue = (time.hour ?? defaultMinutes / 60) * 60 + (time.minute ?? 0)
        })
    }

    // MARK: What it says

    /// One weekday's notification.
    struct Message: Codable, Equatable {
        var weekday: Int
        var title: String
        var body: String
        /// The ayahs it names, as `AyahRuns`, for "Mark as Done".
        var khatm: [Int] = []
        var revision: [Int] = []
    }

    /// The next one to come, for the planner's page to show.
    struct Next: Equatable {
        let date: Date
        let message: Message
    }

    private static func moment(_ day: Date, _ minutes: Int) -> Date {
        // By the hour and minute on the clock, not as minutes added to midnight: the day the clocks change is not 24
        // hours long.
        Calendar.current.date(bySettingHour: min(max(minutes, 0), 1439) / 60, minute: max(minutes, 0) % 60, second: 0, of: day) ?? day
    }

    /// The seven days' notifications, the soonest first.
    static func upcoming(minutes: Int, quran: [Surah], now: Date = Date()) -> [Next] {
        let calendar = Calendar.current
        return (0..<7).compactMap { offset -> Next? in
            guard var day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { return nil }
            var isToday = offset == 0
            if isToday, moment(day, minutes) <= now, let next = calendar.date(byAdding: .day, value: 7, to: day) {
                day = next
                isToday = false
            }
            func refs(_ kind: PlannerKind) -> [PlannerBook.Ref] {
                isToday ? PlannerToday(kind, quran: quran)?.left ?? [] : kind.forecast(on: day, quran: quran)
            }
            let begun = isToday && PlannerKind.allCases.contains { !(PlannerToday($0, quran: quran)?.done.isEmpty ?? true) }
            guard let message = message(weekday: calendar.component(.weekday, from: day), khatm: refs(.khatm), revision: refs(.revision),
                                        isBegun: begun, quran: quran) else { return nil }
            return Next(date: moment(day, minutes), message: message)
        }.sorted { $0.date < $1.date }
    }

    static func message(weekday: Int, khatm: [PlannerBook.Ref], revision: [PlannerBook.Ref], isBegun: Bool, quran: [Surah]) -> Message? {
        func what(_ refs: [PlannerBook.Ref]) -> String {
            String(localized: "\(PlannerWords.names(refs, quran: quran)), \(PlannerWords.pages(refs))",
                   comment: "What to read today: the surahs, then the pages")
        }
        var message = Message(weekday: weekday, title: "", body: "",
                              khatm: AyahRuns.runs(of: khatm.map(\.key)), revision: AyahRuns.runs(of: revision.map(\.key)))
        switch (khatm.isEmpty, revision.isEmpty) {
        case (true, true):
            return nil
        case (false, true):
            message.title = String(localized: "Today's Reading")
            message.body = isBegun ? String(localized: "Still to read: \(what(khatm)).") : what(khatm) + "."
        case (true, false):
            message.title = String(localized: "Today's Revision")
            message.body = isBegun ? String(localized: "Still to revise: \(what(revision)).") : what(revision) + "."
        case (false, false):
            message.title = String(localized: "Today's Reading and Revision")
            message.body = String(localized: "Read \(what(khatm)).") + "\n" + String(localized: "Revise \(what(revision)).")
        }
        return message
    }

    // MARK: Scheduling

    /// What was last scheduled, kept so Allow Notifications can bring it back when it comes on again, and so that
    /// nothing is written twice.
    private struct Kept: Codable, Equatable {
        var minutes: Int
        var messages: [Message]
    }
    private static let lastScheduledKey = "quranPlannerReminderLast"
    private static var kept: Kept? {
        UserDefaults.standard.data(forKey: lastScheduledKey).flatMap { try? JSONDecoder().decode(Kept.self, from: $0) }
    }

    static var isOn: Bool { UserDefaults.standard.bool(forKey: enabledKey) }
    static var minutes: Int { UserDefaults.standard.object(forKey: minutesKey) as? Int ?? defaultMinutes }

    /// The notification service answers when it likes, and a slow answer on the main thread froze the app until iOS
    /// closed it (2026-12-25, a crash report). One queue, so two passes land in the order they were made.
    private static let queue = DispatchQueue(label: "quran.planner.reminder", qos: .utility)

    private static var waiting: Task<Void, Never>?

    /// `refresh`, once a run of marks has settled.
    @MainActor
    static func refreshSoon() {
        guard isOn, waiting == nil else { return }
        waiting = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            waiting = nil
            refresh()
        }
    }

    /// Writes the seven from how the plans stand now. `always` writes them even when they say what they said.
    @MainActor
    static func refresh(always: Bool = false) {
        Settings.SunnahReminderBudget.invalidateLiveCount()
        keepOldTime()
        guard isOn else {
            cancel()
            return
        }
        let quran = QuranData.shared.quran
        guard quran.count == 114 else {
            if always, let kept { add(kept, isTodayDone: false) }
            return
        }
        let new = Kept(minutes: minutes, messages: upcoming(minutes: minutes, quran: quran).map(\.message))
        guard always || new != kept else { return }
        if let data = try? JSONEncoder().encode(new) { UserDefaults.standard.set(data, forKey: lastScheduledKey) }
        let running = PlannerKind.allCases.compactMap { PlannerToday($0, quran: quran) }
        add(new, isTodayDone: !running.isEmpty && running.allSatisfy(\.isDone))
    }

    private static func add(_ kept: Kept, isTodayDone: Bool) {
        // Allow Notifications off: the copy waits, nothing is pending.
        guard Settings.shared.notificationsEnabled else { return }
        let requests = kept.messages.map { message -> UNNotificationRequest in
            let content = UNMutableNotificationContent()
            content.title = message.title
            content.body = message.body
            content.sound = .default
            content.categoryIdentifier = category
            content.userInfo = [SunnahReminderStore.targetUserInfoKey: QuranOpenTarget.planner.encoded,
                                PlannerKind.khatm.rawValue: message.khatm, PlannerKind.revision.rawValue: message.revision]
            var components = DateComponents()
            components.hour = kept.minutes / 60
            components.minute = kept.minutes % 60
            components.weekday = message.weekday
            return UNNotificationRequest(identifier: identifier(message.weekday), content: content,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true))
        }
        let today = identifier(Calendar.current.component(.weekday, from: Date()))
        queue.async {
            let center = UNUserNotificationCenter.current(), wanted = Set(requests.map(\.identifier))
            // The one asked for again in an hour stays until the reading is done.
            center.removePendingNotificationRequests(withIdentifiers: identifiers.filter {
                !wanted.contains($0) && ($0 != laterIdentifier || isTodayDone)
            })
            for request in requests { center.add(request) }
            // Nothing left to read, so nothing left on the Lock Screen asking for it.
            if isTodayDone { center.removeDeliveredNotifications(withIdentifiers: [today, laterIdentifier]) }
        }
    }

    /// At launch, and when Allow Notifications comes back on, which had cleared every pending request.
    @MainActor
    static func rearmIfKept() { refresh(always: true) }

    static func cancel() {
        // Only when there is a copy: a defaults write republishes Settings, and this runs at every launch.
        if UserDefaults.standard.object(forKey: lastScheduledKey) != nil {
            UserDefaults.standard.removeObject(forKey: lastScheduledKey)
        }
        queue.async {
            // Asked again for a switch just turned on.
            guard !isOn else { return }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
        }
    }

    // MARK: Its two buttons

    /// "Mark as Done" and "Remind Me in an Hour", held under the notification.
    static var categories: Set<UNNotificationCategory> {
        [UNNotificationCategory(identifier: category, actions: [
            UNNotificationAction(identifier: doneAction, title: String(localized: "Mark as Done"), options: []),
            UNNotificationAction(identifier: laterAction, title: String(localized: "Remind Me in an Hour"), options: []),
        ], intentIdentifiers: [], options: [])]
    }

    /// Marks what the notification named, without opening the app.
    @MainActor
    static func markDone(_ info: [AnyHashable: Any]) async {
        QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        let settings = Settings.shared
        settings.settlePlanner()
        for kind in PlannerKind.allCases where kind.isRunning {
            if let runs = info[kind.rawValue] as? [Int] { kind.mark(AyahRuns.keys(in: runs)) }
        }
        settings.settlePlanner()
        Settings.flushAllPendingWrites()
        refresh()
    }

    static func remindLater(_ content: UNNotificationContent) {
        UNUserNotificationCenter.current().add(UNNotificationRequest(
            identifier: laterIdentifier, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false)))
    }
}
#endif
