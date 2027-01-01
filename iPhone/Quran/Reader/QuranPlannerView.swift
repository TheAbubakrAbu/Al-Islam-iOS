#if os(iOS)
import SwiftUI
import UserNotifications

// The Quran Planner: set a finish goal ("finish in 2 months") and each day hands out what to read, by
// name and page (`PlannerPortion`), worked out from what is ACTUALLY left - miss a day and the days
// after it grow to absorb it, read ahead and they shrink. Progress is the khatm store itself: ayahs
// auto-mark as you read in the app (or are ticked here, by surah, page or juz, for reading done
// elsewhere), so the plan advances without any separate check-in. Lives behind the calendar button in the Quran tab's leading toolbar.
//
// Since 2026-10-12 the sheet holds a second plan beside the khatm: the Revision plan
// (QuranRevisionPlan.swift), a set the reader knows gone through every N days, with its own per-cycle
// progress. The two share the sheet (a Khatm | Revision picker), the Today list, the tiles and the one
// daily reminder (PlannerReminder.swift), which names what each running plan asks for that day.

// MARK: - Model

struct QuranPlan: Codable, Equatable {
    /// The day the plan began (start-of-day; drives pace/average stats).
    var startDate: Date
    /// Date-goal mode: the day the khatm should be finished, inclusive. nil = fixed-pace mode.
    var endDate: Date?
    /// Fixed-pace mode, as plans held it before 2026-12-29: ayahs per day. Still written beside `pagesPerDay`, for a
    /// phone on an older version that shares the plan. nil = date-goal mode.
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
    /// Each tap of "Mark as Read", so it can be taken back (`PlannerMark`).
    var marks: [PlannerMark]?
    /// Fixed-pace mode: pages per day.
    var pagesPerDay: Int?
    /// The pages read when the plan began (`KhatmLength`).
    var startPages: Double?
    /// What today asks for.
    var portion: PlannerPortion?
    /// The ayah it begins at (`Settings.revisionKey`), to An-Nas and then from Al-Fatihah up to there. Nil is the first
    /// one not read yet, which every plan saved before 2027 is.
    var start: Int?

    var isPastItsDate: Bool {
        endDate.map { Calendar.current.startOfDay(for: $0) < Calendar.current.startOfDay(for: Date()) } ?? false
    }

    /// The fixed pace in pages, whichever way it was chosen.
    var dailyPages: Double {
        pagesPerDay.map(Double.init) ?? Double(ayahsPerDay ?? 100) * Double(PlannerBook.pages) / 6236
    }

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

    /// Both plans brought up to date: the day, what it asks for, and a plan or a cycle that is finished.
    @MainActor
    func settlePlanner() {
        let quran = QuranData.shared.quran
        settleQuranPlan(totalCompleted: khatmCompletedAyahCount, totalAyahs: QuranPlannerMath.totalAyahs(quran: quran))
        settleQuranRevisionPlan(quran: quran)
    }

