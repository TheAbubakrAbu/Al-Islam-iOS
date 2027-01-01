import Foundation
import Combine

// What the reader actually did, day by day: ayahs marked read, surahs played, dhikr counted, hadiths
// opened. One small day-bucketed log feeds the profile's activity card (today's rings, the week,
// the twelve-week grid), the analytics screen, the unified streak, and the streak nudge. Nothing
// here is a second copy of a store: the khatm set, the play counters, the tasbih and the hadith
// last-read remain the truth for their own screens; this only remembers WHEN.
//
// Days are the daily-rollover days (Fajr-anchored by default), so a 4 AM tahajjud session lands
// in the night it belongs to. Modelled on Tilawa's activity store (Jamil Hammoudeh), including
// the streak's monthly freeze: one missed day per calendar month is forgiven.

enum ActivityKind: String, CaseIterable, Codable {
    case read, listen, dhikr, hadith

    var title: String {
        switch self {
        case .read: return String(localized: "Read")
        // Arabic names the activities as nouns (القراءة, الذكر), so it takes the noun key; the shared
        // "Listen" key is the verb on the play buttons. English keeps "Listen" beside "Read".
        case .listen: return AppLanguage.isArabicScript ? String(localized: "Listening") : String(localized: "Listen")
        case .dhikr: return String(localized: "Dhikr")
        case .hadith: return String(localized: "Hadith")
        }
    }

    var systemImage: String {
        switch self {
        case .read: return "book.fill"
        case .listen: return "headphones"
        case .dhikr: return "circles.hexagonpath.fill"
        case .hadith: return "text.book.closed.fill"
        }
    }

    /// "12 ayahs", "1 surah", "100 counts", "3 hadiths".
    func amount(_ n: Int) -> String {
        switch self {
        case .read: return n == 1 ? String(localized: "1 ayah") : String(localized: "\(n) ayahs")
        case .listen: return n == 1 ? String(localized: "1 surah") : String(localized: "\(n) surahs")
        // Its own key: "1 count" is also one harakah of a madd in the letters course (حركة واحدة).
        case .dhikr: return n == 1 ? String(localized: "dhikr.count.one", defaultValue: "1 count") : String(localized: "\(n) counts")
        case .hadith: return n == 1 ? String(localized: "1 hadith") : String(localized: "\(n) hadiths")
        }
    }
}

final class ActivityLog: ObservableObject {
    static let shared = ActivityLog()

    struct Streak: Equatable {
        var current = 0
        var longest = 0
        /// Whether this month's one freeze has been spent covering a missed day.
        var freezeUsed = false
        var activeToday = false
    }

    /// One day of the summary's week strip.
    struct DayCounts: Equatable {
        let key: String
        let counts: [ActivityKind: Int]
        /// "S", "M", ... for the bar's label, resolved here so no body needs a formatter.
        let weekdayLetter: String
        var total: Int { counts.values.reduce(0, +) }
    }

    /// What the dashboard reads: today's counts, the streak, the last thirteen weeks of totals and
    /// the last seven days by kind, maintained by the log itself (one recompute per `apply` batch
    /// and per day change) instead of walked out of `days` by every body evaluation (the streak
    /// alone is a 400-day walk, and the card ran it per body).
    struct Summary: Equatable {
        var todayKey = ""
        var today: [ActivityKind: Int] = [:]
        var streak = Streak()
        /// Totals of the last `recentDays` days, oldest first, ending today.
        var recentTotals: [Int] = []
        /// Calendar weekday of today (1 = Sunday), so the heatmap can pad back to a Sunday.
        var todayWeekday = 1
        var week: [DayCounts] = []
        var activeDayCount = 0
    }

    /// Thirteen weeks: twelve for the heatmap plus the partial week it pads back to a Sunday with.
    static let recentDays = 91

    /// Day key ("yyyy-MM-dd", rollover-anchored) -> kind raw value -> count. Not published: the
    /// summary is, once per batch; the analytics screen reads this when the summary publishes.
    private(set) var days: [String: [String: Int]] = [:]

    /// The maintained summary. The only publisher of this object.
    @Published private(set) var summary = Summary()

    /// Posted on the main thread after a batch of marks lands (the watch's sync listens: a surah
    /// read on the wrist reaches the phone's streak through `mirrorPayload`, decision C of the
    /// Tilawa Guide, 2026-09-07).
    static let didChangeNotification = Notification.Name("ActivityLogDidChange")

