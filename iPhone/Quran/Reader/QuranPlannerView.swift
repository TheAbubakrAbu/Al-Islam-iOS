#if os(iOS)
import SwiftUI
import UserNotifications

// The Quran Planner: set a finish goal ("finish in 2 months") and get a daily ayah amount that
// recomputes every day from what is ACTUALLY left - miss a day and tomorrow's amount grows to absorb
// it, read ahead and it shrinks. Progress is the khatm store itself: ayahs auto-mark as you read in
// the app (or can be marked in bulk here for reading done outside the app), so the plan advances
// without any separate check-in. Lives behind the calendar button in the Quran tab's leading toolbar.
//
// Since 2026-10-12 the sheet holds a second plan beside the khatm: the Revision plan
// (QuranRevisionPlan.swift), a set the reader knows gone through every N days, with its own per-cycle
// progress. The two share the sheet (a Khatm | Revision picker), the ring, the tiles and the one
// daily reminder, whose body carries a line for each plan that is running.

// MARK: - Model

struct QuranPlan: Codable, Equatable {
    /// The day the plan began (start-of-day; drives pace/average stats).
    var startDate: Date
    /// Date-goal mode: the day the khatm should be finished, inclusive. nil = fixed-pace mode.
    var endDate: Date?
    /// Fixed-pace mode: ayahs per day. nil = date-goal mode.
    var ayahsPerDay: Int?
    /// Which day `dayStartCompleted` belongs to ("yyyy-MM-dd"). Together they make "read today" a pure
    /// subtraction from the khatm total - no per-mark bookkeeping anywhere else.
    var dayKey: String
    /// The khatm total when `dayKey` began.
    var dayStartCompleted: Int
    /// The khatm total when the plan began.
    var startCompleted: Int
    var completedDate: Date?
    /// Ayahs read per past day ("yyyy-MM-dd" → count), recorded when the day rolls over and pruned to
    /// the most recent 30. Optional so plans saved before the field existed still decode.
    var history: [String: Int]?

    static func dayKey(for date: Date) -> String {
        Self.dayKeyFormatter.string(from: date)
    }

    static func dayKey(daysAgo: Int) -> String {
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
        return dayKey(for: date)
    }

    private static let dayKeyFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

/// A "continue reading here" request captured while the planner sheet is up, honored after it
/// dismisses (pushing the reader mid-dismissal drops the navigation).
struct QuranPlannerPendingRead: Equatable {
    let surah: Int
    let ayah: Int
}

// MARK: - Persistence (khatm-style: one @AppStorage Data blob + memoized Codable value)

extension Settings {
    private static var quranPlanCache: (data: Data, value: QuranPlan?)?

    var quranPlan: QuranPlan? {
        get {
            if let cached = Self.quranPlanCache, cached.data == quranPlanData { return cached.value }
            let decoded = UserDataRescue.decode(QuranPlan.self, from: quranPlanData, key: "quranPlanData", decoder: Self.decoder)
            Self.quranPlanCache = (quranPlanData, decoded)
            return decoded
        }
        set {
            let encoded = newValue.flatMap { try? Self.encoder.encode($0) } ?? Data()
            Self.quranPlanCache = (encoded, newValue)
            quranPlanData = encoded
        }
    }

    /// Rolls the plan's "today" forward when a new day has begun, so "read today" restarts at zero.
    /// Also stamps completion (once) when the khatm total reaches the full Quran. Safe to call from
    /// onAppear/onReceive as often as needed - it only writes when something actually changed.
    @MainActor
    func settleQuranPlan(totalCompleted: Int, totalAyahs: Int) {
        guard var plan = quranPlan else { return }
        var changed = false

        let todayKey = QuranPlan.dayKey(for: Date())
        if plan.dayKey != todayKey {
            // Bank the outgoing day into history before rolling. (Reading done after midnight but before
            // this settle runs lands on the old day - the toolbar button's onAppear and the midnight
            // notification both call settle, so the skew is at most one uninterrupted overnight session.)
            // Added to what the day already holds, and the day arrived at keeps what it holds: the date
            // can go back as well as forward (a flight west across midnight, the clock set back). Written
            // over, the day returned to lost what was read in it the first time, and the day left again
            // was banked as a day with nothing read (2026-12-25).
            var history = plan.history ?? [:]
            history[plan.dayKey, default: 0] += max(0, totalCompleted - plan.dayStartCompleted)
            let alreadyToday = history.removeValue(forKey: todayKey) ?? 0
            history = QuranPlannerMath.trimmed(history)
            plan.history = history

            plan.dayKey = todayKey
            plan.dayStartCompleted = max(0, totalCompleted - alreadyToday)
            changed = true
        }

        // Marks taken away with the plan running (Reset Progress, a surah's own reset): the day and the plan
        // count from what is left. Above it, "read today" sat at zero until the old total was passed again,
        // and the day was banked as a day with nothing read (2026-12-25).
        if plan.dayStartCompleted > totalCompleted { plan.dayStartCompleted = totalCompleted; changed = true }
        if plan.startCompleted > totalCompleted { plan.startCompleted = totalCompleted; changed = true }

        if totalAyahs > 0, totalCompleted >= totalAyahs {
            if plan.completedDate == nil {
                plan.completedDate = Date()
                changed = true
                // The khatm is done: no more daily amounts to nag about (unless a revision plan still
                // shares the reminder; the planner refreshes its body on the next visit).
                if quranRevisionPlan == nil { QuranPlannerReminder.cancel() }
                // A finished khatm is the single best moment this app will ever have to ask for a
                // rating. Banked, not asked on the spot: this settle also runs when the last ayah is
                // marked by scrolling past it, mid-reading. The asking waits for the next pause
                // (leaving the reader, closing the planner), and every rule is checked again there
                // (AppReview.swift).
                AppReviewManager.shared.bank(.big)
            }
        } else if plan.completedDate != nil {
            // Khatm progress was reset (or marks removed) mid-plan - un-complete so the plan resumes.
            plan.completedDate = nil
            changed = true
        }

        if changed { quranPlan = plan }
    }
}

// MARK: - Plan math

enum QuranPlannerMath {
    private static var totalAyahsCache: (surahCount: Int, total: Int)?

    /// Total ayah count of the loaded quran, memoized on the surah count (114 once loaded, 0 before).
    /// Hafs ayahs only: `Surah.ayahs` also carries 50 slots that exist in another riwayah's numbering
    /// alone (2:287, 112:5...), with no Hafs text. Counted, they made the khatm 6,286 ayahs long, a
    /// finish the reader could never reach, and the Today span could start on one (2026-10-12).
    static func totalAyahs(quran: [Surah]) -> Int {
        if let cached = totalAyahsCache, cached.surahCount == quran.count { return cached.total }
        let total = quran.reduce(0) { sum, surah in
            sum + surah.ayahs.filter { $0.existsInQiraah(nil, surahID: surah.id) }.count
        }
        totalAyahsCache = (quran.count, total)
        return total
    }

    /// Days from today through `end`, inclusive, never below 1 - the denominator that redistributes
    /// missed days across whatever time is left.
    static func daysLeft(until end: Date) -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let endDay = calendar.startOfDay(for: end)
        let days = calendar.dateComponents([.day], from: today, to: endDay).day ?? 0
        return max(1, days + 1)
    }

    static func daysElapsed(since start: Date) -> Int {
        daysElapsed(since: start, to: Date())
    }

    static func daysElapsed(since start: Date, to date: Date) -> Int {
        let calendar = Calendar.current
        let startDay = calendar.startOfDay(for: start)
        let today = calendar.startOfDay(for: date)
        return max(0, calendar.dateComponents([.day], from: startDay, to: today).day ?? 0)
    }

    /// Today's quota, computed from what was left when today began. Date mode: remaining / days left,
    /// rounded up. Fixed mode: the chosen amount, clamped to what's left.
    static func todayTarget(plan: QuranPlan, totalAyahs: Int, dayStartCompleted: Int) -> Int {
        let remaining = max(0, totalAyahs - dayStartCompleted)
        guard remaining > 0 else { return 0 }

        if let perDay = plan.ayahsPerDay {
            return min(perDay, remaining)
        }
        guard let end = plan.endDate else { return remaining }
        return Int((Double(remaining) / Double(daysLeft(until: end))).rounded(.up))
    }

    /// Date mode only: how far ahead (+) or behind (-) the original straight-line schedule the reader
    /// is right now. Purely informational - the daily target above already self-corrects.
    static func paceDelta(plan: QuranPlan, totalAyahs: Int, totalCompleted: Int) -> Int? {
        guard let end = plan.endDate else { return nil }
        let calendar = Calendar.current
        let startDay = calendar.startOfDay(for: plan.startDate)
        let endDay = calendar.startOfDay(for: end)
        let totalDays = max(1, (calendar.dateComponents([.day], from: startDay, to: endDay).day ?? 0) + 1)
        let elapsed = min(daysElapsed(since: plan.startDate), totalDays)

        let span = max(0, totalAyahs - plan.startCompleted)
        let expected = plan.startCompleted + Int((Double(span) * Double(elapsed) / Double(totalDays)).rounded())
        // Today's own portion is today's until the day is over, as the picture on the same page draws it
        // (`PlannerPictures`): reading part of it is being on the plan, not ahead of it. Counted from the
        // start of the day alone, ten ayahs of today's hundred read "+10, Ahead" beside a picture that
        // said "You are on your plan" (2026-12-25). Ahead is what is read past today's portion.
        let behind = totalCompleted - expected
        guard behind > 0, elapsed < totalDays else { return behind }
        let throughToday = plan.startCompleted + Int((Double(span) * Double(elapsed + 1) / Double(totalDays)).rounded())
        return max(0, totalCompleted - throughToday)
    }

