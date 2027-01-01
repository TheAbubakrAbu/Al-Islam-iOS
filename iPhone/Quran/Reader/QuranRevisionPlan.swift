#if os(iOS)
import SwiftUI

// The Revision plan, the Quran Planner's second plan (2026-10-12): a part of the Quran the reader
// already knows (a juz range, or chosen surahs) gone through in full every N days. Each day hands out
// the next portion of the set (`PlannerPortion`), worked out from what is left of the cycle, so a
// missed day spreads over the days that remain; when the whole set has been revised the cycle closes
// and the next one starts from the top the day after. Progress is its own per-cycle set of ayahs, never the khatm marks: an ayah
// counts as revised when it is read in the app (any sort mode) or marked from the planner, and a new
// cycle clears it while the khatm stays as it was. Hafs only, like the khatm plan: the keys are Hafs
// ayah numbers.

// MARK: - Model

struct QuranRevisionPlan: Codable, Equatable {
    /// Which ayahs are revised.
    enum Scope: Codable, Equatable {
        /// Whole juz, `from` through `to` inclusive (1...30).
        case juzRange(from: Int, to: Int)
        /// Chosen surahs by number, in mushaf order whatever order they were picked in.
        case surahs([Int])
        /// Surahs juz by juz, where neither of the two above says it: juz 30 and the part of Al-Baqarah in juz 1.
        /// The numbers are `RevisionPart.id`.
        case parts([Int])

        var isEmpty: Bool {
            switch self {
            case .juzRange(let from, let to): return from > to
            case .surahs(let ids), .parts(let ids): return ids.isEmpty
            }
        }
    }

    var scope: Scope
    /// How many days one pass through the set takes (1...90).
    var cycleDays: Int
    /// The day the plan began (start-of-day).
    var startDate: Date
    /// The first day of the current cycle (start-of-day). Day 1 of the cycle is this day.
    var cycleStartDate: Date
    var cyclesCompleted: Int
    /// Which day the two counters below belong to ("yyyy-MM-dd", `QuranPlan.dayKey`).
    var dayKey: String
    /// The revised-set count when `dayKey` began, so "revised today" is a subtraction.
    var dayStartRevised: Int
    /// Ayahs revised earlier today in a cycle that then closed (the set emptied), carried so the day's
    /// count survives the reset.
    var carriedToday: Int
    /// Ayahs revised per past day, pruned to the most recent 30 (streak and week strip).
    var history: [String: Int]?
    /// Each tap that marked ayahs by hand, this cycle's and the last one's, so it can be taken back.
    var marks: [PlannerMark]?
    /// The ayahs already revised when `dayKey` began, as runs: which of the set are today's, once some are taken back.
    var revisedBeforeToday: [Int]?
    /// What today asks for.
    var portion: PlannerPortion?
    /// The ayah each cycle begins at, and comes round to. Nil is the first of the set, which every plan saved before
    /// 2027 is.
    var start: Int?

    /// Days into the cycle, day 1 = the cycle's first day.
    func cycleDay(on date: Date = Date()) -> Int {
        QuranPlannerMath.daysElapsed(since: cycleStartDate, to: date) + 1
    }

    /// Days left in the cycle, today included, never below 1: the denominator that spreads what is
    /// left over the time that remains.
    func daysLeftInCycle(on date: Date = Date()) -> Int {
        max(1, cycleDays - QuranPlannerMath.daysElapsed(since: cycleStartDate, to: date))
    }

    /// Another set, chosen mid-cycle, with `revised` what is left of the marks: the day's start and the taps keep only
    /// the ayahs still in it.
    mutating func narrow(to scope: Scope, revised: Set<Int>) {
        self.scope = scope
        if let runs = revisedBeforeToday {
            let before = AyahRuns.keys(in: runs).filter(revised.contains)
            revisedBeforeToday = AyahRuns.runs(of: before)
            dayStartRevised = before.count
        }
        marks = marks?.map { mark in
            mark.dropping(Set(mark.keys.filter { !QuranRevisionMath.scope(scope, contains: $0 / 1000, ayah: $0 % 1000) }))
        }.filter { !$0.runs.isEmpty }
    }

    /// Days past the cycle's length with the set still unfinished (0 while on time).
    func daysOverdue(on date: Date = Date()) -> Int {
        max(0, QuranPlannerMath.daysElapsed(since: cycleStartDate, to: date) + 1 - cycleDays)
    }
}