    /// The paired watch's own days, as it last sent them (the phone only). Kept apart from `days`
    /// so a resend replaces rather than doubles; every read below sums the two.
    private var watchDays: [String: [String: Int]] = [:] { didSet { watchRevision &+= 1 } }
    /// Another number whenever the watch's days change, for whoever keeps something worked out from them.
    private(set) var watchRevision = 0

    private static let fileName = "activity-log.json"
    private static let watchFileName = "activity-log-watch.json"
    /// Ten years of days. It was 400 (2026-12-25): the streak stopped counting at 401 days, and "longest"
    /// grew smaller as the days it was made of fell off the far end. A day is about 150 bytes, so ten years
    /// is half a megabyte, written off the main thread.
    private static let keepDays = 3_660
    private var saveWork: DispatchWorkItem?
    private var storageObserver: StoredContentObserver?

    /// Every file write of this log, in order. A global queue ran them in no order at all, which
    /// was harmless while the only writer was this object and is not once a restore can replace
    /// the file: `flushSynchronously` and `reloadFromStorage` wait here for the writes ahead of
    /// them, so an older write still in flight can never land on top of a restored file.
    private static let ioQueue = DispatchQueue(label: "ActivityLog.io", qos: .utility)

    private init() {
        load()
        storageObserver = StoredContentObserver(
            flush: { ActivityLog.shared.flushSynchronously() },
            reload: { ActivityLog.shared.reloadFromStorage() }
        )
        #if DEBUG
        // "-activitySeed": six weeks of plausible days (with a few gaps), for screenshots of the
        // profile's activity card and the analytics screen. In memory only; nothing is written.
        if ProcessInfo.processInfo.arguments.contains("-activitySeed") {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            var seeded: [String: [String: Int]] = [:]
            for back in 0..<45 where back % 9 != 4 {
                guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
                seeded[Settings.dayKey(day)] = [
                    ActivityKind.read.rawValue: Int.random(in: 3...40),
                    ActivityKind.listen.rawValue: Int.random(in: 0...2),
                    ActivityKind.dhikr.rawValue: Int.random(in: 0...150),
                    ActivityKind.hadith.rawValue: Int.random(in: 0...4),
                ]
            }
            days = seeded
        }
        #endif
        ObjectPublishCounter.attach(self, label: "ActivityLog")
        #if DEBUG
        // "-activityBatchProbe": fifteen read marks in one run-loop turn, three seconds after the
        // reveal (a page turn's worth), to prove they land as ONE publish ("OBJECT PUBLISH ActivityLog 1").
        if ProcessInfo.processInfo.arguments.contains("-activityBatchProbe") {
            Task { @MainActor in
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                for _ in 0..<15 { self.record(.read) }
            }
        }
        #endif
        // The summary reads the daily boundary, which is main-only; a first touch from another
        // thread (a hadith opened off-main) defers it one main-queue turn.
        if Thread.isMainThread {
            refreshSummary()
        } else {
            DispatchQueue.main.async { self.refreshSummary() }
        }
    }

    // MARK: Recording

    private var pending: [ActivityKind: Int] = [:]
    private var applyScheduled = false

    /// Adds `count` of `kind` to today. Safe from any thread; the marks of one run-loop turn (a
    /// page turn's fifteen khatm marks) land together on the next turn: one write, one summary,
    /// one publish, one save schedule.
    func record(_ kind: ActivityKind, count: Int = 1) {
        guard count > 0 else { return }
        if Thread.isMainThread {
            enqueue(kind, count: count)
        } else {
            DispatchQueue.main.async { self.enqueue(kind, count: count) }
        }
    }

    private func enqueue(_ kind: ActivityKind, count: Int) {
        pending[kind, default: 0] += count
        guard !applyScheduled else { return }
        applyScheduled = true
        DispatchQueue.main.async { self.applyPending() }
    }

    private func applyPending() {
        applyScheduled = false
        let batch = pending
        pending.removeAll()
        guard !batch.isEmpty else { return }
        let key = Settings.shared.dailyDayKey()
        // Today already counted: more of it moves neither the streak nor the number of active days, so
        // the two walks over every recorded day are skipped (2026-12-26). They ran on every tasbih tap
        // and every page turn that marked ayahs, and grow with each day the log keeps.
        let sameActiveDays = summary.todayKey == key && isActive(on: key)
        var day = days[key] ?? [:]
        for (kind, count) in batch {
            day[kind.rawValue, default: 0] += count
        }
        days[key] = day
        refreshSummary(sameActiveDays: sameActiveDays)
        scheduleSave()
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }

    // MARK: The watch

    /// This device's last thirty active days, for the watch to send the phone: small enough to ride
    /// in every application context, whole enough that a resend is idempotent.
    func mirrorPayload(limit: Int = 30) -> [String: [String: Int]] {
        var out: [String: [String: Int]] = [:]
        for key in days.keys.sorted().suffix(limit) {
            guard let counts = days[key], counts.values.reduce(0, +) > 0 else { continue }
            out[key] = counts
        }
        return out
    }

    /// The watch's days as it last sent them, replacing what it sent before, day by day. Main
    /// thread only (the summary is). Returns whether anything changed.
    @discardableResult
    func mergeWatchDays(_ incoming: [String: [String: Int]]) -> Bool {
        var changed = false
        // The day of an erase and every day before it stay erased, whatever the watch still holds.
        let erased = Settings.contentErasedAt.map { Settings.shared.dailyDayKey(for: $0) }
        for (key, counts) in incoming where watchDays[key] != counts && erased.map({ key > $0 }) ?? true {
            watchDays[key] = counts
            changed = true
        }
        guard changed else { return false }
        refreshSummary()
        if let url = Self.watchFileURL {
            let snapshot = watchDays
            Self.ioQueue.async {
                guard let data = try? JSONEncoder().encode(snapshot) else { return }
                try? data.write(to: url, options: .atomic)
            }
        }
        return true
    }

    // MARK: Reading

    func count(_ kind: ActivityKind, on key: String) -> Int {
        (days[key]?[kind.rawValue] ?? 0) + (watchDays[key]?[kind.rawValue] ?? 0)
    }

    /// What the paired watch alone counted of one kind, by day: for a total or a streak whose phone half is kept
    /// elsewhere (the tasbih's), so the two are added and nothing is counted twice. Empty on the watch itself.
    func watchCounts(_ kind: ActivityKind) -> [String: Int] {
        watchDays.compactMapValues { $0[kind.rawValue].flatMap { $0 > 0 ? $0 : nil } }
    }

    /// Every kind's count for the day, in `ActivityKind.allCases` order.
    func counts(on key: String) -> [ActivityKind: Int] {
        var result: [ActivityKind: Int] = [:]
        for kind in ActivityKind.allCases {
            result[kind] = count(kind, on: key)
        }
        return result
    }

    /// One "action" per counted unit, summed over the kinds: the number the heatmap shades by.
    func total(on key: String) -> Int {
        (days[key]?.values.reduce(0, +) ?? 0) + (watchDays[key]?.values.reduce(0, +) ?? 0)
    }

    func isActive(on key: String) -> Bool { total(on: key) > 0 }

    var todayKey: String { Settings.shared.dailyDayKey() }

    /// The keys of the last `n` rollover days, oldest first, ending today.
    func recentDayKeys(_ n: Int) -> [String] {
        let anchor = Settings.shared.dailyAnchor()
        let calendar = Calendar.current
        return (0..<n).reversed().compactMap { back in
            calendar.date(byAdding: .day, value: -back, to: anchor).map(Settings.dayKey)
        }
    }

    var activeDayCount: Int { activeKeys.count }

    /// Every recorded day's counts, the watch's days added in: one copy for the numbers page to work
    /// through off the main thread.
    func everyDay() -> [String: [ActivityKind: Int]] {
        Dictionary(uniqueKeysWithValues: activeKeys.map { ($0, counts(on: $0)) })
    }

    /// Every day with an action on either device, oldest first.
    private var activeKeys: [String] {
        Set(days.keys).union(watchDays.keys).filter { total(on: $0) > 0 }.sorted()
    }

    // MARK: The summary

    /// Recomputes the summary and publishes it if anything changed. Main thread only (the daily
    /// boundary is).
    func refreshSummary(sameActiveDays: Bool = false) {
        let next = makeSummary(sameActiveDays: sameActiveDays)
        if next != summary { summary = next }
    }

    /// The day may have turned over since the last recompute (the app slept past Fajr): called on
    /// foreground and when the dashboard appears.
    func refreshSummaryIfDayChanged() {
        guard summary.todayKey != Settings.shared.dailyDayKey() else { return }
        refreshSummary()
    }