    /// Fixed-pace mode: the day the khatm lands if the pace holds. `remaining` leaves out what was read
    /// today, so only the rest of today's amount is still to come out of it today: counted as a whole day
    /// again, the date jumped a day nearer each time the day's reading was done, and back the next morning.
    static func projectedFinish(plan: QuranPlan, remaining: Int, doneToday: Int = 0) -> Date? {
        guard let perDay = plan.ayahsPerDay, perDay > 0, remaining > 0 else { return nil }
        let after = max(0, remaining - max(0, perDay - doneToday))
        let days = Int((Double(after) / Double(perDay)).rounded(.up))
        return Calendar.current.date(byAdding: .day, value: days, to: Calendar.current.startOfDay(for: Date()))
    }

    /// Consecutive days with any reading, counting back from today (or yesterday, so an unread morning
    /// doesn't zero an unbroken run).
    static func streak(plan: QuranPlan, doneToday: Int) -> Int {
        streak(history: plan.history, doneToday: doneToday)
    }

    /// How many days a plan's history keeps: past A Hundred Days on Plan. At 30 a streak stopped at 31.
    static let keptDays = 400

    static func trimmed(_ history: [String: Int]) -> [String: Int] {
        guard history.count > keptDays else { return history }
        let kept = Set(history.keys.sorted().suffix(keptDays))
        return history.filter { kept.contains($0.key) }
    }

    /// The same count over any plan's per-day history (the revision plan keeps one too).
    static func streak(history: [String: Int]?, doneToday: Int) -> Int {
        let history = history ?? [:]
        var streak = doneToday > 0 ? 1 : 0
        var daysAgo = 1
        while daysAgo <= keptDays, (history[QuranPlan.dayKey(daysAgo: daysAgo)] ?? 0) > 0 {
            streak += 1
            daysAgo += 1
        }
        return streak
    }

    /// The last 7 days' read counts, oldest first, today (live) last.
    static func lastSevenDays(plan: QuranPlan, doneToday: Int) -> [(label: String, count: Int, isToday: Bool)] {
        lastSevenDays(history: plan.history, doneToday: doneToday)
    }

    static func lastSevenDays(history: [String: Int]?, doneToday: Int) -> [(label: String, count: Int, isToday: Bool)] {
        let history = history ?? [:]
        let calendar = Calendar.current
        let symbols = calendar.veryShortWeekdaySymbols

        return (0...6).reversed().map { daysAgo in
            let date = calendar.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
            let label = symbols[calendar.component(.weekday, from: date) - 1]
            let count = daysAgo == 0 ? doneToday : (history[QuranPlan.dayKey(for: date)] ?? 0)
            return (label, count, daysAgo == 0)
        }
    }

    // MARK: Today's reading span

    struct TodaySpan {
        let startSurahID: Int
        let startSurahName: String
        let startAyah: Int
        let startPage: Int?
        let endSurahID: Int
        let endSurahName: String
        let endAyah: Int
        let endPage: Int?

        /// The names on screen and in the reminder, looked up by number so the memoized span never
        /// holds a stale spelling (the stored names are the transliterations).
        var startDisplayName: String { Surah.displayName(id: startSurahID, stored: startSurahName) }
        var endDisplayName: String { Surah.displayName(id: endSurahID, stored: endSurahName) }
    }

    private static var spanCache: (khatmRevision: Int, count: Int, span: TodaySpan?)?

    /// The next `count` unread ayahs in mushaf order, starting at the first gap in khatm progress.
    /// Memoized on (khatm revision, count): the walk is ~6k set lookups and callers render often. The
    /// key was the khatm TOTAL, so marking one ayah and unmarking another kept a stale span (F10).
    static func todaySpan(quran: [Surah], settings: Settings, count: Int) -> TodaySpan? {
        settings.ensureKhatmCacheLoaded()
        let khatmRevision = settings.khatmRevision
        if let cached = spanCache, cached.khatmRevision == khatmRevision, cached.count == count {
            return cached.span
        }

        var remaining = max(1, count)
        var start: (surah: Surah, ayah: Ayah)?
        var last: (surah: Surah, ayah: Ayah)?

        outer: for surah in quran {
            for ayah in surah.ayahs where ayah.existsInQiraah(nil, surahID: surah.id) {
                guard !settings.isKhatmAyahComplete(surah: surah.id, ayah: ayah.id) else { continue }
                if start == nil { start = (surah, ayah) }
                last = (surah, ayah)
                remaining -= 1
                if remaining <= 0 { break outer }
            }
        }

        var span: TodaySpan?
        if let start, let last {
            span = TodaySpan(
                startSurahID: start.surah.id,
                startSurahName: start.surah.nameTransliteration,
                startAyah: start.ayah.id,
                startPage: start.ayah.page,
                endSurahID: last.surah.id,
                endSurahName: last.surah.nameTransliteration,
                endAyah: last.ayah.id,
                endPage: last.ayah.page
            )
        }
        spanCache = (khatmRevision, count, span)
        return span
    }

    /// Marks the next `count` unread ayahs complete, for reading done outside the app (a physical
    /// mushaf, another app). Rides the khatm store's debounced save.
    static func markNextUnreadAyahs(quran: [Surah], settings: Settings, count: Int) {
        var targets: [(surah: Int, ayah: Int)] = []
        outer: for surah in quran where count > 0 {
            for ayah in surah.ayahs where ayah.existsInQiraah(nil, surahID: surah.id) {
                guard !settings.isKhatmAyahComplete(surah: surah.id, ayah: ayah.id) else { continue }
                targets.append((surah.id, ayah.id))
                if targets.count >= count { break outer }
            }
        }
        // The last mark is `immediate` so the UI snaps to the new state now; the earlier ones ride the
        // debounced save (one disk write for the whole batch). The last of what is LEFT, not the
        // count-th: with fewer unread ayahs than the amount asked for, the batch used to end without
        // an immediate mark and the ring stayed stale for the debounce.
        for (index, target) in targets.enumerated() {
            settings.markKhatmAyahComplete(surah: target.surah, ayah: target.ayah,
                                           immediate: index == targets.count - 1)
        }
        spanCache = nil
    }

    static func spanLabel(_ span: TodaySpan) -> String {
        var label = String(localized: "\(span.startDisplayName) \(span.startAyah) to \(span.endDisplayName) \(span.endAyah)")
        if let startPage = span.startPage, let endPage = span.endPage {
            label += startPage == endPage ? String(localized: " · page \(startPage)") : String(localized: " · pages \(startPage)-\(endPage)")
        }
        return label
    }
}

// MARK: - Daily reminder

/// The planner's single repeating daily notification. One stable identifier means every schedule
/// call REPLACES the pending request (same id in `UNUserNotificationCenter.add`), so re-scheduling
/// on toggle/time/goal changes never stacks duplicates.
enum QuranPlannerReminder {
    static let identifier = "quran-planner-daily"
    /// The planner's Daily Reminder switch (`QuranPlannerView.reminderEnabled`).
    static let enabledKey = "quranPlannerReminderEnabled"
    /// 6:00 PM, stored as minutes past midnight (matches the @AppStorage key's Int encoding).
    static let defaultMinutes = 18 * 60

    /// The khatm plan's line: today's target when computable (quran loaded), else a generic line
    /// built from the plan's stored pace/finish date.
    struct KhatmLine {
        let plan: QuranPlan
        let todayTarget: Int?
        let pagesEquivalent: Int?
    }

    /// The revision plan's line: today's portion of the set.
    struct RevisionLine {
        let todayTarget: Int
        let pages: Int?
        let setLabel: String
    }

    /// Schedules (replacing any pending) the daily reminder at `minutes` past midnight, one line per
    /// plan that is running. The body is frozen at schedule time. Nothing to say cancels instead.
    static func schedule(minutes: Int, khatm: KhatmLine?, revision: RevisionLine?) {
        var lines: [String] = []
        if let khatm {
            lines.append(body(plan: khatm.plan, todayTarget: khatm.todayTarget, pagesEquivalent: khatm.pagesEquivalent))
        }
        if let revision {
            lines.append(revisionBody(revision))
        }
        guard !lines.isEmpty else {
            cancel()
            return
        }
        add(minutes: minutes, body: lines.joined(separator: " "))
    }

    /// The request as last scheduled (its time and body), kept so Allow Notifications can bring it back
    /// when it comes on again (`rearmIfKept`, from `Settings.notificationsEnabledDidChange`); the planner
    /// refreshes the body on its next visit, as it always has.
    private static let lastScheduledKey = "quranPlannerReminderLast"