// MARK: - Persistence (the plan as one blob; the revised set khatm-style, debounced)
//
// The set's load, read, reset and flush live in SettingsQuran.swift (every target that compiles
// Settings compiles them; `flushAllPendingWrites` calls the flush). This iOS-only file holds the plan
// itself and everything that needs the Quran: marking, pruning, settling.

extension Settings {
    private static var quranRevisionPlanCache: (data: Data, value: QuranRevisionPlan?)?

    var quranRevisionPlan: QuranRevisionPlan? {
        get {
            if let cached = Self.quranRevisionPlanCache, cached.data == quranRevisionPlanData { return cached.value }
            let decoded = UserDataRescue.decode(QuranRevisionPlan.self, from: quranRevisionPlanData,
                                                key: "quranRevisionPlanData", decoder: Self.decoder)
            Self.quranRevisionPlanCache = (quranRevisionPlanData, decoded)
            return decoded
        }
        set {
            let encoded = newValue.flatMap { try? Self.encoder.encode($0) } ?? Data()
            Self.quranRevisionPlanCache = (encoded, newValue)
            quranRevisionPlanData = encoded
        }
    }

    /// The reader's hook: an ayah that just came on screen. Cheap when there is no revision plan (one
    /// decoded-plan read), and a no-op outside the plan's set.
    func noteRevisionAyahRead(surah: Int, ayah: Int) {
        guard isHafsDisplay, let plan = quranRevisionPlan else { return }
        guard QuranRevisionMath.scope(plan.scope, contains: surah, ayah: ayah) else { return }
        noteReadSinceMarked(Self.revisionKey(surah: surah, ayah: ayah), marks: plan.marks, khatm: false)
        markRevisionAyahRevised(surah: surah, ayah: ayah)
    }

    /// - Parameter immediate: a deliberate tap publishes at once; automatic marking while scrolling
    ///   rides the debounced save and publishes with it, so the scroll never stutters.
    func markRevisionAyahRevised(surah: Int, ayah: Int, immediate: Bool = false) {
        guard isHafsDisplay else { return }
        ensureRevisionCacheLoaded()
        guard revisionRevisedCache.insert(Self.revisionKey(surah: surah, ayah: ayah)).inserted else { return }
        if immediate { objectWillChange.send() }
        scheduleRevisionProgressSave(refresh: !immediate)
    }

    /// Ayahs revised away from the app, marked at one tap: they count at once, and the tap is kept with the plan so
    /// it can be taken back.
    func markRevisionByHand(_ keys: [Int]) {
        guard isHafsDisplay else { return }
        ensureRevisionCacheLoaded()
        let fresh = keys.filter { !revisionRevisedCache.contains($0) }
        guard !fresh.isEmpty else { return }
        revisionRevisedCache.formUnion(fresh)
        if var plan = quranRevisionPlan {
            plan.marks = PlannerMark.adding(fresh, to: plan.marks, day: plan.dayKey, cycle: plan.cyclesCompleted, cycleStart: plan.cycleStartDate)
            quranRevisionPlan = plan
        } else {
            objectWillChange.send()
        }
        scheduleRevisionProgressSave(refresh: false)
    }

    /// Takes one tap of `markRevisionByHand` back: its ayahs, off the day they were counted on. A tap that finished
    /// the set closed its cycle, and taking it back opens that cycle again.
    @MainActor
    func takeBackRevisionMark(_ id: PlannerMark.ID, quran: [Surah]) {
        settleQuranRevisionPlan(quran: quran)
        keepAyahsReadSinceMarked()
        guard var plan = quranRevisionPlan, let mark = plan.marks?.first(where: { $0.id == id }) else { return }
        let keys = Set(mark.keys), done = QuranRevisionMath.doneToday(plan: plan, revisedCount: revisionRevisedCount)
        let isToday = mark.day == plan.dayKey
        var revised = revisionRevisedCache, taken = 0
        if mark.cycle == plan.cyclesCompleted {
            taken = keys.intersection(revised).count
            revised.subtract(keys)
            if !isToday { plan.dayStartRevised = max(0, plan.dayStartRevised - taken) }
        } else if let cycle = mark.cycle, cycle == plan.cyclesCompleted - 1 {
            taken = keys.count
            reopen(cycle, begun: mark.cycleStart, without: keys, today: max(0, done - (isToday ? taken : 0)), in: &plan, revised: &revised, quran: quran)
        } else {
            return
        }
        if !isToday, let counted = plan.history?[mark.day] {
            plan.history?[mark.day] = counted > taken ? counted - taken : nil
        }
        plan.marks = plan.marks?.filter { $0.id != id && !$0.runs.isEmpty }
        revisionRevisedCache = revised
        persistRevisionProgressNow()
        quranRevisionPlan = plan
        objectWillChange.send()
    }