    /// Rolls the plan's "today" forward when a new day has begun, so "read today" restarts at zero, and
    /// hands out the new day's portion. Also stamps completion (once) when the khatm total reaches the
    /// full Quran. Safe to call from onAppear/onReceive as often as needed - it only writes when
    /// something actually changed.
    @MainActor
    func settleQuranPlan(totalCompleted: Int, totalAyahs: Int) {
        guard var plan = quranPlan else { return }
        let quran = QuranData.shared.quran
        var changed = false, remake = false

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
        // The day's portion moves to the first ayah that is unread again.
        if plan.dayStartCompleted > totalCompleted { plan.dayStartCompleted = totalCompleted; changed = true; remake = true }
        if plan.startCompleted > totalCompleted { plan.startCompleted = totalCompleted; plan.startPages = nil; changed = true }
        if plan.startPages == nil, quran.count == 114 { plan.startPages = KhatmLength.of(plan, quran: quran).begun; changed = true }

        if totalAyahs > 0, totalCompleted >= totalAyahs {
            if plan.completedDate == nil {
                plan.completedDate = Date()
                changed = true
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
        guard plan.completedDate == nil, quran.count == 114 else { return }
        if plan.portion?.day != todayKey { PlannerKind.khatm.beginPortion(quran) } else if remake { PlannerKind.khatm.remakePortion(quran) }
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

    private static var spanCache: (khatmRevision: Int, count: Int, start: Int?, span: TodaySpan?)?

    /// The next `count` unread ayahs in mushaf order, starting at the first gap in khatm progress, or where the plan that
    /// is running began.
    /// Memoized on (khatm revision, count): the walk is ~6k set lookups and callers render often. The
    /// key was the khatm TOTAL, so marking one ayah and unmarking another kept a stale span (F10).
    static func todaySpan(quran: [Surah], settings: Settings, count: Int) -> TodaySpan? {
        settings.ensureKhatmCacheLoaded()
        let khatmRevision = settings.khatmRevision, start = PlannerKind.khatm.isRunning ? settings.quranPlan?.start : nil
        if let cached = spanCache, cached.khatmRevision == khatmRevision, cached.count == count, cached.start == start {
            return cached.span
        }
        if start != nil {
            let next = PlannerKind.khatm.left(quran).prefix(max(1, count))
            let span = next.first.flatMap { first in
                next.last.map { last in
                    TodaySpan(startSurahID: first.surahID, startSurahName: first.surahName, startAyah: first.ayahID, startPage: first.page,
                              endSurahID: last.surahID, endSurahName: last.surahName, endAyah: last.ayahID, endPage: last.page)
                }
            }
            spanCache = (khatmRevision, count, start, span)
            return span
        }

        var remaining = max(1, count)
        var first: (surah: Surah, ayah: Ayah)?
        var last: (surah: Surah, ayah: Ayah)?

        outer: for surah in quran {
            for ayah in surah.ayahs where ayah.existsInQiraah(nil, surahID: surah.id) {
                guard !settings.isKhatmAyahComplete(surah: surah.id, ayah: ayah.id) else { continue }
                if first == nil { first = (surah, ayah) }
                last = (surah, ayah)
                remaining -= 1
                if remaining <= 0 { break outer }
            }
        }

        var span: TodaySpan?
        if let first, let last {
            span = TodaySpan(
                startSurahID: first.surah.id,
                startSurahName: first.surah.nameTransliteration,
                startAyah: first.ayah.id,
                startPage: first.ayah.page,
                endSurahID: last.surah.id,
                endSurahName: last.surah.nameTransliteration,
                endAyah: last.ayah.id,
                endPage: last.ayah.page
            )
        }
        spanCache = (khatmRevision, count, nil, span)
        return span
    }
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

    let openReader: PlannerRead
    /// The planner stays mounted (its settle hooks below stamp a finished plan, which is
    /// what the planner DOES, so they must keep running) but draws no button; the Quran tab's More menu
    /// opens it through `presentRequest`.
    var hidesButton = false
    var presentRequest: Binding<Bool> = .constant(false)

    @State private var showingPlanner = false
    @State private var pendingRead: QuranPlannerPendingRead?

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
            #if DEBUG
            PlannerDemo.seedIfAsked(quranData.quran)
            #endif
            settings.settlePlanner()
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
            settings.settlePlanner()
            QuranPlannerReminder.refreshSoon()
        }
        // The app left: what was just read or ticked is out of the reminder before it can ring.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            settings.settlePlanner()
            QuranPlannerReminder.refresh()
        }
        // Completion stamping right when the final ayah is marked (settle no-ops otherwise). Async
        // hop: settle may write settings, which must not publish from inside a view update.
        .onReceive(settings.objectWillChange) { _ in
            DispatchQueue.main.async {
                #if DEBUG
                PlannerDemo.seedIfAsked(quranData.quran)
                #endif
                settings.settlePlanner()
                QuranPlannerReminder.refreshSoon()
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

// MARK: - Full planner sheet

/// Khatm or Revision; today; the whole Quran on a map; the next three days; then doors to everything else (Abu,
/// 2027-01-01). With no plan, the page that makes one.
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

    @State private var showingEndConfirmation = false
    @State private var showingRestartConfirmation = false

    /// The two plans run side by side. Chosen once on appear: the revision when it is the only one running.
    enum PlannerTab: String, CaseIterable, Identifiable {
        case khatm = "Khatm"
        case revision = "Revision"
        var id: String { rawValue }
    }
    @State private var plannerTab: PlannerTab = .khatm
    @State private var didChooseTab = false

    @AppStorage(QuranPlannerReminder.enabledKey) private var reminderEnabled = false
    @AppStorage(QuranPlannerReminder.minutesKey) private var reminderMinutes = QuranPlannerReminder.defaultMinutes

    private var accent: Color { settings.accentColor.color }
    private var accent2: Color { settings.accentColor.accent2 }

    /// Opens the reader, once the sheet is down.
    private func read(_ surah: Int, _ ayah: Int) {
        pendingRead = QuranPlannerPendingRead(surah: surah, ayah: ayah)
        presentationMode.wrappedValue.dismiss()
    }

    var body: some View {
        SheetNavigationContainer {
            List {
                if !settings.isHafsDisplay {
                    riwayahNotice
                } else {
                    planTabPicker
                    if plannerTab == .revision {
                        if let plan = settings.quranRevisionPlan {
                            dashboard(.revision, notice: revisionNotice(plan))
                        } else {
                            PlannerRevisionSetup(isAdjusting: false) { }
                        }
                    } else if let plan = settings.quranPlan {
                        let total = QuranPlannerMath.totalAyahs(quran: quranData.quran)
                        if plan.completedDate != nil || (total > 0 && settings.khatmCompletedAyahCount >= total) {
                            completedSections(plan: plan)
                        } else {
                            dashboard(.khatm, notice: khatmNotice(plan))
                        }
                    } else {
                        PlannerKhatmSetup(isAdjusting: false) { }
                    }
                }
            }
            .applyConditionalListStyle()
            // A plan begun or ended is another page, so it opens at its top. Start is the last button of its page, and
            // the plan it began used to open scrolled past Today, with only its foot in view.
            .id([settings.quranPlan == nil, settings.quranRevisionPlan == nil])
            .navigationTitle("Quran Planner")
            .sheetDismissToolbar()
        }
        .onAppear {
            settings.settlePlanner()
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
            // Unconditionally: with the switch off it cancels, which clears a request a Reset or an
            // iCloud restore turned the switch off under without cancelling.
            QuranPlannerReminder.refresh()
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

    // MARK: A plan that is running

    @ViewBuilder
    private func dashboard(_ kind: PlannerKind, notice: String?) -> some View {
        let quran = quranData.quran
        if let today = PlannerToday(kind, quran: quran) {
            PlannerTodaySection(kind: kind, today: today, notice: notice, read: read)
            // Past its date, the one thing to do about it is right there and not at the foot of the page.
            if kind == .khatm, settings.quranPlan?.isPastItsDate == true {
                Section { adjustDoor(kind, title: String(localized: "Choose a New Date")) }
                    .themedListRowBackground()
            }
            if quran.count == 114 {
                let content = PlannerMapContent(kind, quran: quran)
                Section {
                    PlannerMap(content: content, title: kind == .khatm ? String(localized: "The Whole Quran") : String(localized: "This Cycle"), kind: kind)
                }
                .themedListRowBackground()
                PlannerComingSection(kind: kind, isTodayDone: today.isDone)
                doors(kind, content: content)
            }
        }
        endSection(kind)
    }

    /// Behind its date, or past it.
    private func khatmNotice(_ plan: QuranPlan) -> String? {
        guard let end = plan.endDate else { return nil }
        if plan.isPastItsDate { return String(localized: "Your finish date, \(PlannerWords.date(end)), has passed.") }
        guard let today = PlannerToday(.khatm, quran: quranData.quran), !today.isDone else { return nil }
        let behind = Int((-PlannerProgressPage.daysAhead(plan, quran: quranData.quran)).rounded())
        guard behind > 0 else { return nil }
        let pace = PlannerWords.pageTotal(PlannerWords.pageCount(today.refs))
        return behind == 1 ? String(localized: "\(behind) day behind. Read \(pace) today to finish by \(PlannerWords.date(end)).")
            : String(localized: "\(behind) days behind. Read \(pace) today to finish by \(PlannerWords.date(end)).")
    }

    private func revisionNotice(_ plan: QuranRevisionPlan) -> String? {
        let overdue = plan.daysOverdue()
        guard overdue > 0 else { return nil }
        return overdue == 1 ? String(localized: "This cycle is \(overdue) day over. Finish what is left, or adjust the cycle to give it more days.")
            : String(localized: "This cycle is \(overdue) days over. Finish what is left, or adjust the cycle to give it more days.")
    }

    // MARK: Doors

    private func doors(_ kind: PlannerKind, content: PlannerMapContent) -> some View {
        Section {
            NavigationLink(destination: LazyDestination { PlannerProgressPage(kind: kind, read: read) }) {
                SettingsRowLabel(title: String(localized: "Progress"), systemImage: "chart.line.uptrend.xyaxis", value: PlannerProgressPage.standing(kind, quran: quranData.quran))
            }
            .accessibilityIdentifier("plannerProgress")

            NavigationLink(destination: LazyDestination { PlannerDonePage(kind: kind) }) {
                SettingsRowLabel(title: kind == .khatm ? String(localized: "What You Have Read") : String(localized: "What You Have Revised"), systemImage: "checklist",
                                 value: PlannerWords.pageTotal(content.pagesRead))
            }
            .accessibilityIdentifier("plannerDonePage")

            NavigationLink(destination: LazyDestination { PlannerReminderPage() }) {
                SettingsRowLabel(title: String(localized: "Reminder"), systemImage: "bell.badge.fill",
                                 value: reminderEnabled ? ClockFormat.string(QuranPlannerReminder.clock($reminderMinutes).wrappedValue) : String(localized: "Off"))
            }
            .accessibilityIdentifier("plannerReminder")

            adjustDoor(kind, title: kind == .khatm ? String(localized: "Adjust Plan") : String(localized: "Adjust Revision"))
        }
        .themedListRowBackground()
    }

    private func adjustDoor(_ kind: PlannerKind, title: String) -> some View {
        NavigationLink(destination: LazyDestination { PlannerAdjustPage(kind: kind) }) {
            SettingsRowLabel(title: title, systemImage: "slider.horizontal.3")
        }
        .accessibilityIdentifier("plannerAdjust")
    }

    private func endSection(_ kind: PlannerKind) -> some View {
        Section {
            Button(role: .destructive) {
                settings.hapticFeedback()
                showingEndConfirmation = true
            } label: {
                SettingsActionLabel(title: kind == .khatm ? String(localized: "End Plan") : String(localized: "End Revision"), systemImage: "xmark.circle", tint: .red)
            }
            .confirmationDialog(kind == .khatm ? "End this plan?" : "End this revision plan?", isPresented: $showingEndConfirmation, titleVisibility: .visible) {
                Button(kind == .khatm ? "End Plan" : "End Revision", role: .destructive) { end(kind) }
            } message: {
                Text(kind == .khatm ? "Your khatm progress is kept; only the goal and daily amounts are removed."
                     : "The set and this cycle's progress are removed. Khatm marks are not touched.")
            }
        }
        .themedListRowBackground()
    }

    private func end(_ kind: PlannerKind) {
        withAnimation {
            if kind == .khatm { settings.quranPlan = nil } else { settings.quranRevisionPlan = nil }
        }
        if kind == .revision { settings.resetRevisionProgress() }
        // The reminder stays for a plan still running, and switches off with the last.
        if !PlannerKind.allCases.contains(where: \.isRunning) { reminderEnabled = false }
        QuranPlannerReminder.refresh()
    }

    // MARK: Completed

    @ViewBuilder
    private func completedSections(plan: QuranPlan) -> some View {
        Section {
            VStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing))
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

                if let taken = PlannerDaysTaken(plan: plan, today: max(0, settings.khatmCompletedAyahCount - plan.dayStartCompleted)) {
                    taken.padding(.top, 6)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .listRowSeparator(.hidden)
        }
        .themedListRowBackground()

        if quranData.quran.count == 114 {
            Section { PlannerMap(content: PlannerMapContent(.khatm, quran: quranData.quran)) }
                .themedListRowBackground()
        }

        Section {
            Button {
                settings.hapticFeedback()
                showingRestartConfirmation = true
            } label: {
                SettingsActionLabel(title: String(localized: "Start a New Khatm"), systemImage: "arrow.counterclockwise")
            }
            .confirmationDialog("Start a new khatm?", isPresented: $showingRestartConfirmation, titleVisibility: .visible) {
                Button("Reset Progress and Start Again", role: .destructive) {
                    withAnimation {
                        settings.resetAllKhatmProgress()
                        settings.quranPlan = nil
                    }
                    // The switch stays for the plan about to be made: starting again turned the daily reminder off
                    // without a word (2026-12-26). With no plan running this only cancels.
                    QuranPlannerReminder.refresh()
                }
            } message: {
                Text("This resets khatm progress to zero so a fresh plan can begin.")
            }
        } footer: {
            Text("Ending the plan keeps your completed khatm progress.")
        }
        .themedListRowBackground()

        endSection(.khatm)
    }
}

// MARK: - Adjust Plan

/// The page a plan was made on, filled in with the plan that is running.
struct PlannerAdjustPage: View {
    let kind: PlannerKind

    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if kind == .khatm {
                PlannerKhatmSetup(isAdjusting: true) { dismiss() }
            } else {
                PlannerRevisionSetup(isAdjusting: true) { dismiss() }
            }
        }
        .applyConditionalListStyle()
        .navigationTitle(kind == .khatm ? "Adjust Plan" : "Adjust Revision")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Reminder

/// The daily reminder: its switch, its time, and the next one as it will arrive.
struct PlannerReminderPage: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @Environment(\.appearance) private var appearance

    @AppStorage(QuranPlannerReminder.enabledKey) private var isOn = false
    @AppStorage(QuranPlannerReminder.minutesKey) private var minutes = QuranPlannerReminder.defaultMinutes
    @State private var showingDenied = false

    var body: some View {
        List {
            Section {
                SettingsToggle(String(localized: "Daily Reminder"), isOn: toggle)
                    .listRowSeparator(.hidden)
                    // On the toggle, not the Section: a modifier on a Section inside a List is applied to
                    // each of its rows, so one `.alert` became two presentation bridges bound to one Bool,
                    // and UIKit's refusal of the second dismissed the first (2026-09-22, the sheet-closes-
                    // itself bug; see `AskAISearchSection`).
                    .confirmationDialog("Notifications Off", isPresented: $showingDenied, titleVisibility: .visible) {
                        Button("Open Settings") {
                            settings.hapticFeedback()
                            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        }
                        Button("Cancel", role: .cancel) { }
                    } message: {
                        Text("Notifications are turned off for this app. Allow them in Settings to get a daily reading reminder.")
                    }

                // On while Allow Notifications is off: the reminder is kept and held (`QuranPlannerReminder.add`)
                // until that switch comes back on (`rearmIfKept`).
                if isOn && !adhanSettings.notificationsEnabled {
                    Label("Allow Notifications is off in Notification Settings, so this reminder cannot arrive until it is on.", systemImage: "bell.slash")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .listRowSeparator(.hidden)
                }

                if isOn {
                    DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
                        .environment(\.locale, ClockFormat.locale)
                        .listRowSeparator(.hidden)
                }
            } footer: {
                Text("Each day's notification names the surahs and pages to read that day. It stays quiet once you are done, and stops when the plan ends.")
            }
            .themedListRowBackground()

            if isOn, let next = QuranPlannerReminder.upcoming(minutes: minutes, quran: quranData.quran).first {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "bell.badge.fill")
                            .foregroundStyle(appearance.accent)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(PlannerWords.day(next.date)) at \(ClockFormat.string(next.date))")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Text(verbatim: next.message.title)
                                .font(.subheadline.weight(.semibold))
                            Text(verbatim: next.message.body)
                                .font(.subheadline)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("plannerNextReminder")
                } header: {
                    Text("THE NEXT ONE")
                }
                .themedListRowBackground()
            }
        }
        .applyConditionalListStyle()
        .navigationTitle("Reminder")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Permission first: the switch only lands on once it is given, and a no bounces it back and points at Settings.
    private var toggle: Binding<Bool> {
        Binding(get: { isOn }, set: { wanted in
            guard wanted else {
                isOn = false
                QuranPlannerReminder.cancel()
                return
            }
            Task { @MainActor in
                // With the app's own Allow Notifications off the system is never asked (the request reports false before
                // any prompt), so the iOS "Allow them in Settings" dialog named the wrong switch. The choice is kept
                // instead: `add` holds the request and `rearmIfKept` adds it when that switch comes on.
                let isAllowed = settings.notificationsEnabled ? await settings.requestNotificationAuthorization() : true
                withAnimation {
                    if isAllowed { QuranPlannerReminder.turnOn() } else { isOn = false }
                }
                if !isAllowed { showingDenied = true }
            }
        })
    }

    private var time: Binding<Date> {
        let clock = QuranPlannerReminder.clock($minutes)
        return Binding(get: { clock.wrappedValue }, set: {
            clock.wrappedValue = $0
            QuranPlannerReminder.refresh()
        })
    }
}
#endif