    private static func add(minutes: Int, body: String) {
        UserDefaults.standard.set(["minutes": minutes, "body": body], forKey: lastScheduledKey)
        // Allow Notifications off: the copy waits, nothing is pending.
        guard Settings.shared.notificationsEnabled else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Quran Planner")
        content.body = body
        content.sound = .default

        var components = DateComponents()
        components.hour = minutes / 60
        components.minute = minutes % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        )
    }

    /// Re-adds the reminder as it was last scheduled, if one was and it has not been cancelled since.
    /// The switch decides, not the kept copy: a Reset (which spares the device-only copy) or an iCloud
    /// restore can turn the switch off without cancelling, and an OFF switch must mean no reminder.
    static func rearmIfKept() {
        guard UserDefaults.standard.bool(forKey: enabledKey) else {
            // Off the main thread: a removal waits for the notification service to answer, this runs at
            // every launch, and the switch is off for most people. A slow answer froze the app until iOS
            // closed it (2026-12-25, a crash report). The switch is asked again for one just turned on.
            if UserDefaults.standard.object(forKey: lastScheduledKey) != nil {
                UserDefaults.standard.removeObject(forKey: lastScheduledKey)
            }
            DispatchQueue.global(qos: .utility).async {
                guard !UserDefaults.standard.bool(forKey: enabledKey) else { return }
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
            }
            return
        }
        let chosen = UserDefaults.standard.object(forKey: "quranPlannerReminderMinutes") as? Int
        if let last = UserDefaults.standard.dictionary(forKey: lastScheduledKey),
           let minutes = last["minutes"] as? Int, let body = last["body"] as? String {
            // The kept words name the day to finish by; once it has passed they no longer hold.
            // And once the khatm is finished they ask for an amount nobody owes: with a revision
            // plan sharing the reminder, it went on saying how much to read to finish (2026-12-25).
            let plan = Settings.shared.quranPlan
            let isOver = plan?.completedDate != nil
                || (plan?.endDate.map { Calendar.current.startOfDay(for: Date()) > $0 } ?? false)
            add(minutes: chosen ?? minutes, body: isOver ? String(localized: "Time for today's Quran reading.") : body)
            return
        }
        // Switched on with no copy: a backup restored on another phone, since the copy never leaves the
        // phone that scheduled it. A plain line until the planner is next opened.
        let settings = Settings.shared
        let khatm = settings.quranPlan.flatMap { $0.completedDate == nil ? $0 : nil }
        guard khatm != nil || settings.quranRevisionPlan != nil else { return }
        add(
            minutes: chosen ?? defaultMinutes,
            body: khatm.map { body(plan: $0, todayTarget: nil, pagesEquivalent: nil) }
                ?? String(localized: "Time for today's Quran reading.")
        )
    }

    static func cancel() {
        // Only when there is a copy: a defaults write republishes Settings, and this runs on every
        // planner open with the reminder off (and at launch).
        if UserDefaults.standard.object(forKey: lastScheduledKey) != nil {
            UserDefaults.standard.removeObject(forKey: lastScheduledKey)
        }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    private static func body(plan: QuranPlan, todayTarget: Int?, pagesEquivalent: Int?) -> String {
        if let target = todayTarget, target > 0 {
            var line = String(localized: "Time for today's Quran reading: \(target) ayahs")
            if let pages = pagesEquivalent { line += pages == 1 ? String(localized: " (~\(pages) page)") : String(localized: " (~\(pages) pages)") }
            if let end = plan.endDate { line += String(localized: " to finish by \(mediumDate.string(from: end)).") } else { line += "." }
            return line
        }
        if let end = plan.endDate {
            return String(localized: "Time for today's Quran reading. Keep your pace to finish by \(mediumDate.string(from: end)).")
        }
        if let perDay = plan.ayahsPerDay {
            return String(localized: "Time for today's Quran reading: \(perDay) ayahs a day at your chosen pace.")
        }
        return String(localized: "Time for today's Quran reading.")
    }

    private static func revisionBody(_ line: RevisionLine) -> String {
        guard line.todayTarget > 0 else {
            return String(localized: "Revision: \(line.setLabel) is done for this cycle.")
        }
        var text = String(localized: "Revision: \(line.todayTarget) ayahs")
        if let pages = line.pages { text += pages == 1 ? String(localized: " (~\(pages) page)") : String(localized: " (~\(pages) pages)") }
        return text + String(localized: " of \(line.setLabel) today.")
    }

    private static let mediumDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter
    }()
}

// MARK: - Toolbar entry point

/// The planner's only entry point: the calendar button in the Quran tab's leading toolbar. Owns the
/// sheet and - since it is always mounted while the tab is up - the plan's day-rollover lifecycle.
struct QuranPlannerToolbarButton: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared

    let openReader: (Int, Int) -> Void
    /// Simple Mode: the planner stays mounted (its settle hooks below stamp a finished plan, which is
    /// what the planner DOES, so they must keep running) but draws no button; the Quran tab's More menu
    /// opens it through `presentRequest` (Docs/Product/Simple Mode Guide.md, rule 1).
    var hidesButton = false
    var presentRequest: Binding<Bool> = .constant(false)

    @State private var showingPlanner = false
    @State private var pendingRead: QuranPlannerPendingRead?

    private var totalAyahs: Int {
        QuranPlannerMath.totalAyahs(quran: quranData.quran)
    }

    var body: some View {
        Group {
            if hidesButton {
                Color.clear
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            } else {
                Button {
                    settings.hapticFeedback()
                    showingPlanner = true
                } label: {
                    Image(systemName: "calendar.badge.clock")
                }
                .accessibilityLabel("Quran Planner")
                .tint(settings.accentColor.accent1)
            }
        }
        .onChange(of: presentRequest.wrappedValue) { requested in
            guard requested else { return }
            presentRequest.wrappedValue = false
            showingPlanner = true
        }
        .onAppear {
            settings.settleQuranPlan(totalCompleted: settings.khatmCompletedAyahCount, totalAyahs: totalAyahs)
            settings.settleQuranRevisionPlan(quran: quranData.quran)
            #if DEBUG
            // "-openQuranPlanner" opens the sheet on launch, for headless screenshots. After a beat:
            // this view sits in a toolbar item's background, and a sheet asked for before the window
            // holds it is dropped (two of four launches showed nothing, 2026-10-12).
            if ProcessInfo.processInfo.arguments.contains("-openQuranPlanner") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showingPlanner = true }
            }
            #endif
        }
        // Midnight rollover while the app stays open: the system posts a significant-time-change at
        // day boundaries, so "today" resets without waiting for the next onAppear.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            settings.settleQuranPlan(totalCompleted: settings.khatmCompletedAyahCount, totalAyahs: totalAyahs)
            settings.settleQuranRevisionPlan(quran: quranData.quran)
        }
        // Completion stamping right when the final ayah is marked (settle no-ops otherwise). Async
        // hop: settle may write settings, which must not publish from inside a view update.
        .onReceive(settings.objectWillChange) { _ in
            DispatchQueue.main.async {
                settings.settleQuranPlan(totalCompleted: settings.khatmCompletedAyahCount, totalAyahs: totalAyahs)
                settings.settleQuranRevisionPlan(quran: quranData.quran)
            }
        }
        .sheet(isPresented: $showingPlanner, onDismiss: {
            guard let pending = pendingRead else {
                // Closed without asking to read: a natural break for the review prompt (AppReview.swift).
                AppReviewManager.shared.notePause()
                return
            }
            pendingRead = nil
            openReader(pending.surah, pending.ayah)
        }) {
            QuranPlannerView(pendingRead: $pendingRead)
                .smallMediumSheetPresentation()
        }
    }
}

// MARK: - Ring

/// Determinate progress ring with a two-tone gradient sweep; checkmark at full.
struct PlannerRing: View {
    let progress: Double
    let accent1: Color
    let accent2: Color
    var lineWidth: CGFloat = 6

    var body: some View {
        ZStack {
            Circle()
                .stroke(accent1.opacity(0.15), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: max(0.003, min(1, progress)))
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [accent1, accent2, accent1]),
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .ringFromTop()

            if progress >= 1 {
                Image(systemName: "checkmark")
                    .font(.headline.weight(.bold))
                    .foregroundColor(accent1)
            } else {
                // Short of the whole (the checkmark above) it never says 100%.
                Text("\(min(99, Int((progress * 100).rounded())))%")
                    .font(.footnote.weight(.bold).monospacedDigit())
                    .foregroundColor(accent1)
                    .minimumScaleFactor(0.6)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: progress)
    }
}

// MARK: - Full planner sheet