    /// The cycle before this one opened again. The whole set was revised when it closed, so it is the set without
    /// `keys`, and what was revised since stays revised.
    private func reopen(_ cycle: Int, begun: Date?, without keys: Set<Int>, today: Int, in plan: inout QuranRevisionPlan,
                        revised: inout Set<Int>, quran: [Surah]) {
        let rest = Set(QuranRevisionMath.ayahs(in: plan.scope, quran: quran).map(\.key)).subtracting(keys)
        revised.formUnion(rest)
        plan.cyclesCompleted = cycle
        plan.cycleStartDate = begun ?? plan.cycleStartDate
        plan.revisedBeforeToday = nil
        plan.dayStartRevised = max(0, revised.count - today)
        plan.carriedToday = max(0, today - revised.count)
        plan.marks = plan.marks?.map { other in
            guard other.cycle != cycle else { return other }
            // Marked again in the cycle that is gone: revised in this one already, so not that tap's to take.
            var other = other.dropping(rest)
            other.cycle = cycle
            other.cycleStart = begun
            return other
        }
        // Today's list is that cycle's again. One that had gone on to the next cycle is handed out anew.
        if plan.portion?.closed == cycle {
            plan.portion?.closed = nil
            plan.portion?.closedStart = nil
        } else {
            plan.portion = nil
        }
    }

    /// Takes ayahs of the set back, whoever marked them, and answers with what puts them back.
    @MainActor
    func unmarkRevision(_ keys: Set<Int>) -> (() -> Void)? {
        ensureRevisionCacheLoaded()
        guard var plan = quranRevisionPlan else { return nil }
        let gone = revisionRevisedCache.intersection(keys)
        // Today's reading finished the cycle, so none of it is marked any more: the cycle opens again without them.
        if gone.isEmpty, let cycle = plan.portion?.closed, cycle == plan.cyclesCompleted - 1 {
            let quran = QuranData.shared.quran, today = QuranRevisionMath.doneToday(plan: plan, revisedCount: revisionRevisedCount)
            var revised = revisionRevisedCache
            reopen(cycle, begun: plan.portion?.closedStart, without: keys, today: max(0, today - keys.count), in: &plan, revised: &revised, quran: quran)
            revisionRevisedCache = revised
            persistRevisionProgressNow()
            quranRevisionPlan = plan
            objectWillChange.send()
            return { [weak self] in
                self?.markRevisionByHand(Array(keys))
                self?.settleQuranRevisionPlan(quran: quran)
            }
        }
        guard !gone.isEmpty else { return nil }
        let earlier = gone.count - revisedToday(gone, plan)
        moveRevision(gone, earlier: earlier, back: false)
        return { [weak self] in self?.moveRevision(gone, earlier: earlier, back: true) }
    }

    /// `earlier` of the ayahs were revised before today, and today's own count holds still for those.
    @MainActor
    private func moveRevision(_ keys: Set<Int>, earlier: Int, back: Bool) {
        if back { revisionRevisedCache.formUnion(keys) } else { revisionRevisedCache.subtract(keys) }
        persistRevisionProgressNow()
        if var plan = quranRevisionPlan, earlier > 0 {
            plan.dayStartRevised = max(0, plan.dayStartRevised + (back ? earlier : -earlier))
            quranRevisionPlan = plan
        }
        objectWillChange.send()
    }

    /// How many of these were revised today. All of them when the plan does not know, which is a plan saved before it
    /// kept count of this, until its next day.
    private func revisedToday(_ keys: Set<Int>, _ plan: QuranRevisionPlan) -> Int {
        guard let runs = plan.revisedBeforeToday else { return keys.count }
        let before = Set(AyahRuns.keys(in: runs)).intersection(revisionRevisedCache)
        guard before.count == plan.dayStartRevised else { return keys.count }
        return keys.subtracting(before).count
    }

    /// The cycle from its first day again: nothing revised yet, and today is day 1.
    @MainActor
    func restartRevisionCycle() {
        guard var plan = quranRevisionPlan else { return }
        plan.cycleStartDate = Calendar.current.startOfDay(for: Date())
        plan.dayStartRevised = 0
        plan.carriedToday = 0
        plan.revisedBeforeToday = []
        plan.marks = nil
        plan.portion = nil
        quranRevisionPlan = plan
        resetRevisionProgress()
    }