    /// `sameActiveDays`: the days with an action are the ones the last summary saw, and it was made
    /// today, so its streak and its count of active days still stand.
    private func makeSummary(sameActiveDays: Bool) -> Summary {
        let calendar = Calendar.current
        let anchor = Settings.shared.dailyAnchor()
        let today = Settings.dayKey(anchor)
        // A batch lands on today alone, so with the same days active only today's numbers can have moved:
        // the other ninety days' keys and totals stand as they were. Every tasbih tap rebuilt all 91 (2026-12-26).
        if sameActiveDays, summary.todayKey == today, let last = summary.week.last, last.key == today,
           !summary.recentTotals.isEmpty {
            var same = summary
            same.today = counts(on: today)
            same.recentTotals[same.recentTotals.count - 1] = total(on: today)
            same.week[same.week.count - 1] = DayCounts(key: today, counts: same.today, weekdayLetter: last.weekdayLetter)
            return same
        }
        var out = Summary()
        out.todayKey = today
        out.today = counts(on: today)
        out.streak = sameActiveDays ? summary.streak : streak()
        out.todayWeekday = calendar.component(.weekday, from: anchor)
        let keys = recentDayKeys(Self.recentDays)
        out.recentTotals = keys.map { total(on: $0) }
        out.week = keys.suffix(7).map { key in
            DayCounts(key: key, counts: counts(on: key), weekdayLetter: Self.weekdayLetter(of: key, calendar: calendar))
        }
        out.activeDayCount = sameActiveDays ? summary.activeDayCount : activeDayCount
        return out
    }

    private static func weekdayLetter(of key: String, calendar: Calendar) -> String {
        guard let date = date(fromKey: key) else { return "" }
        let weekday = calendar.component(.weekday, from: date)
        let symbols = calendar.veryShortWeekdaySymbols
        return symbols.indices.contains(weekday - 1) ? symbols[weekday - 1] : ""
    }

    // MARK: Streak

    /// Consecutive active days ending today (or yesterday: a day is not missed until it is over),
    /// with one missed day per calendar month forgiven, and the longest such run ever. A walk over
    /// up to 400 days: read it from `summary.streak`, which the log maintains, rather than per body.
    func streak() -> Streak {
        let calendar = Calendar.current
        let anchor = Settings.shared.dailyAnchor()
        let today = Settings.dayKey(anchor)
        var result = Streak()
        result.activeToday = isActive(on: today)

        // Current: walk back from today (or yesterday when today is still open and empty).
        var cursor = anchor
        if !result.activeToday {
            cursor = calendar.date(byAdding: .day, value: -1, to: anchor) ?? anchor
        }
        var usedFreezeMonths = Set<String>()
        // Freezes covering the misses just walked past, committed only when an earlier ACTIVE day
        // shows the run really goes on past them. Spent at the miss itself, the freeze read as used
        // whenever the run began this month (its first day is always preceded by a miss), and the
        // dashboard said "Freeze: Used, 0 left" with nothing frozen (Quality Guide A14).
        var pendingFreezeMonths: [String] = []
        var current = 0
        while true {
            let key = Settings.dayKey(cursor)
            if isActive(on: key) {
                usedFreezeMonths.formUnion(pendingFreezeMonths)
                pendingFreezeMonths.removeAll()
                current += 1
            } else {
                let month = String(key.prefix(7))
                // A freeze covers exactly one missed day in its month, and only inside a run: yesterday's
                // too, while today is still open (it counts only if an active day is found before it).
                guard !usedFreezeMonths.contains(month),
                      !pendingFreezeMonths.contains(month) else { break }
                pendingFreezeMonths.append(month)
            }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
            if current > Self.keepDays { break }
        }
        result.current = current
        result.freezeUsed = usedFreezeMonths.contains(String(today.prefix(7)))

        // Longest: the same walk forward over every recorded day.
        let activeKeys = self.activeKeys
        if let first = activeKeys.first, let firstDay = Self.date(fromKey: first) {
            var run = 0
            var best = 0
            var freezes = Set<String>()
            // The active days since the last miss. A second miss in one month does not throw the whole run
            // away: the run that can still go on is the one that began after the FIRST of the two, with
            // this miss as its one freeze of the month. Thrown away, "Longest" came out shorter than a
            // streak the card had already shown (the walk back from today forgives the later miss, this
            // one forgave the earlier), so a best could go down the day a streak ended (2026-12-25).
            var sinceMiss = 0
            var day = firstDay
            let last = activeKeys.last.flatMap(Self.date(fromKey:)) ?? firstDay
            while day <= last {
                let key = Settings.dayKey(day)
                if isActive(on: key) {
                    run += 1
                    sinceMiss += 1
                } else {
                    let month = String(key.prefix(7))
                    if run > 0, !freezes.contains(month) {
                        freezes.insert(month)
                    } else {
                        run = sinceMiss
                        freezes = sinceMiss > 0 ? [month] : []
                    }
                    sinceMiss = 0
                }
                best = max(best, run)
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                // Re-anchored, so a day whose midnight the clocks skip cannot leave the walk an hour
                // past the start of every later day (and short of the last one).
                day = calendar.startOfDay(for: next)
            }
            result.longest = max(best, current)
        } else {
            result.longest = current
        }
        return result
    }