struct QuranPlannerView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @Environment(\.presentationMode) private var presentationMode

    /// Set (instead of navigating directly) so the reader push happens AFTER the sheet dismisses.
    @Binding var pendingRead: QuranPlannerPendingRead?

    @State private var editingGoal = false

    // Setup state
    @State private var goalMode: GoalMode = .byDate
    @State private var targetDate = Calendar.current.date(byAdding: .day, value: 59, to: Date()) ?? Date()
    @State private var ayahsPerDay = 104

    @State private var showingEndPlanConfirmation = false
    @State private var showingRestartConfirmation = false
    @State private var showingFreshStartConfirmation = false

    /// Which plan the sheet shows; the two run side by side. Chosen once on appear: the revision plan
    /// when it is the only one running, else the khatm.
    enum PlannerTab: String, CaseIterable, Identifiable {
        case khatm = "Khatm"
        case revision = "Revision"
        var id: String { rawValue }
    }
    @State private var plannerTab: PlannerTab = .khatm
    @State private var didChooseTab = false

    // Revision setup state
    @State private var editingRevision = false
    private enum RevisionScopeMode: String, CaseIterable, Identifiable {
        case juz = "Juz Range"
        case surahs = "Surahs"
        var id: String { rawValue }
    }
    @State private var revisionScopeMode: RevisionScopeMode = .juz
    @State private var revisionJuzFrom = 30
    @State private var revisionJuzTo = 30
    @State private var revisionSurahs: Set<Int> = []
    @State private var revisionCycleDays = 7
    @State private var showingEndRevisionConfirmation = false

    // Daily reminder (local to the planner - Settings is owned elsewhere, so plain @AppStorage keys)
    @AppStorage(QuranPlannerReminder.enabledKey) private var reminderEnabled = false
    @AppStorage("quranPlannerReminderMinutes") private var reminderMinutes = QuranPlannerReminder.defaultMinutes
    @State private var showingReminderDeniedAlert = false

    private enum GoalMode: String, CaseIterable, Identifiable {
        case byDate = "Finish by Date"
        case fixedPace = "Daily Amount"
        var id: String { rawValue }
    }

    private var totalAyahs: Int {
        QuranPlannerMath.totalAyahs(quran: quranData.quran)
    }

    private var totalCompleted: Int {
        settings.khatmCompletedAyahCount
    }

    private var accent: Color { settings.accentColor.color }
    private var accent2: Color { settings.accentColor.accent2 }

    /// Rough mushaf-page equivalent for an ayah count (604 pages / 6236 ayahs).
    private func pagesEquivalent(_ ayahs: Int) -> Int {
        guard totalAyahs > 0 else { return 0 }
        let totalPages = quranData.surah(114)?.pageEnd ?? 604
        return max(1, Int((Double(ayahs) * Double(totalPages) / Double(totalAyahs)).rounded()))
    }

    var body: some View {
        SheetNavigationContainer {
            List {
                if !settings.isHafsDisplay {
                    riwayahNotice
                } else {
                    planTabPicker
                    if plannerTab == .revision {
                        if let plan = settings.quranRevisionPlan, !editingRevision {
                            revisionDashboardSections(plan: plan)
                        } else {
                            revisionSetupSections
                        }
                    } else if let plan = settings.quranPlan, !editingGoal {
                        if plan.completedDate != nil || (totalAyahs > 0 && totalCompleted >= totalAyahs) {
                            completedSections(plan: plan)
                        } else {
                            dashboardSections(plan: plan)
                        }
                    } else {
                        setupSections
                    }
                }
            }
            .applyConditionalListStyle()
            .navigationTitle("Quran Planner")
            .sheetDismissToolbar()
        }
        .onAppear {
            settings.settleQuranPlan(totalCompleted: totalCompleted, totalAyahs: totalAyahs)
            settings.settleQuranRevisionPlan(quran: quranData.quran)
            if let plan = settings.quranPlan {
                prefillSetup(from: plan)
            }
            if let plan = settings.quranRevisionPlan {
                prefillRevisionSetup(from: plan)
            }
            if !didChooseTab {
                didChooseTab = true
                if settings.quranRevisionPlan != nil, settings.quranPlan == nil { plannerTab = .revision }
                #if DEBUG
                // "-plannerTab revision" lands on the Revision tab, for headless screenshots.
                let arguments = ProcessInfo.processInfo.arguments
                if let index = arguments.firstIndex(of: "-plannerTab"), arguments.indices.contains(index + 1) {
                    plannerTab = arguments[index + 1] == "revision" ? .revision : .khatm
                }
                #endif
            }
            // The notification body is frozen at schedule time; refresh it each visit so "today's
            // target" tracks the plan's self-correcting amount (also cancels if the plan is gone).
            // Unconditionally: with the switch off it cancels, which clears a request a Reset or an
            // iCloud restore turned the switch off under without cancelling.
            rescheduleReminder()
        }
    }

    private var riwayahNotice: some View {
        Section {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(accent)

                Text("The planner tracks progress through khatm marking, which is only available on Hafs an Asim. Switch back to the default riwayah in Quran settings to use it.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 2)
        }
        .themedListRowBackground()
    }

    // MARK: Setup

    private func prefillSetup(from plan: QuranPlan) {
        if let perDay = plan.ayahsPerDay {
            goalMode = .fixedPace
            ayahsPerDay = perDay
        } else if let end = plan.endDate {
            goalMode = .byDate
            // A date already past is no goal to save again: the picker cannot show it, so it showed today
            // while Save Goal stored last week once more (2026-12-26). The picker keeps its own date then.
            if Calendar.current.startOfDay(for: end) >= Calendar.current.startOfDay(for: Date()) { targetDate = end }
        }
    }

    @ViewBuilder
    private var setupSections: some View {
        Section {
            VStack(spacing: 10) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 30))
                    .foregroundColor(accent)
                    .frame(width: 64, height: 64)
                    .contentSurface(circle: true)

                Text(editingGoal ? "Adjust Your Goal" : "Plan Your Khatm")
                    .font(.title3.weight(.semibold))

                Text("Pick a goal and get a daily reading amount that adjusts itself whenever you miss a day; you still finish on time.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .listRowSeparator(.hidden)
        }
        .themedListRowBackground()

        Section {
            Picker("Goal", selection: $goalMode) {
                ForEach(GoalMode.allCases) { mode in
                    Text(mode.rawValue.localizedDisplay).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .listRowSeparator(.hidden)

            if goalMode == .byDate {
                HStack(spacing: 8) {
                    presetButton(String(localized: "1 Month"), days: 30)
                    presetButton(String(localized: "2 Months"), days: 60)
                    presetButton(String(localized: "3 Months"), days: 90)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
                .listRowSeparator(.hidden)

                DatePicker(
                    "Finish by",
                    selection: $targetDate,
                    in: Date()...,
                    displayedComponents: .date
                )
                .font(.subheadline)
                .listRowSeparator(.hidden)

                let remaining = max(1, totalAyahs - totalCompleted)
                let perDay = Int((Double(remaining) / Double(QuranPlannerMath.daysLeft(until: targetDate))).rounded(.up))
                summaryLine([String(localized: "\(perDay) ayahs a day"), String(localized: "about \(pagesEquivalent(perDay)) pages")].joined(separator: JoinSeparator.dot))
            } else {
                Stepper(value: $ayahsPerDay, in: 5...600, step: 5) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(ayahsPerDay) ayahs a day")
                            .monospacedDigit()

                        Text("about \(pagesEquivalent(ayahsPerDay)) pages")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .listRowSeparator(.hidden)

                let remaining = max(1, totalAyahs - totalCompleted)
                let days = Int((Double(remaining) / Double(max(1, ayahsPerDay))).rounded(.up))
                summaryLine(days == 1 ? String(localized: "Finishes in about \(days) day.") : String(localized: "Finishes in about \(days) days."))
            }
        } header: {
            Text("GOAL")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                if totalCompleted > 0 {
                    Text("Your existing khatm progress (\(totalCompleted) ayahs) counts toward the finish.")
                }
                Text("Ayahs are marked as read automatically while you read in the app.")
            }
            .font(.caption)
        }
        .themedListRowBackground()

        Section {
            Button {
                settings.hapticFeedback()
                // Every ayah already marked (a khatm finished before any plan was made): a plan started on
                // top of it had nothing left to read, so it opened as "Khatm Complete, over 1 day" the moment
                // it began. Ask to start the marks over first, the way a finished plan does (2026-12-25).
                if !editingGoal, totalAyahs > 0, totalCompleted >= totalAyahs {
                    showingFreshStartConfirmation = true
                } else {
                    startPlan()
                }
            } label: {
                Text(editingGoal ? "Save Goal" : "Start Plan")
                    .font(.headline)
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            .conditionalGlassEffect(useColor: 0.25)
            .listRowSeparator(.hidden)
            .confirmationDialog(
                "Start a new khatm?",
                isPresented: $showingFreshStartConfirmation,
                titleVisibility: .visible
            ) {
                Button("Reset Progress and Start Again", role: .destructive) {
                    settings.resetAllKhatmProgress()
                    startPlan()
                }
            } message: {
                Text("This resets khatm progress to zero so a fresh plan can begin.")
            }

            if editingGoal {
                Button {
                    settings.hapticFeedback()
                    withAnimation { editingGoal = false }
                } label: {
                    Text("Cancel")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .listRowSeparator(.hidden)
            }
        }
        .themedListRowBackground()
    }

    private func summaryLine(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "sparkles")
                .font(.caption)
                .foregroundColor(accent2)

            Text(text)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .listRowSeparator(.hidden)
    }

    private func presetButton(_ label: String, days: Int) -> some View {
        Button {
            settings.hapticFeedback()
            targetDate = Calendar.current.date(byAdding: .day, value: days - 1, to: Date()) ?? Date()
        } label: {
            Text(label.localizedDigits)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.accentChip)
    }

    private func startPlan() {
        let todayKey = QuranPlan.dayKey(for: Date())

        if editingGoal, var plan = settings.quranPlan {
            // Adjusting keeps history (start date, today's progress) and only changes the goal.
            plan.endDate = goalMode == .byDate ? targetDate : nil
            plan.ayahsPerDay = goalMode == .fixedPace ? ayahsPerDay : nil
            settings.quranPlan = plan
            withAnimation { editingGoal = false }
            rescheduleReminder()
            return
        }

        withAnimation {
            settings.quranPlan = QuranPlan(
                startDate: Date(),
                endDate: goalMode == .byDate ? targetDate : nil,
                ayahsPerDay: goalMode == .fixedPace ? ayahsPerDay : nil,
                dayKey: todayKey,
                dayStartCompleted: totalCompleted,
                startCompleted: totalCompleted,
                completedDate: nil,
                history: [:]
            )
        }
        rescheduleReminder()
    }

    // MARK: Plan picker

    private var planTabPicker: some View {
        Section {
            Picker("Plan", selection: $plannerTab) {
                ForEach(PlannerTab.allCases) { tab in
                    Text(tab.rawValue.localizedDisplay).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .listRowSeparator(.hidden)
        }
        .themedListRowBackground()
    }

    // MARK: Revision setup

    private func prefillRevisionSetup(from plan: QuranRevisionPlan) {
        switch plan.scope {
        case .juzRange(let from, let to):
            revisionScopeMode = .juz
            revisionJuzFrom = from
            revisionJuzTo = to
        case .surahs(let ids):
            revisionScopeMode = .surahs
            revisionSurahs = Set(ids)
        }
        revisionCycleDays = plan.cycleDays
    }

    /// The set as the setup controls currently describe it.
    private var revisionDraftScope: QuranRevisionPlan.Scope {
        switch revisionScopeMode {
        case .juz:
            return .juzRange(from: min(revisionJuzFrom, revisionJuzTo), to: max(revisionJuzFrom, revisionJuzTo))
        case .surahs:
            return .surahs(revisionSurahs.sorted())
        }
    }

    @ViewBuilder
    private var revisionSetupSections: some View {
        let scope = revisionDraftScope
        let refs = QuranRevisionMath.ayahs(in: scope, quran: quranData.quran)
        let pages = QuranRevisionMath.pageCount(of: refs)
        let perDay = refs.isEmpty ? 0 : Int((Double(refs.count) / Double(max(1, revisionCycleDays))).rounded(.up))

        Section {
            VStack(spacing: 10) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 30))
                    .foregroundColor(accent)
                    .frame(width: 64, height: 64)
                    .contentSurface(circle: true)

                Text(editingRevision ? "Adjust Your Revision" : "Plan Your Revision")
                    .font(.title3.weight(.semibold))

                Text("Choose what you already know and how often to go through it. Each day gets the next portion; miss a day and the rest spreads over the days left in the cycle.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .listRowSeparator(.hidden)
        }
        .themedListRowBackground()

        Section {
            Picker("Revise", selection: $revisionScopeMode) {
                ForEach(RevisionScopeMode.allCases) { mode in
                    Text(mode.rawValue.localizedDisplay).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .listRowSeparator(.hidden)

            if revisionScopeMode == .juz {
                // Equals: the three shrink together, then stack, never one alone (Abu, 2026-12-10:
                // "it's chopped"). Equal columns, so the fit is judged by the widest.
                ShrinkTogether {
                    SummaryTileGrid(columns: 3, spacing: 8) { juzPresetButtons }
                } fallback: {
                    VStack(spacing: 8) { juzPresetButtons }
                }
                .padding(.vertical, 2)
                .listRowSeparator(.hidden)

                Picker("From", selection: $revisionJuzFrom) {
                    ForEach(1...30, id: \.self) { Text("Juz \($0)").tag($0) }
                }
                .pickerStyle(.menu)
                .font(.subheadline)
                .listRowSeparator(.hidden)
                .onChange(of: revisionJuzFrom) { from in
                    if revisionJuzTo < from { revisionJuzTo = from }
                }

                Picker("To", selection: $revisionJuzTo) {
                    ForEach(1...30, id: \.self) { Text("Juz \($0)").tag($0) }
                }
                .pickerStyle(.menu)
                .font(.subheadline)
                .listRowSeparator(.hidden)
                .onChange(of: revisionJuzTo) { to in
                    if revisionJuzFrom > to { revisionJuzFrom = to }
                }
            } else {
                NavigationLink(destination: RevisionSurahPicker(selection: $revisionSurahs)) {
                    HStack {
                        Label("Choose Surahs", systemImage: "list.bullet")
                        Spacer()
                        Text(revisionSurahs.isEmpty ? "None" : (revisionSurahs.count == 1 ? "1 surah" : "\(revisionSurahs.count) surahs"))
                            .foregroundColor(.secondary)
                    }
                }
                .listRowSeparator(.hidden)

                if !settings.favoriteSurahs.isEmpty, Set(settings.favoriteSurahs) != revisionSurahs {
                    Button {
                        settings.hapticFeedback()
                        revisionSurahs = Set(settings.favoriteSurahs)
                    } label: {
                        Label("Use Favorite Surahs", systemImage: "star.fill")
                            .foregroundColor(accent)
                    }
                    .listRowSeparator(.hidden)
                }
            }

            if refs.isEmpty {
                summaryLine(String(localized: "Pick at least one surah to revise."))
            } else {
                summaryLine(pages == 1
                    ? String(localized: "\(refs.count) ayahs across \(pages) page: \(QuranRevisionMath.scopeLabel(scope, quran: quranData.quran)).")
                    : String(localized: "\(refs.count) ayahs across \(pages) pages: \(QuranRevisionMath.scopeLabel(scope, quran: quranData.quran))."))
            }
        } header: {
            Text("REVISE")
        } footer: {
            Text("Ayahs are counted as revised when you read them in the app, in any mode, or when you mark them here.")
        }
        .themedListRowBackground()

        Section {
            HStack(spacing: 8) {
                cyclePresetButton(String(localized: "1 Week"), days: 7)
                cyclePresetButton(String(localized: "2 Weeks"), days: 14)
                cyclePresetButton(String(localized: "1 Month"), days: 30)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 2)
            .listRowSeparator(.hidden)

            Stepper(value: $revisionCycleDays, in: 1...90) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(revisionCycleDays == 1 ? "Every day" : "Every \(revisionCycleDays) days")
                        .monospacedDigit()

                    Text("one full pass through the set")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .listRowSeparator(.hidden)

            if !refs.isEmpty {
                summaryLine(revisionCycleDays == 1
                    ? String(localized: "About \(perDay) ayahs a day to go through it every \(revisionCycleDays) day.")
                    : String(localized: "About \(perDay) ayahs a day to go through it every \(revisionCycleDays) days."))
            }
        } header: {
            Text("CYCLE")
        }
        .themedListRowBackground()

        Section {
            Button {
                settings.hapticFeedback()
                startRevision()
            } label: {
                Text(editingRevision ? "Save Changes" : "Start Revision")
                    .font(.headline)
                    .foregroundColor(refs.isEmpty ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            .disabled(refs.isEmpty)
            .conditionalGlassEffect(useColor: 0.25)
            .listRowSeparator(.hidden)

            if editingRevision {
                Button {
                    settings.hapticFeedback()
                    withAnimation { editingRevision = false }
                } label: {
                    Text("Cancel")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .listRowSeparator(.hidden)
            }
        }
        .themedListRowBackground()
    }

    @ViewBuilder
    private var juzPresetButtons: some View {
        juzPresetButton(String(localized: "Juz 30"), from: 30)
        juzPresetButton(String(localized: "Juz 29 to 30"), from: 29)
        juzPresetButton(String(localized: "Juz 28 to 30"), from: 28)
    }

    private func juzPresetButton(_ label: String, from: Int) -> some View {
        Button {
            settings.hapticFeedback()
            revisionJuzFrom = from
            revisionJuzTo = 30
        } label: {
            Text(label.localizedDigits)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.accentChip)
    }

    private func cyclePresetButton(_ label: String, days: Int) -> some View {
        Button {
            settings.hapticFeedback()
            revisionCycleDays = days
        } label: {
            Text(label)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.accentChip)
    }

    private func startRevision() {
        let scope = revisionDraftScope
        guard !scope.isEmpty else { return }
        let today = Calendar.current.startOfDay(for: Date())

        if editingRevision, var plan = settings.quranRevisionPlan {
            // Adjusting keeps the cycle and its progress; marks outside a changed set are dropped.
            if plan.scope != scope {
                settings.pruneRevisionProgress(to: scope)
                plan.scope = scope
            }
            plan.cycleDays = revisionCycleDays
            // Still past its length with the days just chosen: they are counted from today, the marks kept.
            // "Adjust the cycle to give it more days" left a cycle 20 days old as overdue as it was, and past
            // 90 days no number helped (2026-12-26).
            if plan.daysOverdue() > 0 { plan.cycleStartDate = today }
            settings.quranRevisionPlan = plan
            withAnimation { editingRevision = false }
            rescheduleReminder()
            return
        }

        settings.resetRevisionProgress()
        withAnimation {
            settings.quranRevisionPlan = QuranRevisionPlan(
                scope: scope,
                cycleDays: revisionCycleDays,
                startDate: today,
                cycleStartDate: today,
                cyclesCompleted: 0,
                dayKey: QuranPlan.dayKey(for: Date()),
                dayStartRevised: 0,
                carriedToday: 0,
                history: [:]
            )
        }
        rescheduleReminder()
    }

    // MARK: Revision dashboard

    /// Today's numbers for the revision plan, computed once per render for the ring, the tiles and the
    /// reminder body. A stale dayKey (first render after midnight, before settle lands) reads as a
    /// fresh day.
    private struct RevisionProgress {
        let refs: [QuranRevisionMath.AyahRef]
        let scopeCount: Int
        let revised: Int
        let target: Int
        let doneToday: Int
        let leftToday: Int
        let span: QuranPlannerMath.TodaySpan?
    }

    private func revisionProgress(plan: QuranRevisionPlan) -> RevisionProgress {
        let refs = QuranRevisionMath.ayahs(in: plan.scope, quran: quranData.quran)
        let revised = settings.revisionRevisedCount
        let freshDay = plan.dayKey != QuranPlan.dayKey(for: Date())
        let dayStart = freshDay ? revised : min(plan.dayStartRevised, revised)
        let carried = freshDay ? 0 : plan.carriedToday
        let target = QuranRevisionMath.todayTarget(plan: plan, scopeCount: refs.count, dayStartRevised: dayStart)
        let doneToday = carried + max(0, revised - dayStart)
        let leftToday = max(0, target - doneToday)
        let span = leftToday > 0
            ? QuranRevisionMath.todaySpan(refs: refs, scope: plan.scope, settings: settings, count: leftToday)
            : nil
        return RevisionProgress(refs: refs, scopeCount: refs.count, revised: revised, target: target,
                                doneToday: doneToday, leftToday: leftToday, span: span)
    }

    /// Distinct mushaf pages of the ayahs today's span names: the next `leftToday` unrevised ayahs of
    /// the set, the walk `QuranRevisionMath.todaySpan` makes. First page to last overcounted a set with
    /// gaps (a surah list, or ayahs already revised out of order): the end of Al-Kahf through Al-Mulk
    /// read as "~259 pages".
    private func todayPages(_ progress: RevisionProgress) -> Int? {
        guard progress.span != nil else { return nil }
        let today = progress.refs.lazy
            .filter { !settings.isRevisionAyahRevised(surah: $0.surahID, ayah: $0.ayahID) }
            .prefix(max(1, progress.leftToday))
        let pages = QuranRevisionMath.pageCount(of: Array(today))
        return pages > 0 ? pages : nil
    }

    @ViewBuilder
    private func revisionDashboardSections(plan: QuranRevisionPlan) -> some View {
        let progress = revisionProgress(plan: plan)
        let setLabel = QuranRevisionMath.scopeLabel(plan.scope, quran: quranData.quran)

        Section(header: Text("TODAY")) {
            VStack(spacing: 14) {
                HStack(spacing: 16) {
                    PlannerRing(
                        progress: progress.target > 0 ? min(1, Double(progress.doneToday) / Double(progress.target)) : 1,
                        accent1: accent,
                        accent2: accent2
                    )
                    .frame(width: 64, height: 64)

                    VStack(alignment: .leading, spacing: 3) {
                        if progress.scopeCount == 0 {
                            Text("Nothing to revise")
                                .font(.title3.weight(.bold))

                            Text("The chosen set has no ayahs. Adjust it below.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if progress.doneToday >= progress.target {
                            Text("Done for today")
                                .font(.title3.weight(.bold))

                            Text("\(progress.doneToday) revised; anything more brings the cycle in early.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            HStack(alignment: .firstTextBaseline, spacing: 5) {
                                Text("\(progress.doneToday)")
                                    .font(.title.weight(.bold).monospacedDigit())
                                    .foregroundColor(accent)

                                Text("of \(progress.target) ayahs")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(.secondary)
                            }

                            if let span = progress.span {
                                Text(QuranPlannerMath.spanLabel(span))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    Spacer(minLength: 0)
                }

                weekStrip(history: plan.history, doneToday: progress.doneToday)
            }
            .padding(.vertical, 8)
            .listRowSeparator(.hidden)

            if progress.leftToday > 0, let span = progress.span {
                HStack(spacing: 10) {
                    actionTile(
                        title: String(localized: "Continue Revising"),
                        subtitle: String(localized: "from \(span.startDisplayName) \(span.startAyah)"),
                        symbol: "book.fill"
                    ) {
                        pendingRead = QuranPlannerPendingRead(surah: span.startSurahID, ayah: span.startAyah)
                        presentationMode.wrappedValue.dismiss()
                    }

                    actionTile(
                        title: String(localized: "Mark as Revised"),
                        subtitle: String(localized: "revised from memory"),
                        symbol: "checkmark.circle.fill"
                    ) {
                        withAnimation {
                            QuranRevisionMath.markNextUnrevisedAyahs(refs: progress.refs, settings: settings, count: progress.leftToday)
                        }
                        // Today's revision is done: a small win for the review prompt, asked about
                        // when the planner closes (AppReview.swift).
                        AppReviewManager.shared.bank(.small)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
                .listRowSeparator(.hidden)
            }
        }
        .themedListRowBackground()

        Section(header: Text("CYCLE")) {
            let overdue = plan.daysOverdue()
            if overdue > 0, progress.scopeCount > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.orange)

                    Text(overdue == 1
                         ? String(localized: "This cycle is \(overdue) day over. Finish what is left, or adjust the cycle to give it more days.")
                         : String(localized: "This cycle is \(overdue) days over. Finish what is left, or adjust the cycle to give it more days."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
                .listRowSeparator(.hidden)
            }

            revisionStatsGrid(plan: plan, progress: progress)
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)

            VStack(spacing: 6) {
                let percent = QuranData.wholePercent(progress.revised, of: progress.scopeCount)
                // The count drops under the line when the two miss one line, never the line shrunk
                // (Abu, 2026-12-10: "it's chopped").
                BesideOrBelow(spacing: 24) {
                    Text("\(percent)% of \(setLabel)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(accent)
                } value: {
                    Text("\(progress.revised)/\(progress.scopeCount)")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: Double(progress.revised), total: Double(max(progress.scopeCount, 1)))
                    .tint(accent)

                let pages = QuranRevisionMath.pageCount(of: progress.refs)
                Text("\(progress.scopeCount) ayahs · \(pages == 1 ? String(localized: "\(pages) page") : String(localized: "\(pages) pages")) · \(plan.cycleDays == 1 ? String(localized: "every \(plan.cycleDays) day") : String(localized: "every \(plan.cycleDays) days")) since \(Self.mediumDate.string(from: plan.startDate))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 2)
            }
            .padding(.vertical, 4)
            .listRowSeparator(.hidden)
        }
        .themedListRowBackground()

        revisionPagesSection(plan.scope)

        reminderSection

        revisionManageSection
    }

    // MARK: The pages

    @ViewBuilder
    private var khatmPagesSection: some View {
        let quran = quranData.quran
        if quran.count == 114 {
            Section {
                PlannerPages(kind: .read, atlas: PlannerPages.atlas(quran, key: "all") { _, _ in true },
                             share: PlannerPages.share(quran, holds: { _, _ in true }, done: { settings.isKhatmAyahComplete(surah: $0, ayah: $1) }), open: openPage)
            }
            .themedListRowBackground()
        }
    }

    @ViewBuilder
    private func revisionPagesSection(_ scope: QuranRevisionPlan.Scope) -> some View {
        let quran = quranData.quran
        if quran.count == 114, !scope.isEmpty {
            Section {
                PlannerPages(kind: .revised, atlas: PlannerPages.atlas(quran, key: "\(scope)", holds: scope.holds),
                             share: PlannerPages.share(quran, holds: scope.holds, done: { settings.isRevisionAyahRevised(surah: $0, ayah: $1) }), open: openPage)
            }
            .themedListRowBackground()
        }
    }

    /// Opens the reader on a page tapped in the picture, once the sheet is down.
    private func openPage(_ sheet: MushafAtlas.Sheet) {
        settings.hapticFeedback()
        pendingRead = QuranPlannerPendingRead(surah: sheet.firstSurah, ayah: sheet.firstAyah)
        presentationMode.wrappedValue.dismiss()
    }

    private func revisionStatsGrid(plan: QuranRevisionPlan, progress: RevisionProgress) -> some View {
        let streak = QuranPlannerMath.streak(history: plan.history, doneToday: progress.doneToday)
        let daysLeft = plan.daysLeftInCycle()
        let day = min(plan.cycleDay(), plan.cycleDays)

        return SummaryTileGrid(columns: 2) {
            statTile(value: String(localized: "Day \(day)"), unit: String(localized: "of \(plan.cycleDays)"),
                     label: String(localized: "Cycle \(plan.cyclesCompleted + 1)"), symbol: "arrow.triangle.2.circlepath")
            statTile(value: "\(daysLeft)", unit: daysLeft == 1 ? String(localized: "day") : String(localized: "days"),
                     label: String(localized: "Days Left"), symbol: "calendar")
            statTile(value: "\(streak)", unit: streak == 1 ? String(localized: "day") : String(localized: "days"),
                     label: String(localized: "Streak"), symbol: "flame.fill")
            statTile(value: "\(plan.cyclesCompleted)", unit: plan.cyclesCompleted == 1 ? String(localized: "pass") : String(localized: "passes"),
                     label: String(localized: "Completed"), symbol: "checkmark.seal.fill")
        }
    }

    private var revisionManageSection: some View {
        Section {
            Button {
                settings.hapticFeedback()
                if let plan = settings.quranRevisionPlan { prefillRevisionSetup(from: plan) }
                withAnimation { editingRevision = true }
            } label: {
                Label("Adjust Revision", systemImage: "slider.horizontal.3")
                    .foregroundColor(accent)
            }

            Button(role: .destructive) {
                settings.hapticFeedback()
                showingEndRevisionConfirmation = true
            } label: {
                Label("End Revision", systemImage: "xmark.circle")
            }
            .confirmationDialog(
                "End this revision plan?",
                isPresented: $showingEndRevisionConfirmation,
                titleVisibility: .visible
            ) {
                Button("End Revision", role: .destructive) {
                    withAnimation { settings.quranRevisionPlan = nil }
                    settings.resetRevisionProgress()
                    reminderAfterPlanChange()
                }
            } message: {
                Text("The set and this cycle's progress are removed. Khatm marks are not touched.")
            }
        } footer: {
            Text("An ayah of the set counts as revised when you read it in the app, in any mode, or when you mark it here. Once the whole set is done, the next cycle starts from the top.")
        }
        .themedListRowBackground()
    }

    // MARK: Dashboard

    @ViewBuilder
    private func dashboardSections(plan: QuranPlan) -> some View {
        let todayKey = QuranPlan.dayKey(for: Date())
        // Stale dayKey (first render after midnight, before settle lands): treat the day as fresh.
        let dayStart = plan.dayKey == todayKey ? min(plan.dayStartCompleted, totalCompleted) : totalCompleted
        let target = QuranPlannerMath.todayTarget(plan: plan, totalAyahs: totalAyahs, dayStartCompleted: dayStart)
        let doneToday = max(0, totalCompleted - dayStart)
        let leftToday = max(0, target - doneToday)
        // One walk serves the label and both buttons (same frontier) - different `count` values would
        // thrash the single-entry span memo on every render.
        let span = leftToday > 0 ? QuranPlannerMath.todaySpan(quran: quranData.quran, settings: settings, count: leftToday) : nil

        Section(header: Text("TODAY")) {
            VStack(spacing: 14) {
                HStack(spacing: 16) {
                    PlannerRing(
                        progress: target > 0 ? min(1, Double(doneToday) / Double(target)) : 1,
                        accent1: accent,
                        accent2: accent2
                    )
                    .frame(width: 64, height: 64)

                    VStack(alignment: .leading, spacing: 3) {
                        if doneToday >= target {
                            Text("Done for today")
                                .font(.title3.weight(.bold))

                            Text("\(doneToday) read; anything more is a head start on tomorrow.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            HStack(alignment: .firstTextBaseline, spacing: 5) {
                                Text("\(doneToday)")
                                    .font(.title.weight(.bold).monospacedDigit())
                                    .foregroundColor(accent)

                                Text("of \(target) ayahs")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(.secondary)
                            }

                            if let span {
                                Text(QuranPlannerMath.spanLabel(span))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    Spacer(minLength: 0)
                }

                weekStrip(history: plan.history, doneToday: doneToday)
            }
            .padding(.vertical, 8)
            .listRowSeparator(.hidden)

            if leftToday > 0, let span {
                HStack(spacing: 10) {
                    actionTile(
                        title: String(localized: "Continue Reading"),
                        subtitle: String(localized: "from \(span.startDisplayName) \(span.startAyah)"),
                        symbol: "book.fill"
                    ) {
                        pendingRead = QuranPlannerPendingRead(surah: span.startSurahID, ayah: span.startAyah)
                        presentationMode.wrappedValue.dismiss()
                    }

                    actionTile(
                        title: String(localized: "Mark as Read"),
                        subtitle: String(localized: "read outside the app"),
                        symbol: "checkmark.circle.fill"
                    ) {
                        withAnimation {
                            QuranPlannerMath.markNextUnreadAyahs(quran: quranData.quran, settings: settings, count: leftToday)
                        }
                        // Today's reading is done: a small win for the review prompt, asked about
                        // when the planner closes (AppReview.swift).
                        AppReviewManager.shared.bank(.small)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
                .listRowSeparator(.hidden)
            }
        }
        .themedListRowBackground()

        Section(header: Text("PLAN")) {
            if let end = plan.endDate, Calendar.current.startOfDay(for: end) < Calendar.current.startOfDay(for: Date()) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.orange)

                    Text("Your finish date has passed. Adjust the goal to spread what's left over more days.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
                .listRowSeparator(.hidden)
            }

            statsGrid(plan: plan, doneToday: doneToday)
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)

            VStack(spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    let percent = QuranData.wholePercent(totalCompleted, of: totalAyahs)
                    Text("\(percent)% of the Quran")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(accent)

                    Spacer()

                    Text("\(totalCompleted)/\(totalAyahs)")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: Double(totalCompleted), total: Double(max(totalAyahs, 1)))
                    .tint(accent)

                let elapsed = QuranPlannerMath.daysElapsed(since: plan.startDate) + 1
                let readSinceStart = max(0, totalCompleted - plan.startCompleted)
                Text("\(readSinceStart) ayahs since \(Self.mediumDate.string(from: plan.startDate)) · \(elapsed == 1 ? String(localized: "\(elapsed) day") : String(localized: "\(elapsed) days"))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 2)
            }
            .padding(.vertical, 4)
            .listRowSeparator(.hidden)

            KhatmRoad(plan: plan, totalAyahs: totalAyahs, completed: totalCompleted, doneToday: doneToday)
                .listRowSeparator(.hidden)
        }
        .themedListRowBackground()

        khatmPagesSection

        reminderSection

        manageSection
    }

    // MARK: Daily reminder

    /// Toggle + time picker for the repeating daily reminder. Only rendered while a plan is active
    /// (this lives in `dashboardSections`), so there is never a reminder without a plan behind it.
    private var reminderSection: some View {
        Section {
            SettingsToggle(String(localized: "Daily Reminder"), isOn: reminderToggleBinding)
                .listRowSeparator(.hidden)
                // On the toggle, not the Section: a modifier on a Section inside a List is applied to
                // each of its rows, so one `.alert` became two presentation bridges bound to one Bool,
                // and UIKit's refusal of the second dismissed the first (2026-09-22, the sheet-closes-
                // itself bug; see `AskAISearchSection`).
                // A dialog, not an alert (Abu, 2026-09-23: "I don't like alerts, let's stick to
                // confirmation dialogs everywhere"). The two text-entry alerts left in the app -
                // Rename Profile and Go to Page - must stay alerts: a confirmationDialog silently
                // DROPS a TextField placed in it.
                .confirmationDialog("Notifications Off", isPresented: $showingReminderDeniedAlert, titleVisibility: .visible) {
                    Button("Open Settings") {
                        settings.hapticFeedback()
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    Button("Cancel", role: .cancel) { }
                } message: {
                    Text("Notifications are turned off for this app. Allow them in Settings to get a daily reading reminder.")
                }

            // On while Allow Notifications is off: the reminder is kept and held (`QuranPlannerReminder.add`)
            // until that switch comes back on (`rearmIfKept`). The Sunnah Reminders screen's bell.slash
            // caption, worded for this one reminder.
            if reminderEnabled && !adhanSettings.notificationsEnabled {
                Label("Allow Notifications is off in Notification Settings, so this reminder cannot arrive until it is on.", systemImage: "bell.slash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowSeparator(.hidden)
            }

            if reminderEnabled {
                DatePicker(
                    "Time",
                    selection: reminderTimeBinding,
                    displayedComponents: .hourAndMinute
                )
                .environment(\.locale, ClockFormat.locale)
                .font(.subheadline)
                .listRowSeparator(.hidden)
            }
        } header: {
            Text("REMINDER")
        } footer: {
            Text("A daily notification at the chosen time with your reading amount. It re-schedules whenever the goal or time changes, and stops when the plan ends.")
        }
        .themedListRowBackground()
    }

    /// Enabling routes through notification authorization first: the toggle only lands in the ON
    /// position once permission is actually granted; a denial bounces it back and points at Settings.
    private var reminderToggleBinding: Binding<Bool> {
        Binding(
            get: { reminderEnabled },
            set: { enabled in
                guard enabled else {
                    reminderEnabled = false
                    QuranPlannerReminder.cancel()
                    return
                }
                Task { @MainActor in
                    // With the app's own Allow Notifications off the system is never asked (the request
                    // reports false before any prompt), so the iOS "Allow them in Settings" dialog named
                    // the wrong switch. The choice is kept instead, as every reminder keeps it while that
                    // switch is off: `add` holds the request and `rearmIfKept` adds it when it comes on.
                    var allowed = true
                    if settings.notificationsEnabled {
                        allowed = await settings.requestNotificationAuthorization()
                    }
                    if allowed {
                        withAnimation { reminderEnabled = true }
                        rescheduleReminder()
                    } else {
                        withAnimation { reminderEnabled = false }
                        showingReminderDeniedAlert = true
                    }
                }
            }
        )
    }

    /// The stored minutes-past-midnight as a Date for `DatePicker`, and back.
    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                let startOfDay = Calendar.current.startOfDay(for: Date())
                // By the hour and minute on the clock, not as minutes added to midnight: on the day the
                // clocks change the picker showed the reminder an hour off its real time (2026-12-25).
                let minutes = min(max(reminderMinutes, 0), 1439)
                return Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: startOfDay)
                    ?? Calendar.current.date(byAdding: .minute, value: minutes, to: startOfDay) ?? startOfDay
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                reminderMinutes = (components.hour ?? 18) * 60 + (components.minute ?? 0)
                rescheduleReminder()
            }
        )
    }

    /// Replaces (never stacks: stable identifier) the pending reminder with one matching each running
    /// plan's current pace and the chosen time. No-op cancel when the reminder is off or no plan runs.
    private func rescheduleReminder() {
        guard reminderEnabled else {
            QuranPlannerReminder.cancel()
            return
        }
        var khatmLine: QuranPlannerReminder.KhatmLine?
        if let plan = settings.quranPlan, plan.completedDate == nil {
            var target: Int?
            if totalAyahs > 0 {
                let todayKey = QuranPlan.dayKey(for: Date())
                let dayStart = plan.dayKey == todayKey ? min(plan.dayStartCompleted, totalCompleted) : totalCompleted
                target = QuranPlannerMath.todayTarget(plan: plan, totalAyahs: totalAyahs, dayStartCompleted: dayStart)
            }
            khatmLine = QuranPlannerReminder.KhatmLine(plan: plan, todayTarget: target, pagesEquivalent: target.map(pagesEquivalent))
        }
        var revisionLine: QuranPlannerReminder.RevisionLine?
        if let plan = settings.quranRevisionPlan {
            let progress = revisionProgress(plan: plan)
            revisionLine = QuranPlannerReminder.RevisionLine(
                todayTarget: progress.target,
                pages: todayPages(progress),
                setLabel: QuranRevisionMath.scopeLabel(plan.scope, quran: quranData.quran)
            )
        }
        QuranPlannerReminder.schedule(minutes: reminderMinutes, khatm: khatmLine, revision: revisionLine)
    }

    /// After a plan ends: the reminder stays for a plan still running, and switches off with the last.
    private func reminderAfterPlanChange() {
        let khatmRunning = settings.quranPlan.map { $0.completedDate == nil } ?? false
        if khatmRunning || settings.quranRevisionPlan != nil {
            rescheduleReminder()
        } else {
            reminderEnabled = false
            QuranPlannerReminder.cancel()
        }
    }

    /// Four stat tiles in the Prayer Tracker's visual language - the two features should feel like
    /// siblings.
    private func statsGrid(plan: QuranPlan, doneToday: Int) -> some View {
        let streak = QuranPlannerMath.streak(plan: plan, doneToday: doneToday)

        // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
        // each self-sizing pass, which iOS 26 traps on.
        return SummaryTileGrid(columns: 2) {
            if let end = plan.endDate {
                let daysLeft = QuranPlannerMath.daysLeft(until: end)
                statTile(value: "\(daysLeft)", unit: daysLeft == 1 ? String(localized: "day") : String(localized: "days"),
                         label: String(localized: "Days Left"), symbol: "calendar")
                statTile(value: Self.shortDate.string(from: end), unit: "",
                         label: String(localized: "Finish By"), symbol: "flag.checkered")
            } else if let perDay = plan.ayahsPerDay {
                statTile(value: "\(perDay)", unit: String(localized: "ayahs"),
                         label: String(localized: "Daily Amount"), symbol: "book")
                statTile(
                    value: QuranPlannerMath.projectedFinish(plan: plan, remaining: max(0, totalAyahs - totalCompleted), doneToday: doneToday)
                        .map { Self.shortDate.string(from: $0) } ?? "-",
                    unit: "",
                    label: String(localized: "Projected"), symbol: "flag.checkered"
                )
            }

            statTile(value: "\(streak)", unit: streak == 1 ? String(localized: "day") : String(localized: "days"),
                     label: String(localized: "Streak"), symbol: "flame.fill")

            if let delta = QuranPlannerMath.paceDelta(plan: plan, totalAyahs: totalAyahs, totalCompleted: totalCompleted) {
                if delta >= -5 && delta <= 5 {
                    statTile(value: String(localized: "On track"), unit: "", label: String(localized: "Pace"), symbol: "checkmark.circle.fill")
                } else if delta > 0 {
                    statTile(value: "+\(delta)", unit: String(localized: "ayahs"), label: String(localized: "Ahead"), symbol: "hare.fill")
                } else {
                    statTile(value: "\(delta)", unit: String(localized: "ayahs"), label: String(localized: "Behind"), symbol: "tortoise.fill")
                }
            } else {
                statTile(value: "\(doneToday)", unit: String(localized: "ayahs"), label: String(localized: "Read Today"), symbol: "text.book.closed.fill")
            }
        }
    }

    private func statTile(value: String, unit: String, label: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.caption)
                    .foregroundColor(accent2)

                // The tiles are equals, one height a row: a second line rather than a shrink
                // beside a shorter neighbour (Abu, 2026-12-10: "it's chopped").
                Text(label.localizedUppercase)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value.localizedDigits)
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundColor(.primary)
                    .lineLimit(2)

                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        // As tall as its row, whichever tile's unit wraps.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .contentSurface(rectangle: true)
    }

    private func actionTile(title: String, subtitle: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundColor(accent)

                // The pair are equals, one height: a second line rather than a shrink (Abu,
                // 2026-12-10: "it's chopped").
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.primary)
                    .lineLimit(2)

                Text(subtitle)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contentSurface(rectangle: true)
    }

    /// The last 7 days as mini bars - a glanceable "did I keep up this week".
    private func weekStrip(history: [String: Int]?, doneToday: Int) -> some View {
        let days = QuranPlannerMath.lastSevenDays(history: history, doneToday: doneToday)
        let peak = max(1, days.map(\.count).max() ?? 1)

        return HStack(alignment: .bottom, spacing: 10) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(day.count > 0 ? accent.opacity(day.isToday ? 1 : 0.6) : Color.secondary.opacity(0.16))
                        .frame(height: day.count > 0 ? max(6, 28 * CGFloat(day.count) / CGFloat(peak)) : 4)
                        .frame(maxWidth: .infinity)

                    Text(day.label)
                        .font(.system(size: 9, weight: day.isToday ? .bold : .regular))
                        .foregroundColor(day.isToday ? accent : .secondary)
                }
                .accessibilityLabel("\(day.label): \(day.count) ayahs")
            }
        }
        .frame(height: 44, alignment: .bottom)
    }

    private var manageSection: some View {
        Section {
            Button {
                settings.hapticFeedback()
                if let plan = settings.quranPlan { prefillSetup(from: plan) }
                withAnimation { editingGoal = true }
            } label: {
                Label("Adjust Goal", systemImage: "slider.horizontal.3")
                    .foregroundColor(accent)
            }

            Button(role: .destructive) {
                settings.hapticFeedback()
                showingEndPlanConfirmation = true
            } label: {
                Label("End Plan", systemImage: "xmark.circle")
            }
            .confirmationDialog(
                "End this plan?",
                isPresented: $showingEndPlanConfirmation,
                titleVisibility: .visible
            ) {
                Button("End Plan", role: .destructive) {
                    withAnimation { settings.quranPlan = nil }
                    reminderAfterPlanChange()
                }
            } message: {
                Text("Your khatm progress is kept; only the goal and daily amounts are removed.")
            }
        } footer: {
            Text("Progress comes from khatm marking: ayahs are marked as you read in the app, and you can review or reset them in Khatm mode on the Quran tab.")
        }
        .themedListRowBackground()
    }

    // MARK: Completed

    @ViewBuilder
    private func completedSections(plan: QuranPlan) -> some View {
        Section {
            VStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(
                        LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .frame(width: 76, height: 76)
                    .contentSurface(circle: true)

                Text("Khatm Complete")
                    .font(.title2.weight(.bold))

                // To the day it was finished, not to today: the count went on growing after the finish, a
                // 30-day khatm read "over 51 days" three weeks later (2026-12-25).
                let days = QuranPlannerMath.daysElapsed(since: plan.startDate, to: plan.completedDate ?? Date()) + 1
                Text(days == 1
                    ? String(localized: "Alhamdulillah, you finished the Quran over \(days) day. May Allah accept it and make it a witness for you.")
                    : String(localized: "Alhamdulillah, you finished the Quran over \(days) days. May Allah accept it and make it a witness for you."))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .listRowSeparator(.hidden)
        }
        .themedListRowBackground()

        Section {
            Button {
                settings.hapticFeedback()
                showingRestartConfirmation = true
            } label: {
                Label("Start a New Khatm", systemImage: "arrow.counterclockwise")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(accent)
            }
            .confirmationDialog(
                "Start a new khatm?",
                isPresented: $showingRestartConfirmation,
                titleVisibility: .visible
            ) {
                Button("Reset Progress and Start Again", role: .destructive) {
                    withAnimation {
                        settings.resetAllKhatmProgress()
                        settings.quranPlan = nil
                        editingGoal = false
                    }
                    // The switch stays for the plan about to be made: starting again turned the daily reminder off
                    // without a word (2026-12-26). With no plan running this only cancels.
                    rescheduleReminder()
                }
            } message: {
                Text("This resets khatm progress to zero so a fresh plan can begin.")
            }

            Button(role: .destructive) {
                settings.hapticFeedback()
                showingEndPlanConfirmation = true
            } label: {
                Label("End Plan", systemImage: "xmark.circle")
            }
            // As the running plan's button asks: the dates and the days of the finished khatm go with it (2026-12-26).
            .confirmationDialog(
                "End this plan?",
                isPresented: $showingEndPlanConfirmation,
                titleVisibility: .visible
            ) {
                Button("End Plan", role: .destructive) {
                    withAnimation { settings.quranPlan = nil }
                    reminderAfterPlanChange()
                }
            } message: {
                Text("Your khatm progress is kept; only the goal and daily amounts are removed.")
            }
        } footer: {
            Text("Ending the plan keeps your completed khatm progress.")
        }
        .themedListRowBackground()
    }

    private static let mediumDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter
    }()

    private static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("MMM d")
        return formatter
    }()
}
#endif