    /// Drops marks outside the given scope (the scope was adjusted mid-cycle); keeps the rest.
    func pruneRevisionProgress(to scope: QuranRevisionPlan.Scope) {
        ensureRevisionCacheLoaded()
        let before = revisionRevisedCache.count
        revisionRevisedCache = revisionRevisedCache.filter {
            QuranRevisionMath.scope(scope, contains: $0 / 1000, ayah: $0 % 1000)
        }
        guard revisionRevisedCache.count != before else { return }
        persistRevisionProgressNow()
        objectWillChange.send()
    }

    /// The khatm set's debounce, one task re-armed by a generation counter: a burst of auto-marks
    /// while scrolling lands as one disk write once the scroll settles.
    private func scheduleRevisionProgressSave(refresh: Bool) {
        if refresh { revisionRefreshPending = true }
        revisionSaveGeneration &+= 1
        guard revisionSaveTask == nil else { return }
        revisionSaveTask = Task { @MainActor [weak self] in
            var lastSeen = -1
            while true {
                guard let self else { return }
                if Task.isCancelled { return }
                if self.revisionSaveGeneration == lastSeen { break }
                lastSeen = self.revisionSaveGeneration
                try? await Task.sleep(nanoseconds: PerformanceProfile.shared.tier == .reduced ? 1_000_000_000 : 250_000_000)
            }
            guard let self else { return }
            self.revisionSaveTask = nil
            self.persistRevisionProgressNow()
            if self.revisionRefreshPending {
                self.revisionRefreshPending = false
                self.objectWillChange.send()
            }
        }
    }

    /// Rolls the plan's "today" forward on a new day, hands out its portion, and closes the cycle once
    /// the whole set is revised (the set empties, the next cycle starts tomorrow). Only writes when
    /// something changed, so it is safe from onAppear / onReceive as often as the khatm settle runs.
    @MainActor
    func settleQuranRevisionPlan(quran: [Surah]) {
        guard var plan = quranRevisionPlan else { return }
        ensureRevisionCacheLoaded()
        var changed = false
        let revised = revisionRevisedCount

        let todayKey = QuranPlan.dayKey(for: Date())
        if plan.dayKey != todayKey {
            // Added to the day's count, and a day returned to keeps what it held: the date can go back
            // as well as forward (`settleQuranPlan` tells why) (2026-12-25).
            var history = plan.history ?? [:]
            history[plan.dayKey, default: 0] += QuranRevisionMath.doneToday(plan: plan, revisedCount: revised)
            let alreadyToday = history.removeValue(forKey: todayKey) ?? 0
            plan.history = QuranPlannerMath.trimmed(history)
            plan.dayKey = todayKey
            plan.dayStartRevised = revised
            plan.carriedToday = alreadyToday
            plan.revisedBeforeToday = AyahRuns.runs(of: revisionRevisedCache)
            changed = true
        }

        // The set made smaller took marks with it: the day counts from what is left (`settleQuranPlan`).
        if plan.dayStartRevised > revised { plan.dayStartRevised = revised; changed = true }

        let scopeCount = QuranRevisionMath.ayahs(in: plan.scope, quran: quran).count
        if scopeCount > 0, revised >= scopeCount {
            // The set is done: bank today's share of it and close the cycle.
            plan.carriedToday += max(0, revised - plan.dayStartRevised)
            plan.dayStartRevised = 0
            plan.revisedBeforeToday = []
            // This cycle's taps are kept through the next one: the last of them may be what closed it.
            plan.marks = plan.marks?.filter { $0.cycle == plan.cyclesCompleted }
            // Today's reading finished it, so today is done and the next cycle is tomorrow's to begin. It used to begin
            // the same day: a set revised every day asked for all of itself again at once, and was a day late by the
            // morning. Last night's reading finished it, and today is the next one's first day.
            let today = Calendar.current.startOfDay(for: Date()), isTodays = plan.portion?.day == todayKey
            if isTodays {
                plan.portion?.closed = plan.cyclesCompleted
                plan.portion?.closedStart = plan.cycleStartDate
            }
            plan.cyclesCompleted += 1
            plan.cycleStartDate = isTodays ? Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today : today
            resetRevisionProgress()
            changed = true
            // A whole revision cycle closed: a big win for the review prompt, banked for the next
            // pause for the same reason a finished khatm is (`settleQuranPlan`).
            AppReviewManager.shared.bank(.big)
        }

        if changed { quranRevisionPlan = plan }
        if plan.portion?.day != todayKey, scopeCount > 0, quran.count == 114 { PlannerKind.revision.beginPortion(quran) }
    }
}