    private static let keyCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        // A calendar keeps the time zone it was made in. Opened in Los Angeles after a flight from New York
        // without a relaunch, a day's key came back as 9 PM of the day before: the day page was titled a day
        // early, Next Day did nothing and the charts lost today's column. The tracker's, the tasbih's and
        // `Settings.dayKey`'s calendars already follow the device (2026-12-25).
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    /// The start of the day a key names ("yyyy-MM-dd", the Gregorian day `Settings.dayKey` writes),
    /// parsed as three integers: a `DateFormatter` per key was the dashboard's per-body cost.
    static func date(fromKey key: String) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
        return keyCalendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    // MARK: Persistence

    private static var fileURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent(fileName, isDirectory: false)
    }

    private static var watchFileURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent(watchFileName, isDirectory: false)
    }

    /// A log this build cannot read is moved aside, never saved over (`UserDataRescue`).
    private func load() {
        days = Self.loadDays(Self.fileURL) ?? days
        watchDays = Self.loadDays(Self.watchFileURL) ?? watchDays
    }

    private static func loadDays(_ url: URL?) -> [String: [String: Int]]? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode([String: [String: Int]].self, from: data)
        } catch {
            UserDataRescue.quarantine(file: url, error: error)
            return nil
        }
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.saveWork = nil
            self?.save()
        }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    /// Writes now (the app is about to background), after landing anything still queued.
    func flush() {
        applyPending()
        // Nothing counted since the last write: the file already says it (2026-12-26). Every leave wrote
        // the whole history again, twice (inactive, then background), and so did a pull on Control Center.
        guard saveWork != nil else { return }
        saveWork?.cancel()
        saveWork = nil
        save()
    }

    /// `flush()`, and both files are on disk when it returns (`Settings.flushPendingWritesNotification`).
    private func flushSynchronously() {
        flush()
        Self.ioQueue.sync {}
    }

    /// The files changed underneath this object (a restore): read them again, once every write
    /// this object had queued is out of the way.
    private func reloadFromStorage() {
        Self.ioQueue.sync {}
        saveWork?.cancel()
        saveWork = nil
        pending.removeAll()
        days = [:]
        watchDays = [:]
        load()
        refreshSummary()
    }

    private func save() {
        guard let url = Self.fileURL else { return }
        var trimmed = days
        if trimmed.count > Self.keepDays {
            for key in trimmed.keys.sorted().prefix(trimmed.count - Self.keepDays) {
                trimmed.removeValue(forKey: key)
            }
        }
        let snapshot = trimmed
        Self.ioQueue.async {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }
}

extension Calendar {
    /// The calendar a label uses to name a MONTH the app cut by the Gregorian calendar: a chart's column for
    /// March, "Ramadan is expected to begin about March 1". The device's own names it by whichever month the
    /// first of March falls in, so a phone kept on the Umm al-Qura calendar (the Saudi region's) or the Persian
    /// one called March "Ramadan". A calendar with the same months (Buddhist, Japanese, Minguo) stays, with its
    /// own year. A label for one DAY keeps `.dateTime`: there the device's calendar is the reader's choice.
    /// (2026-12-25)
    static var civilMonths: Calendar {
        let device = Calendar.autoupdatingCurrent
        switch device.identifier {
        case .gregorian, .buddhist, .japanese, .republicOfChina, .iso8601: return device
        default: return Calendar(identifier: .gregorian)
        }
    }
}

extension FormatStyle where Self == Date.FormatStyle {
    /// `.dateTime` on `Calendar.civilMonths`.
    static var civilMonths: Date.FormatStyle { Date.FormatStyle(calendar: .civilMonths) }
}
