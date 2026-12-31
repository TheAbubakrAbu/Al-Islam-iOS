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
    @State private var pagesPerDay = 10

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
    /// What the plan being made or adjusted will hold (`RevisionPart.id`).
    @State private var revisionParts = RevisionPart.lastJuz
    @State private var revisionCycleDays = 7
    @State private var showingEndRevisionConfirmation = false

    // Daily reminder (local to the planner - Settings is owned elsewhere, so plain @AppStorage keys)
    @AppStorage(QuranPlannerReminder.enabledKey) private var reminderEnabled = false
    @AppStorage(QuranPlannerReminder.minutesKey) private var reminderMinutes = QuranPlannerReminder.defaultMinutes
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
            // A plan begun, changed or ended is another page, so it opens at its top. Start is the last button of
            // its page, and the plan it began used to open scrolled past Today, with only its foot in view.
            .id(pageShown)
            .navigationTitle("Quran Planner")
            .sheetDismissToolbar()
        }
        .onAppear {
            settings.settlePlanner()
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
            // Unconditionally: with the switch off it cancels, which clears a request a Reset or an
            // iCloud restore turned the switch off under without cancelling.
            QuranPlannerReminder.refresh()
        }
    }

    /// Which of its pages each tab shows. The tab is left out: its switch sits in the list and must slide.
    private var pageShown: [Bool] {
        [settings.quranPlan == nil, editingGoal, settings.quranRevisionPlan == nil, editingRevision]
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
        if plan.endDate == nil {
            goalMode = .fixedPace
            pagesPerDay = min(max(Int(plan.dailyPages.rounded()), 1), 60)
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

                Text("Each day tells you what to read. Miss one and the days after it make room.")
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

                let left = PlannerKind.khatm.left(quranData.quran)
                let count = QuranPlannerMath.daysLeft(until: targetDate)
                setupRoad(PlannerSetupRoad.days(left, over: count), share: PlannerBook.length(left) / Double(count),
                          of: Double(PlannerBook.pages), left: left)
            } else {
                Stepper(value: $pagesPerDay, in: 1...60) {
                    Text(pagesPerDay == 1 ? String(localized: "\(pagesPerDay) page a day") : String(localized: "\(pagesPerDay) pages a day"))
                        .monospacedDigit()
                }
                .listRowSeparator(.hidden)

                let left = PlannerKind.khatm.left(quranData.quran), share = Double(pagesPerDay)
                setupRoad(PlannerPortions.days(left, from: Date(), limit: .max) { _, _ in share }, share: share,
                          of: Double(PlannerBook.pages), left: left)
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

        if !editingGoal { reminderSection }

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
            }
            .buttonStyle(.glassAction)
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

    /// What the goal comes to, drawn as it is chosen (2026-12-30: until then two sentences): every day of the plan,
    /// then the pace, the day it ends and what the first day would ask for.
    private func setupRoad(_ days: [PlannerDay], share: Double, of total: Double, left: [PlannerBook.Ref], cycle: Int? = nil) -> some View {
        let pace = share.formatted(.number.precision(.fractionLength(0 ... (share < 10 ? 1 : 0))))
        let first = days.first?.refs ?? []
        return VStack(alignment: .leading, spacing: 12) {
            if !days.isEmpty {
                PlannerSetupRoad(days: days, begun: max(total - PlannerBook.length(left), 0), total: total, cycle: cycle, quran: quranData.quran)
                SummaryTileGrid(columns: 2) {
                    statTile(value: pace, unit: pace == "1" ? String(localized: "page") : String(localized: "pages"),
                             label: String(localized: "Daily Amount"), symbol: "book")
                    statTile(value: Self.shortDate.string(from: days.last?.date ?? Date()), unit: "",
                             label: cycle == nil ? String(localized: "You Finish") : String(localized: "First Pass Ends"), symbol: "flag.checkered")
                }
                if !editingGoal, !editingRevision {
                    Text("Today: \(PlannerWords.names(first, quran: quranData.quran)), \(PlannerWords.pages(first)).")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 6)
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
            plan.pagesPerDay = goalMode == .fixedPace ? pagesPerDay : nil
            plan.ayahsPerDay = plan.pagesPerDay.map(Self.ayahs)
            settings.quranPlan = plan
            PlannerKind.khatm.remakePortion(quranData.quran)
            withAnimation { editingGoal = false }
            QuranPlannerReminder.refresh()
            return
        }

        withAnimation {
            settings.quranPlan = QuranPlan(
                startDate: Date(),
                endDate: goalMode == .byDate ? targetDate : nil,
                ayahsPerDay: goalMode == .fixedPace ? Self.ayahs(pagesPerDay) : nil,
                dayKey: todayKey,
                dayStartCompleted: totalCompleted,
                startCompleted: totalCompleted,
                completedDate: nil,
                history: [:],
                pagesPerDay: goalMode == .fixedPace ? pagesPerDay : nil,
                startPages: KhatmLength.now(quranData.quran)
            )
            settings.settlePlanner()
        }
        QuranPlannerReminder.refresh()
    }

    /// A pace in ayahs, for a phone on an older version that shares the plan.
    private static func ayahs(_ pages: Int) -> Int { Int((Double(pages) * 6236 / Double(PlannerBook.pages)).rounded()) }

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
        revisionParts = RevisionPart.ids(in: plan.scope, quran: quranData.quran)
        revisionCycleDays = plan.cycleDays
    }

    /// The set as the setup controls currently describe it.
    private var revisionDraftScope: QuranRevisionPlan.Scope {
        RevisionPart.scope(of: revisionParts, quran: quranData.quran)
    }

    @ViewBuilder
    private var revisionSetupSections: some View {
        let scope = revisionDraftScope
        let refs = QuranRevisionMath.ayahs(in: scope, quran: quranData.quran)
        let pages = QuranRevisionMath.pageCount(of: refs)

        Section {
            VStack(spacing: 10) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 30))
                    .foregroundColor(accent)
                    .frame(width: 64, height: 64)
                    .contentSurface(circle: true)

                Text(editingRevision ? "Adjust Your Revision" : "Plan Your Revision")
                    .font(.title3.weight(.semibold))

                Text("Choose what you already know and how often to go through it. Each day tells you what to revise.")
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
            NavigationLink(destination: LazyDestination { RevisionPicker(chosen: $revisionParts) }) {
                // Not a Label: at the largest text sizes a list wraps its text around the icon, this page's caption too.
                HStack(spacing: 12) {
                    Image(systemName: "checklist")
                        .foregroundStyle(accent)
                        .frame(minWidth: 29)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Choose Surahs by Juz")
                            .font(.body.weight(.medium))

                        Text(refs.isEmpty
                             ? String(localized: "Pick at least one surah to revise.")
                             : pages == 1
                             ? String(localized: "\(refs.count) ayahs across \(pages) page: \(QuranRevisionMath.scopeLabel(scope, quran: quranData.quran)).")
                             : String(localized: "\(refs.count) ayahs across \(pages) pages: \(QuranRevisionMath.scopeLabel(scope, quran: quranData.quran))."))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowSeparator(.hidden)
            .accessibilityIdentifier("revisionChooseSurahs")

            KhatmJuzBoard(shares: revisionShares, current: nil, isChoosing: true) { juz in
                let ids = RevisionJuz.all(quranData.quran).first { $0.id == juz }?.ids ?? []
                withAnimation(.easeInOut(duration: 0.2)) {
                    if ids.isSubset(of: revisionParts) { revisionParts.subtract(ids) } else { revisionParts.formUnion(ids) }
                }
            }
            .padding(.vertical, 4)
            .listRowSeparator(.hidden)
        } header: {
            Text("REVISE")
        } footer: {
            Text("Tap a juz to choose all of it, then leave out any surah you do not know in the list above. A surah that runs into the next juz is listed in both, each with its own ayahs.\n\nAyahs are counted as revised when you read them in the app, in any mode, or when you mark them here.")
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
                let length = PlannerBook.length(refs), days = max(1, revisionCycleDays)
                setupRoad(PlannerSetupRoad.days(refs, over: days), share: length / Double(days), of: length, left: refs, cycle: days)
            }
        } header: {
            Text("CYCLE")
        }
        .themedListRowBackground()

        if !editingRevision { reminderSection }

        Section {
            Button {
                settings.hapticFeedback()
                startRevision()
            } label: {
                Text(editingRevision ? "Save Changes" : "Start Revision")
                    .font(.headline)
            }
            .buttonStyle(.glassAction)
            .disabled(refs.isEmpty)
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

    /// How much of each juz is chosen, by its ayahs.
    private var revisionShares: [Int: Double] {
        RevisionJuz.all(quranData.quran).reduce(into: [:]) { shares, juz in
            let all = juz.parts.reduce(0) { $0 + $1.count }
            let chosen = juz.parts.reduce(0) { $0 + (revisionParts.contains($1.id) ? $1.count : 0) }
            shares[juz.id] = all > 0 ? Double(chosen) / Double(all) : 0
        }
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
                plan.narrow(to: scope, revised: settings.revisionRevisedCache)
            }
            plan.cycleDays = revisionCycleDays
            // Still past its length with the days just chosen: they are counted from today, the marks kept.
            // "Adjust the cycle to give it more days" left a cycle 20 days old as overdue as it was, and past
            // 90 days no number helped (2026-12-26).
            if plan.daysOverdue() > 0 { plan.cycleStartDate = today }
            settings.quranRevisionPlan = plan
            PlannerKind.revision.remakePortion(quranData.quran)
            withAnimation { editingRevision = false }
            QuranPlannerReminder.refresh()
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
                history: [:],
                revisedBeforeToday: []
            )
            settings.settlePlanner()
        }
        QuranPlannerReminder.refresh()
    }

    // MARK: Revision dashboard

    @ViewBuilder
    private func revisionDashboardSections(plan: QuranRevisionPlan) -> some View {
        let refs = QuranRevisionMath.ayahs(in: plan.scope, quran: quranData.quran), revised = settings.revisionRevisedCount
        let setLabel = QuranRevisionMath.scopeLabel(plan.scope, quran: quranData.quran)
        // A day not settled yet (the first look after midnight) has nothing done in it.
        let doneToday = plan.dayKey == QuranPlan.dayKey(for: Date()) ? QuranRevisionMath.doneToday(plan: plan, revisedCount: revised) : 0

        todaySections(.revision)

        Section(header: Text("CYCLE")) {
            let overdue = plan.daysOverdue()
            if overdue > 0, !refs.isEmpty {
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

            weekStrip(history: plan.history, doneToday: doneToday)
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)

            revisionStatsGrid(plan: plan, doneToday: doneToday)
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)

            VStack(spacing: 6) {
                let percent = QuranData.wholePercent(revised, of: refs.count)
                // The count drops under the line when the two miss one line, never the line shrunk
                // (Abu, 2026-12-10: "it's chopped").
                BesideOrBelow(spacing: 24) {
                    Text("\(percent)% of \(setLabel)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(accent)
                } value: {
                    Text("\(revised)/\(refs.count)")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: Double(min(revised, max(refs.count, 1))), total: Double(max(refs.count, 1)))
                    .tint(accent)

                let pages = QuranRevisionMath.pageCount(of: refs)
                Text("\(refs.count) ayahs · \(pages == 1 ? String(localized: "\(pages) page") : String(localized: "\(pages) pages")) · \(plan.cycleDays == 1 ? String(localized: "every \(plan.cycleDays) day") : String(localized: "every \(plan.cycleDays) days")) since \(Self.mediumDate.string(from: plan.startDate))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 2)
            }
            .padding(.vertical, 4)
            .listRowSeparator(.hidden)

            NavigationLink(destination: LazyDestination { PlannerDonePage(kind: .revision) }) {
                Label("What You Have Revised", systemImage: "checklist")
            }
            .accessibilityIdentifier("plannerDonePage")
        }
        .themedListRowBackground()

        revisionPagesSection(plan.scope)

        revisionManageSection
    }

    /// The top of both plans: today, the days after it, and the reminder.
    @ViewBuilder
    private func todaySections(_ kind: PlannerKind) -> some View {
        if let today = PlannerToday(kind, quran: quranData.quran) {
            PlannerTodaySection(kind: kind, today: today, read: read)
            PlannerComingSection(kind: kind, isTodayDone: today.isDone)
        }
        reminderSection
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
        read(sheet.firstSurah, sheet.firstAyah)
    }

    private func revisionStatsGrid(plan: QuranRevisionPlan, doneToday: Int) -> some View {
        let streak = QuranPlannerMath.streak(history: plan.history, doneToday: doneToday)
        let begins = Calendar.current.isDateInTomorrow(plan.cycleStartDate)
        let daysLeft = plan.daysLeftInCycle()
        let day = min(plan.cycleDay(), plan.cycleDays)

        return SummaryTileGrid(columns: 2) {
            // The last cycle was finished today, and this one is tomorrow's to begin.
            statTile(value: begins ? String(localized: "Tomorrow") : String(localized: "Day \(day)"),
                     unit: begins ? "" : String(localized: "of \(plan.cycleDays)"),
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
            Text("An ayah of the set counts as revised when you read it in the app, in any mode, or when you mark it here. Once the whole set is done, the next cycle starts from the top. Marked something by mistake? Take it back in What You Have Revised.")
        }
        .themedListRowBackground()
    }

    // MARK: Dashboard

    @ViewBuilder
    private func dashboardSections(plan: QuranPlan) -> some View {
        // A day not settled yet (the first look after midnight) has nothing done in it.
        let doneToday = plan.dayKey == QuranPlan.dayKey(for: Date()) ? max(0, totalCompleted - plan.dayStartCompleted) : 0
        let length = KhatmLength.of(plan, quran: quranData.quran)

        todaySections(.khatm)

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

            weekStrip(history: plan.history, doneToday: doneToday)
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)

            statsGrid(plan: plan, length: length, doneToday: doneToday)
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

            KhatmRoad(plan: plan, length: length, completed: totalCompleted, doneToday: doneToday)
                .listRowSeparator(.hidden)

            NavigationLink(destination: LazyDestination { PlannerDonePage(kind: .khatm) }) {
                Label("What You Have Read", systemImage: "checklist")
            }
            .accessibilityIdentifier("plannerDonePage")
        }
        .themedListRowBackground()

        khatmPagesSection

        manageSection
    }

    // MARK: Daily reminder

    /// The daily reminder: its switch, its time, and the next one as it will arrive. On the page a plan is made on too,
    /// where nothing is scheduled until the plan starts.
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
                .listRowSeparator(.hidden)

                if let next = QuranPlannerReminder.upcoming(minutes: reminderMinutes, quran: quranData.quran).first {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "bell.badge.fill")
                            .foregroundStyle(accent)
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
                    .listRowSeparator(.hidden)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("plannerNextReminder")
                }
            }
        } header: {
            Text("REMINDER")
        } footer: {
            Text("Each day's notification names the surahs and pages to read that day. It stays quiet once you are done, and stops when the plan ends.")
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
                        QuranPlannerReminder.refresh()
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
                QuranPlannerReminder.refresh()
            }
        )
    }

    /// After a plan ends: the reminder stays for a plan still running, and switches off with the last.
    private func reminderAfterPlanChange() {
        let khatmRunning = settings.quranPlan.map { $0.completedDate == nil } ?? false
        if khatmRunning || settings.quranRevisionPlan != nil {
            QuranPlannerReminder.refresh()
        } else {
            reminderEnabled = false
            QuranPlannerReminder.cancel()
        }
    }

    /// Four stat tiles in the Prayer Tracker's visual language - the two features should feel like
    /// siblings.
    private func statsGrid(plan: QuranPlan, length: KhatmLength, doneToday: Int) -> some View {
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
            } else {
                let perDay = max(1, Int(plan.dailyPages.rounded()))
                statTile(value: "\(perDay)", unit: perDay == 1 ? String(localized: "page") : String(localized: "pages"),
                         label: String(localized: "Daily Amount"), symbol: "book")
                // The last day of the list behind Every Day of the Plan, so the two never disagree.
                statTile(value: Self.shortDate.string(from: PlannerKind.khatm.comingDays(quranData.quran).last?.date ?? Date()), unit: "",
                         label: String(localized: "Projected"), symbol: "flag.checkered")
            }

            statTile(value: "\(streak)", unit: streak == 1 ? String(localized: "day") : String(localized: "days"),
                     label: String(localized: "Streak"), symbol: "flame.fill")

            if plan.endDate != nil {
                // The same days the chart under it speaks of.
                let ahead = KhatmRoad.lines(plan: plan, length: length, completed: totalCompleted, doneToday: doneToday).daysAhead
                let days = Int(ahead.magnitude.rounded()), unit = days == 1 ? String(localized: "day") : String(localized: "days")
                if days < 1 {
                    statTile(value: String(localized: "On track"), unit: "", label: String(localized: "Pace"), symbol: "checkmark.circle.fill")
                } else if ahead > 0 {
                    statTile(value: "\(days)", unit: unit, label: String(localized: "Ahead"), symbol: "hare.fill")
                } else {
                    statTile(value: "\(days)", unit: unit, label: String(localized: "Behind"), symbol: "tortoise.fill")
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
        // Nothing read this week yet: no room kept for bars that are not there.
        .frame(height: days.contains { $0.count > 0 } ? 44 : nil, alignment: .bottom)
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

                if let taken = PlannerDaysTaken(plan: plan, today: max(0, totalCompleted - plan.dayStartCompleted)) {
                    taken.padding(.top, 6)
                }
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
                    QuranPlannerReminder.refresh()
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