// MARK: - Math

enum QuranRevisionMath {
    /// One ayah of the set, enough to open the reader and describe a span without the full model.
    struct AyahRef: Equatable {
        let surahID: Int
        let surahName: String
        let ayahID: Int
        let page: Int?
        let juz: Int
        /// Its share of its page (`PlannerBook`).
        let length: Double
        var key: Int { Settings.revisionKey(surah: surahID, ayah: ayahID) }
    }

    private static var ayahsCache: (scope: QuranRevisionPlan.Scope, surahCount: Int, refs: [AyahRef])?

    /// The set in mushaf order, memoized on (scope, surah count).
    static func ayahs(in scope: QuranRevisionPlan.Scope, quran: [Surah]) -> [AyahRef] {
        if let cached = ayahsCache, cached.scope == scope, cached.surahCount == quran.count { return cached.refs }
        let refs = PlannerBook.all(quran).filter { scope.holds(surah: $0.surahID, juz: $0.juz) }
        ayahsCache = (scope, quran.count, refs)
        return refs
    }

    /// Whether one ayah is in the set, without building the set: the reader asks per ayah.
    static func scope(_ scope: QuranRevisionPlan.Scope, contains surah: Int, ayah: Int) -> Bool {
        switch scope {
        case .surahs(let ids):
            return ids.contains(surah)
        case .juzRange(let from, let to):
            guard let juz = QuranData.shared.ayah(surah: surah, ayah: ayah)?.juz else { return false }
            return juz >= from && juz <= to
        case .parts(let ids):
            guard let juz = QuranData.shared.ayah(surah: surah, ayah: ayah)?.juz else { return false }
            return ids.contains(RevisionPart.id(juz: juz, surah: surah))
        }
    }

    /// Distinct mushaf pages the refs touch.
    static func pageCount(of refs: [AyahRef]) -> Int {
        Set(refs.compactMap(\.page)).count
    }

    /// A short name for the set: "Juz 30", "Juz 28 to 30", "Juz 30 except An-Naba", "Al-Mulk", "3 surahs".
    static func scopeLabel(_ scope: QuranRevisionPlan.Scope, quran: [Surah]) -> String {
        if case .juzRange(let from, let to) = scope { return juzLabel(from, to) }
        let chosen = RevisionPart.ids(in: scope, quran: quran)
        let juz = RevisionJuz.all(quran).filter { $0.parts.contains { chosen.contains($0.id) } }
        var names: [String] = [], seen = Set<Int>(), missing: [String] = []
        for part in juz.flatMap(\.parts) {
            if chosen.contains(part.id) {
                if seen.insert(part.surah).inserted { names.append(part.name) }
            } else {
                missing.append(part.name)
            }
        }
        switch names.count {
        case 0: return String(localized: "No surahs")
        case 1: return names[0]
        case 2: return String(localized: "\(names[0]) and \(names[1])")
        default: break
        }
        // Whole juz but for one or two surahs says more than a count does.
        if let first = juz.first?.id, let last = juz.last?.id, last - first == juz.count - 1, missing.count <= 2, missing.count < names.count {
            switch missing.count {
            case 0: return juzLabel(first, last)
            case 1: return String(localized: "\(juzLabel(first, last)) except \(missing[0])")
            default: return String(localized: "\(juzLabel(first, last)) except \(missing[0]) and \(missing[1])")
            }
        }
        return String(localized: "\(names.count) surahs")
    }

    private static func juzLabel(_ from: Int, _ to: Int) -> String {
        if from == 1, to == 30 { return String(localized: "the Whole Quran") }
        return from == to ? String(localized: "Juz \(from)") : String(localized: "Juz \(from) to \(to)")
    }

    /// Ayahs revised today: what a closed cycle carried plus the set's growth since the day began.
    static func doneToday(plan: QuranRevisionPlan, revisedCount: Int) -> Int {
        plan.carriedToday + max(0, revisedCount - plan.dayStartRevised)
    }
}

// MARK: - Marks made by hand

/// Ayahs as runs of neighbours: first key, last key, first, last (`Settings.revisionKey`). A day's portion is two or
/// three runs, where its ayahs one by one were a hundred numbers.
enum AyahRuns {
    static func runs(of keys: some Sequence<Int>) -> [Int] {
        var runs: [Int] = []
        for key in keys.sorted() {
            if let last = runs.last, last == key { continue }
            if let last = runs.last, last + 1 == key { runs[runs.count - 1] = key } else { runs += [key, key] }
        }
        return runs
    }

    static func keys(in runs: [Int]) -> [Int] {
        stride(from: 0, to: runs.count - 1, by: 2).flatMap { index in
            runs[index] <= runs[index + 1] ? Array(runs[index]...runs[index + 1]) : []
        }
    }
}

/// One tap that marked ayahs by hand: "Mark as Read", "Mark as Revised", or a surah ticked on the page of what is done.
///
/// Abu, 2026-12-29: "Oops I accidentally clicked marked as revised and it did this weird thing and I don't know what I
/// was supposed to revise so how do I unrevise??" The tap marked everything left for the day, and nothing remembered
/// which ayahs those were, so nothing could take them back.
struct PlannerMark: Codable, Equatable, Identifiable {
    /// When it was made, which tells one from another.
    var date: Date
    /// The day its ayahs were counted on (`QuranPlan.dayKey`).
    var day: String
    /// The ayahs, as `AyahRuns`. One read in the app since then has left it: that one stays done.
    var runs: [Int]
    /// The revision cycle it was made in, and the day that cycle began. Nil in the khatm's plan.
    var cycle: Int?
    var cycleStart: Date?

    var id: Date { date }
    var keys: [Int] { AyahRuns.keys(in: runs) }

    /// What stood before the plan's start, said to be read already ("Already Read"): it was counted on no day.
    var isBefore: Bool { day.isEmpty }
    static func before(_ keys: [Int]) -> PlannerMark { PlannerMark(date: Date(), day: "", runs: AyahRuns.runs(of: keys)) }

    func holds(_ key: Int) -> Bool {
        stride(from: 0, to: runs.count - 1, by: 2).contains { runs[$0] <= key && key <= runs[$0 + 1] }
    }

    func dropping(_ gone: Set<Int>) -> PlannerMark {
        var mark = self
        mark.runs = AyahRuns.runs(of: keys.filter { !gone.contains($0) })
        return mark
    }

    /// The list with a new tap in it. Its ayahs leave the older taps: the newest one to mark an ayah owns it.
    static func adding(_ keys: [Int], to marks: [PlannerMark]?, day: String, cycle: Int? = nil, cycleStart: Date? = nil) -> [PlannerMark] {
        let taken = Set(keys)
        let older = (marks ?? []).map { $0.cycle == cycle ? $0.dropping(taken) : $0 }.filter { !$0.runs.isEmpty }
        let mark = PlannerMark(date: Date(), day: day, runs: AyahRuns.runs(of: keys), cycle: cycle, cycleStart: cycleStart)
        // Two months of a daily tap; a khatm plan can run for a year. What stood before it goes with none of them.
        return older.filter(\.isBefore) + (older.filter { !$0.isBefore } + [mark]).suffix(60)
    }

    /// "Before You Began", "Today", "Yesterday", or the date.
    var dayLabel: String {
        isBefore ? String(localized: "Before You Began") : Calendar.current.isDateInToday(date) || Calendar.current.isDateInYesterday(date)
            ? Self.relativeDay.string(from: date) : Self.plainDay.string(from: date)
    }

    private static let relativeDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateStyle = .medium
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()
    private static let plainDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.setLocalizedDateFormatFromTemplate("EEEMMMd")
        return formatter
    }()
}

extension Settings {
    /// Ayahs read in the app after a tap had marked them, waiting to leave that tap: taking it back must not take
    /// back what was really read. Gathered for half a second, since a scroll passes several a second and every write
    /// of a plan redraws the pages that show it.
    private static var readSinceMarked: (revision: Set<Int>, khatm: Set<Int>) = ([], [])
    private static var readSinceMarkedTask: Task<Void, Never>?

    fileprivate func noteReadSinceMarked(_ key: Int, marks: [PlannerMark]?, khatm: Bool) {
        guard let marks, marks.contains(where: { $0.holds(key) }) else { return }
        let isNew = khatm ? Self.readSinceMarked.khatm.insert(key).inserted : Self.readSinceMarked.revision.insert(key).inserted
        guard isNew, Self.readSinceMarkedTask == nil else { return }
        Self.readSinceMarkedTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            self?.keepAyahsReadSinceMarked()
        }
    }

    /// The reader's hook for the khatm's plan (`noteRevisionAyahRead` is the revision's).
    func noteKhatmAyahRead(surah: Int, ayah: Int) {
        guard isHafsDisplay, let marks = quranPlan?.marks else { return }
        noteReadSinceMarked(Self.revisionKey(surah: surah, ayah: ayah), marks: marks, khatm: true)
    }

    /// Writes what `noteReadSinceMarked` gathered. Also called before a tap is taken back and when the app is left.
    func keepAyahsReadSinceMarked() {
        Self.readSinceMarkedTask?.cancel()
        Self.readSinceMarkedTask = nil
        let read = Self.readSinceMarked
        Self.readSinceMarked = ([], [])
        if !read.revision.isEmpty, var plan = quranRevisionPlan {
            // Only this cycle's: read again in the next one, an ayah of the last cycle's tap is revised in the next.
            plan.marks = plan.marks?.map { $0.cycle == plan.cyclesCompleted ? $0.dropping(read.revision) : $0 }.filter { !$0.runs.isEmpty }
            quranRevisionPlan = plan
        }
        if !read.khatm.isEmpty, var plan = quranPlan {
            plan.marks = plan.marks?.map { $0.dropping(read.khatm) }.filter { !$0.runs.isEmpty }
            quranPlan = plan
        }
    }

    // MARK: The khatm's plan

    /// `markRevisionByHand`, for ayahs of the khatm read away from the app.
    func markKhatmByHand(_ keys: [Int]) {
        let fresh = keys.filter { !isKhatmAyahComplete(surah: $0 / 1000, ayah: $0 % 1000) }
        guard isHafsDisplay, !fresh.isEmpty else { return }
        for key in fresh { markKhatmAyahComplete(surah: key / 1000, ayah: key % 1000, immediate: key == fresh.last) }
        if var plan = quranPlan {
            plan.marks = PlannerMark.adding(fresh, to: plan.marks, day: plan.dayKey)
            quranPlan = plan
        }
    }

    /// "Already Read": the pages before a plan's start, marked at one tap that can be taken back whole. Nobody read them
    /// today, so neither the day nor the plan counts them as its own.
    @MainActor
    func markKhatmBefore(_ keys: [Int], in plan: inout QuranPlan) {
        let fresh = keys.filter { !isKhatmAyahComplete(surah: $0 / 1000, ayah: $0 % 1000) }
        guard isHafsDisplay, !fresh.isEmpty else { return }
        AchievementsStore.shared.bankNextQuietly()
        for key in fresh { markKhatmAyahComplete(surah: key / 1000, ayah: key % 1000, immediate: key == fresh.last, isReadToday: false) }
        plan.dayStartCompleted += fresh.count
        plan.startCompleted += fresh.count
        plan.startPages = plan.startPages.map { $0 + PlannerBook.length(PlannerBook.refs(fresh, quran: QuranData.shared.quran)) }
        plan.marks = [.before(fresh)] + (plan.marks ?? [])
    }

    /// `takeBackRevisionMark`, for the khatm. Today's count is the total less what it was this morning, so only a tap
    /// from an earlier day has a day to put right.
    @MainActor
    func takeBackKhatmMark(_ id: PlannerMark.ID) {
        keepAyahsReadSinceMarked()
        guard var plan = quranPlan, let mark = plan.marks?.first(where: { $0.id == id }) else { return }
        let gone = unmarkKhatmAyahs(Set(mark.keys)), taken = gone.count
        if mark.isBefore {
            plan.startCompleted = max(0, plan.startCompleted - taken)
            plan.startPages = plan.startPages.map { max(0, $0 - PlannerBook.length(PlannerBook.refs(gone, quran: QuranData.shared.quran))) }
        }
        if mark.day != plan.dayKey {
            plan.dayStartCompleted = max(0, plan.dayStartCompleted - taken)
            if let counted = plan.history?[mark.day] { plan.history?[mark.day] = counted > taken ? counted - taken : nil }
        }
        plan.marks = plan.marks?.filter { $0.id != id }
        quranPlan = plan
    }

    /// `unmarkRevision`, for the khatm.
    @MainActor
    func unmarkKhatm(_ keys: Set<Int>) -> (() -> Void)? {
        let before = quranPlan, gone = unmarkKhatmAyahs(keys)
        guard !gone.isEmpty else { return nil }
        return { [weak self] in
            guard let self else { return }
            for key in gone { self.markKhatmAyahComplete(surah: key / 1000, ayah: key % 1000) }
            // Where today and the plan were counted from, which the smaller total had moved (`settleQuranPlan`).
            if var plan = self.quranPlan, let before, plan.dayKey == before.dayKey {
                plan.dayStartCompleted = before.dayStartCompleted
                plan.startCompleted = before.startCompleted
                plan.startPages = before.startPages
                plan.portion = before.portion
                self.quranPlan = plan
            }
            self.objectWillChange.send()
        }
    }
}

// MARK: - The Quran in juz and surahs

/// The ayahs of one surah that fall in one juz: what the revision's list is made of. Most surahs are one piece; one
/// that runs across juz is a piece in each.
struct RevisionPart: Identifiable, Equatable {
    let juz: Int
    let surah: Int
    let name: String
    let arabic: String
    let first: Int
    let last: Int
    let pages: Int
    /// The juz holds the whole surah.
    let isWhole: Bool

    var id: Int { Self.id(juz: juz, surah: surah) }
    var count: Int { last - first + 1 }
    var keys: [Int] { (first...last).map { Settings.revisionKey(surah: surah, ayah: $0) } }

    static func id(juz: Int, surah: Int) -> Int { juz * 1000 + surah }

    /// Juz 30, where most people who know part of the Quran begin: what a new plan starts from.
    static let lastJuz = Set((78...114).map { id(juz: 30, surah: $0) })

    /// The pieces a saved plan holds.
    static func ids(in scope: QuranRevisionPlan.Scope, quran: [Surah]) -> Set<Int> {
        switch scope {
        case .parts(let ids): return Set(ids)
        case .surahs(let ids): return Set(RevisionJuz.all(quran).flatMap(\.parts).filter { ids.contains($0.surah) }.map(\.id))
        case .juzRange(let from, let to): return Set(RevisionJuz.all(quran).filter { $0.id >= from && $0.id <= to }.flatMap(\.parts).map(\.id))
        }
    }

    /// The set those pieces make, said the shortest way: whole juz in a row, whole surahs, or the pieces themselves.
    static func scope(of ids: Set<Int>, quran: [Surah]) -> QuranRevisionPlan.Scope {
        let juz = RevisionJuz.all(quran), touched = juz.filter { $0.parts.contains { ids.contains($0.id) } }
        guard let first = touched.first?.id, let last = touched.last?.id else { return .surahs([]) }
        if last - first == touched.count - 1, touched.allSatisfy({ $0.parts.allSatisfy { ids.contains($0.id) } }) {
            return .juzRange(from: first, to: last)
        }
        let parts = juz.flatMap(\.parts), chosen = Set(parts.filter { ids.contains($0.id) }.map(\.surah))
        if parts.allSatisfy({ !chosen.contains($0.surah) || ids.contains($0.id) }) { return .surahs(chosen.sorted()) }
        return .parts(ids.sorted())
    }
}

/// One juz and the surahs in it, each cut to the ayahs that fall there.
struct RevisionJuz: Identifiable, Equatable {
    let id: Int
    let parts: [RevisionPart]

    var ids: Set<Int> { Set(parts.map(\.id)) }

    private static var kept: (key: String, juz: [RevisionJuz])?

    /// The thirty, in Hafs's ayahs (`QuranRevisionMath.ayahs` tells why), kept until the names change.
    static func all(_ quran: [Surah]) -> [RevisionJuz] {
        let key = "\(quran.count)|\(quran.first?.displayName ?? "")"
        if let kept, kept.key == key { return kept.juz }
        var parts: [Int: [RevisionPart]] = [:]
        for surah in quran {
            let ayahs = surah.ayahs.filter { $0.existsInQiraah(nil, surahID: surah.id) }
            let byJuz = Dictionary(grouping: ayahs) { $0.juz ?? 0 }
            for juz in byJuz.keys.sorted() where juz > 0 {
                guard let held = byJuz[juz], let first = held.map(\.id).min(), let last = held.map(\.id).max() else { continue }
                parts[juz, default: []].append(RevisionPart(juz: juz, surah: surah.id, name: surah.displayName, arabic: surah.nameArabic,
                                                            first: first, last: last, pages: Set(held.compactMap(\.page)).count,
                                                            isWhole: held.count == ayahs.count))
            }
        }
        let juz = parts.keys.sorted().map { RevisionJuz(id: $0, parts: parts[$0] ?? []) }
        if !juz.isEmpty { kept = (key, juz) }
        return juz
    }
}
#endif
