#if os(iOS)
import SwiftUI

// Making a plan, and changing one (Abu, 2027-01-01: "I can choose where to start"): where to start, when to finish and
// when to be reminded, each with an answer already in it, so Start Plan works untouched. The map over them redraws with
// every choice.

// MARK: - The khatm

struct PlannerKhatmSetup: View {
    /// Adjust Plan: the plan that is running, with its start and its goal filled in.
    let isAdjusting: Bool
    /// The plan was started, or its changes saved.
    let done: () -> Void

    private let settings = Settings.shared
    @ObservedObject private var quranData = QuranData.shared
    @Environment(\.appearance) private var appearance

    enum Start: Equatable {
        /// Where the running plan began.
        case kept
        /// The place last read in the app.
        case lastRead
        /// The Beginning, or the first page not read yet.
        case beginning
        case place(Int)
    }

    private enum Goal: String, CaseIterable, Identifiable {
        case byDate = "Finish by Date"
        case fixedPace = "Daily Amount"
        var id: String { rawValue }
    }

    @State private var start: Start
    /// "Already Read": what stands before the start is marked, and the plan ends at An-Nas.
    @State private var isBeforeRead = false
    @State private var goal: Goal
    @State private var targetDate: Date
    @State private var pagesPerDay: Int
    @State private var reminder = PlannerReminderDraft()
    @State private var showingFreshStart = false

    init(isAdjusting: Bool, done: @escaping () -> Void) {
        self.isAdjusting = isAdjusting
        self.done = done
        let plan = isAdjusting ? Settings.shared.quranPlan : nil, today = Calendar.current.startOfDay(for: Date())
        _start = State(initialValue: isAdjusting ? .kept : .beginning)
        _goal = State(initialValue: plan != nil && plan?.endDate == nil ? .fixedPace : .byDate)
        // A date already past is no goal to save again: the picker cannot show it, so it showed today while the plan
        // kept last week (2026-12-26).
        let end = plan?.endDate.flatMap { Calendar.current.startOfDay(for: $0) >= today ? $0 : nil }
        _targetDate = State(initialValue: end ?? Self.date(in: plan == nil ? 60 : 30))
        _pagesPerDay = State(initialValue: plan.map { min(max(Int($0.dailyPages.rounded()), 1), 60) } ?? 10)
    }

    private static func date(in days: Int) -> Date { Calendar.current.date(byAdding: .day, value: days - 1, to: Date()) ?? Date() }

    // MARK: The plan as it is being chosen

    private struct Draft {
        /// The ayah it begins at.
        var start: Int
        /// The ayahs before it that are not read yet.
        var before: [PlannerBook.Ref]
        var left: [PlannerBook.Ref]
        var days: [PlannerDay]
        var content: PlannerMapContent
    }

    private var hasMarks: Bool { settings.khatmCompletedAyahCount > 0 }

    /// The first page not read yet, at the surah it is not read in; the beginning once all of it is.
    private func beginning(_ quran: [Surah]) -> Int {
        guard let next = PlannerBook.all(quran).first(where: { !PlannerKind.khatm.isDone($0.key) }) else { return 1_001 }
        return PlannerBook.start(surah: next.surahID, page: next.page, quran: quran) ?? next.key
    }

    private func lastRead(_ quran: [Surah]) -> Int? {
        let place = ReadingState.shared
        guard place.lastReadSurah > 0, let ref = PlannerBook.ref(Settings.revisionKey(surah: place.lastReadSurah, ayah: max(place.lastReadAyah, 1)), quran: quran) else { return nil }
        return PlannerBook.start(surah: ref.surahID, page: ref.page, quran: quran)
    }

    private func key(_ start: Start, _ quran: [Surah]) -> Int {
        switch start {
        // A plan saved before a start could be chosen reads from the beginning, whatever it has reached.
        case .kept: return settings.quranPlan?.start ?? 1_001
        case .beginning: return beginning(quran)
        case .lastRead: return lastRead(quran) ?? beginning(quran)
        case .place(let key): return key
        }
    }

    private func draft(_ quran: [Surah]) -> Draft {
        let all = PlannerBook.all(quran), start = key(start, quran)
        let unread = PlannerBook.turned(all.filter { !PlannerKind.khatm.isDone($0.key) }, to: start, quran: quran)
        let place = all.firstIndex { $0.key == start } ?? 0, first = Set(all[..<place].map(\.key))
        let before = unread.filter { first.contains($0.key) }
        let marks = isBeforeRead ? Set(before.map(\.key)) : []
        let left = isBeforeRead ? unread.filter { !marks.contains($0.key) } : unread
        let share = Double(pagesPerDay)
        let days = goal == .byDate ? PlannerPortions.days(left, over: QuranPlannerMath.daysLeft(until: targetDate))
            : PlannerPortions.days(left, from: Date(), limit: .max) { _, _ in share }
        let content = PlannerMapContent(all, today: Set(days.first?.refs.map(\.key) ?? []), start: start == all.first?.key ? nil : start, quran: quran) {
            PlannerKind.khatm.isDone($0) || marks.contains($0)
        }
        return Draft(start: start, before: before, left: left, days: days, content: content)
    }

    // MARK: The page

    var body: some View {
        let quran = quranData.quran, draft = draft(quran)
        Section {
            VStack(alignment: .leading, spacing: 14) {
                PlannerSetupHead(title: isAdjusting ? String(localized: "Your Plan") : String(localized: "Plan Your Khatm"),
                                 line: summary(draft), detail: first(draft, quran))
                PlannerMap(content: draft.content, isDraft: true, isNew: !isAdjusting)
            }
            .padding(.vertical, 6)
        }
        .themedListRowBackground()

        startSection(draft, quran)
        if !draft.before.isEmpty { beforeSection(draft, quran) }
        finishSection

        if !isAdjusting { PlannerReminderStep(draft: $reminder) }

        Section {
            Button {
                settings.hapticFeedback()
                // Every ayah is marked already (a khatm finished before any plan was made): a plan on top of it has
                // nothing to read, so the marks are asked about first (2026-12-25).
                if !isAdjusting, draft.left.isEmpty, draft.before.isEmpty { showingFreshStart = true } else { save(draft) }
            } label: {
                Text(isAdjusting ? "Save Changes" : "Start Plan")
                    .font(.headline)
            }
            .buttonStyle(.glassAction)
            .listRowSeparator(.hidden)
            .confirmationDialog("Start a new khatm?", isPresented: $showingFreshStart, titleVisibility: .visible) {
                Button("Reset Progress and Start Again", role: .destructive) {
                    settings.resetAllKhatmProgress()
                    save(self.draft(quranData.quran))
                }
            } message: {
                Text("This resets khatm progress to zero so a fresh plan can begin.")
            }
        }
        .themedListRowBackground()
    }

    /// "10 pages a day, done on February 26".
    private func summary(_ draft: Draft) -> String {
        guard let last = draft.days.last else { return String(localized: "Every page is marked as read.") }
        let share = goal == .byDate ? PlannerBook.length(draft.left) / Double(max(draft.days.count, 1)) : Double(pagesPerDay)
        return PlannerWords.pace(share, until: last.date)
    }

    private func first(_ draft: Draft, _ quran: [Surah]) -> String? {
        guard let refs = draft.days.first?.refs, !isAdjusting else { return nil }
        return String(localized: "First day: \(PlannerWords.names(refs, quran: quran)), \(PlannerWords.wholePages(refs)).")
    }

    // MARK: 1. Start

    private func place(_ key: Int, _ quran: [Surah]) -> String {
        guard let ref = PlannerBook.ref(key, quran: quran), let surah = quran.first(where: { $0.id == ref.surahID }) else { return "" }
        return surah.numberedName + " · " + String(localized: "Page \(ref.page ?? 1)")
    }

    private func startSection(_ draft: Draft, _ quran: [Surah]) -> some View {
        let beginning = beginning(quran), last = lastRead(quran)
        var chosen: Int?
        if case .place(let key) = start { chosen = key }
        return Section {
            if isAdjusting {
                PlannerChoiceRow(title: String(localized: "Where You Began"), caption: place(key(.kept, quran), quran), isOn: start == .kept) { start = .kept }
            }
            if let last, last != (isAdjusting ? key(.kept, quran) : beginning) {
                PlannerChoiceRow(title: String(localized: "Where I Am"), caption: place(last, quran), isOn: start == .lastRead) { start = .lastRead }
                    .accessibilityIdentifier("plannerStartLastRead")
            }
            if !isAdjusting {
                PlannerChoiceRow(title: hasMarks ? String(localized: "The First Page Not Read") : String(localized: "The Beginning"),
                                 caption: place(beginning, quran), isOn: start == .beginning) { start = .beginning }
                    .accessibilityIdentifier("plannerStartBeginning")
            }
            NavigationLink(destination: LazyDestination {
                PlannerSurahPicker(surahs: quran, chosen: chosen.map { $0 / 1000 }) { surah in
                    if let key = PlannerBook.start(surah: surah, quran: quran) { start = .place(key) }
                }
            }) {
                PlannerChoiceLabel(title: String(localized: "Choose a Surah"), caption: chosen.map { place($0, quran) } ?? String(localized: "Any surah, and any page in it"),
                                   isOn: chosen != nil)
            }
            .accessibilityIdentifier("plannerStartChoose")

            if let chosen, let pages = pages(of: chosen / 1000, quran), pages.count > 1 {
                Picker("From Page", selection: Binding(
                    get: { PlannerBook.ref(chosen, quran: quran)?.page ?? pages.lowerBound },
                    set: { page in
                        settings.hapticFeedback()
                        if let key = PlannerBook.start(surah: chosen / 1000, page: page, quran: quran) { start = .place(key) }
                    })) {
                    ForEach(Array(pages), id: \.self) { Text(verbatim: "\($0)".localizedDigits).tag($0) }
                }
                .pickerStyle(.menu)
                .tint(appearance.accent)
                .accessibilityIdentifier("plannerStartPage")
            }
        } header: {
            Text("START")
        } footer: {
            if hasMarks { Text("Pages you have already read are skipped.") }
        }
        .themedListRowBackground()
    }

    private func pages(of surah: Int, _ quran: [Surah]) -> ClosedRange<Int>? {
        let pages = PlannerBook.all(quran).lazy.filter { $0.surahID == surah }.compactMap(\.page)
        guard let low = pages.min(), let high = pages.max() else { return nil }
        return low...high
    }

    private func beforeSection(_ draft: Draft, _ quran: [Surah]) -> some View {
        let count = PlannerWords.pageCount(draft.before)
        return Section {
            PlannerChoiceRow(title: String(localized: "Read It at the End"), caption: String(localized: "After An-Nas: \(PlannerWords.names(draft.before, quran: quran))"),
                             isOn: !isBeforeRead) { isBeforeRead = false }
                .accessibilityIdentifier("plannerBeforeLater")
            PlannerChoiceRow(title: String(localized: "Already Read"),
                             caption: count == 1 ? String(localized: "Marks \(count) page as read. You can undo it.") : String(localized: "Marks \(count) pages as read. You can undo it."),
                             isOn: isBeforeRead) { isBeforeRead = true }
                .accessibilityIdentifier("plannerBeforeRead")
        } header: {
            Text("WHAT COMES BEFORE")
        }
        .themedListRowBackground()
    }

    // MARK: 2. Finish

    private var finishSection: some View {
        Section {
            Picker("Goal", selection: $goal) {
                ForEach(Goal.allCases) { Text($0.rawValue.localizedDisplay).tag($0) }
            }
            .pickerStyle(.segmented)
            .listRowSeparator(.hidden)

            if goal == .byDate {
                HStack(spacing: 8) {
                    preset(String(localized: "1 Month"), days: 30)
                    preset(String(localized: "2 Months"), days: 60)
                    preset(String(localized: "3 Months"), days: 90)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
                .listRowSeparator(.hidden)

                DatePicker("Finish by", selection: $targetDate, in: Date()..., displayedComponents: .date)
                    .listRowSeparator(.hidden)
            } else {
                Stepper(value: $pagesPerDay, in: 1...60) {
                    Text(pagesPerDay == 1 ? String(localized: "\(pagesPerDay) page a day") : String(localized: "\(pagesPerDay) pages a day"))
                        .monospacedDigit()
                }
                .listRowSeparator(.hidden)
            }
        } header: {
            Text("FINISH")
        } footer: {
            Text("Miss a day and the days after it make room.")
        }
        .themedListRowBackground()
    }

    private func preset(_ label: String, days: Int) -> some View {
        let isOn = Calendar.current.isDate(targetDate, inSameDayAs: Self.date(in: days))
        return Button {
            settings.hapticFeedback()
            targetDate = Self.date(in: days)
        } label: {
            Text(label.localizedDigits)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.accentChip(filled: isOn))
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }

    // MARK: Saving

    private func save(_ draft: Draft) {
        let quran = quranData.quran, read = settings.khatmCompletedAyahCount
        let end = goal == .byDate ? targetDate : nil, pace = goal == .fixedPace ? pagesPerDay : nil
        // A pace in ayahs, for a phone on an older version that shares the plan.
        let ayahs = pace.map { Int((Double($0) * 6236 / Double(PlannerBook.pages)).rounded()) }
        if isAdjusting, var plan = settings.quranPlan {
            // Its history and today's progress stay.
            (plan.endDate, plan.pagesPerDay, plan.ayahsPerDay) = (end, pace, ayahs)
            if start != .kept { plan.start = draft.start }
            if isBeforeRead { settings.markKhatmBefore(draft.before.map(\.key), in: &plan) }
            settings.quranPlan = plan
            PlannerKind.khatm.remakePortion(quran)
            QuranPlannerReminder.refresh()
        } else {
            var plan = QuranPlan(startDate: Date(), endDate: end, ayahsPerDay: ayahs, dayKey: QuranPlan.dayKey(for: Date()), dayStartCompleted: read,
                                 startCompleted: read, completedDate: nil, history: [:], pagesPerDay: pace, startPages: KhatmLength.now(quran), start: draft.start)
            if isBeforeRead { settings.markKhatmBefore(draft.before.map(\.key), in: &plan) }
            withAnimation {
                settings.quranPlan = plan
                settings.settlePlanner()
            }
            reminder.save()
        }
        done()
    }
}

// MARK: - The revision

struct PlannerRevisionSetup: View {
    let isAdjusting: Bool
    let done: () -> Void

    private let settings = Settings.shared
    @ObservedObject private var quranData = QuranData.shared
    @Environment(\.appearance) private var appearance

    /// What the plan will hold (`RevisionPart.id`).
    @State private var parts: Set<Int>
    @State private var days: Int
    /// The surah each cycle begins with; nil is the first of the set.
    @State private var startSurah: Int?
    @State private var reminder = PlannerReminderDraft()

    init(isAdjusting: Bool, done: @escaping () -> Void) {
        self.isAdjusting = isAdjusting
        self.done = done
        let plan = isAdjusting ? Settings.shared.quranRevisionPlan : nil
        _parts = State(initialValue: plan.map { RevisionPart.ids(in: $0.scope, quran: QuranData.shared.quran) } ?? RevisionPart.lastJuz)
        _days = State(initialValue: plan?.cycleDays ?? 7)
        _startSurah = State(initialValue: plan?.start.map { $0 / 1000 })
    }

    var body: some View {
        let quran = quranData.quran, scope = RevisionPart.scope(of: parts, quran: quran)
        let refs = QuranRevisionMath.ayahs(in: scope, quran: quran)
        let start = refs.first { $0.surahID == startSurah } ?? refs.first
        // A cycle that is running goes on from what it has: its days are the ones left of the length being chosen.
        let isDone: (Int) -> Bool = { isAdjusting && PlannerKind.revision.isDone($0) }
        let gone = isAdjusting ? max((settings.quranRevisionPlan?.cycleDay() ?? 1) - 1, 0) : 0
        let order = PlannerBook.turned(refs.filter { !isDone($0.key) }, to: start?.key, quran: quran)
        let plan = PlannerPortions.days(order, over: max(days - gone, 1))

        Section {
            VStack(alignment: .leading, spacing: 14) {
                PlannerSetupHead(title: isAdjusting ? String(localized: "Your Plan") : String(localized: "Plan Your Revision"), line: summary(refs),
                                 detail: isAdjusting ? nil : plan.first.map { String(localized: "First day: \(PlannerWords.names($0.refs, quran: quran)), \(PlannerWords.wholePages($0.refs)).") })
                if !refs.isEmpty {
                    PlannerMap(content: PlannerMapContent(refs, today: Set(plan.first?.refs.map(\.key) ?? []), start: start?.key == refs.first?.key ? nil : start?.key,
                                                          quran: quran, isRead: isDone), isDraft: true, isNew: !isAdjusting)
                }
            }
            .padding(.vertical, 6)
        }
        .themedListRowBackground()

        Section {
            NavigationLink(destination: LazyDestination { RevisionPicker(chosen: $parts) }) {
                SettingsRowLabel(title: String(localized: "Choose Surahs by Juz"), systemImage: "checklist",
                                 subtitle: refs.isEmpty ? String(localized: "Pick at least one surah to revise.")
                                    : QuranRevisionMath.scopeLabel(scope, quran: quran) + " · " + PlannerWords.pageTotal(PlannerWords.pageCount(refs)))
            }
            .accessibilityIdentifier("revisionChooseSurahs")

            KhatmJuzBoard(shares: shares, current: nil, isChoosing: true) { juz in
                let ids = RevisionJuz.all(quran).first { $0.id == juz }?.ids ?? []
                withAnimation(.easeInOut(duration: 0.2)) {
                    if ids.isSubset(of: parts) { parts.subtract(ids) } else { parts.formUnion(ids) }
                }
            }
            .padding(.vertical, 4)
            .listRowSeparator(.hidden)

            if let start, Set(refs.map(\.surahID)).count > 1 {
                let surahs = Set(refs.map(\.surahID))
                NavigationLink(destination: LazyDestination {
                    PlannerSurahPicker(surahs: quran.filter { surahs.contains($0.id) }, chosen: start.surahID) { startSurah = $0 == refs.first?.surahID ? nil : $0 }
                }) {
                    SettingsRowLabel(title: String(localized: "Begin With"), systemImage: "flag.fill",
                                     subtitle: quran.first { $0.id == start.surahID }?.numberedName)
                }
                .accessibilityIdentifier("revisionStart")
            }
        } header: {
            Text("REVISE")
        } footer: {
            Text("Tap a juz to choose all of it. Leave out a surah you do not know in the list above.")
        }
        .themedListRowBackground()

        Section {
            HStack(spacing: 8) {
                preset(String(localized: "1 Week"), 7)
                preset(String(localized: "2 Weeks"), 14)
                preset(String(localized: "1 Month"), 30)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 2)
            .listRowSeparator(.hidden)

            Stepper(value: $days, in: 1...90) {
                Text(days == 1 ? "Every day" : "Every \(days) days")
                    .monospacedDigit()
            }
            .listRowSeparator(.hidden)
        } header: {
            Text("CYCLE")
        } footer: {
            Text("One full pass through the set. Then it begins again.")
        }
        .themedListRowBackground()

        if !isAdjusting { PlannerReminderStep(draft: $reminder) }

        Section {
            Button {
                settings.hapticFeedback()
                save(scope, start: start?.key == refs.first?.key ? nil : start?.key)
            } label: {
                Text(isAdjusting ? "Save Changes" : "Start Revision")
                    .font(.headline)
            }
            .buttonStyle(.glassAction)
            .disabled(refs.isEmpty)
            .listRowSeparator(.hidden)
        }
        .themedListRowBackground()
    }

    /// "3.3 pages a day, all 23 every 7 days".
    private func summary(_ refs: [PlannerBook.Ref]) -> String {
        guard !refs.isEmpty else { return String(localized: "Pick at least one surah to revise.") }
        let pace = PlannerWords.pace(PlannerBook.length(refs) / Double(max(days, 1)))
        return days == 1 ? String(localized: "\(pace), all of it every day") : String(localized: "\(pace), all of it every \(days) days")
    }

    /// How much of each juz is chosen, by its ayahs.
    private var shares: [Int: Double] {
        RevisionJuz.all(quranData.quran).reduce(into: [:]) { shares, juz in
            let all = juz.parts.reduce(0) { $0 + $1.count }
            let chosen = juz.parts.reduce(0) { $0 + (parts.contains($1.id) ? $1.count : 0) }
            shares[juz.id] = all > 0 ? Double(chosen) / Double(all) : 0
        }
    }

    private func preset(_ label: String, _ length: Int) -> some View {
        Button {
            settings.hapticFeedback()
            days = length
        } label: {
            Text(label.localizedDigits)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.accentChip(filled: days == length))
        .accessibilityAddTraits(days == length ? [.isSelected] : [])
    }

    private func save(_ scope: QuranRevisionPlan.Scope, start: Int?) {
        guard !scope.isEmpty else { return }
        let today = Calendar.current.startOfDay(for: Date())
        if isAdjusting, var plan = settings.quranRevisionPlan {
            // The cycle and its progress stay; marks outside a changed set are dropped.
            if plan.scope != scope {
                settings.pruneRevisionProgress(to: scope)
                plan.narrow(to: scope, revised: settings.revisionRevisedCache)
            }
            plan.cycleDays = days
            plan.start = start
            // Still past its length with the days just chosen: they are counted from today, the marks kept. "Adjust the
            // cycle to give it more days" left a cycle 20 days old as overdue as it was (2026-12-26).
            if plan.daysOverdue() > 0 { plan.cycleStartDate = today }
            settings.quranRevisionPlan = plan
            PlannerKind.revision.remakePortion(quranData.quran)
            QuranPlannerReminder.refresh()
        } else {
            settings.resetRevisionProgress()
            withAnimation {
                settings.quranRevisionPlan = QuranRevisionPlan(scope: scope, cycleDays: days, startDate: today, cycleStartDate: today, cyclesCompleted: 0,
                                                               dayKey: QuranPlan.dayKey(for: Date()), dayStartRevised: 0, carriedToday: 0, history: [:],
                                                               revisedBeforeToday: [], start: start)
                settings.settlePlanner()
            }
            reminder.save()
        }
        done()
    }
}

// MARK: - Shared pieces

/// What the plan comes to, over its map.
private struct PlannerSetupHead: View {
    let title: String
    let line: String
    var detail: String?

    @Environment(\.appearance) private var appearance

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: title)
                .font(.title2.weight(.bold))
            Text(verbatim: line.localizedDigits)
                .font(.headline)
                .foregroundStyle(appearance.accent)
            if let detail {
                Text(verbatim: detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plannerSetupSummary")
    }
}

/// One of a few answers: its name, what it comes to, and a checkmark on the one that is chosen.
private struct PlannerChoiceRow: View {
    let title: String
    let caption: String
    let isOn: Bool
    let choose: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { choose() }
        } label: {
            PlannerChoiceLabel(title: title, caption: caption, isOn: isOn)
        }
        .buttonStyle(.plain)
    }
}

private struct PlannerChoiceLabel: View {
    let title: String
    let caption: String
    let isOn: Bool

    @Environment(\.appearance) private var appearance

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .foregroundStyle(.primary)
                Text(verbatim: caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            // Always there, so a caption never rewraps as the choice moves.
            Image(systemName: "checkmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(appearance.accent)
                .opacity(isOn ? 1 : 0)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }
}

/// The reminder as it will be once the plan starts: on, at noon, until something else is chosen.
struct PlannerReminderDraft {
    var isOn: Bool
    var minutes: Int

    init() {
        // One reminder speaks for both plans: beside a plan that is running, it is as that one has it.
        let isRunning = PlannerKind.allCases.contains(where: \.isRunning)
        isOn = isRunning ? QuranPlannerReminder.isOn : true
        minutes = QuranPlannerReminder.minutes
    }

    /// The plan has started and runs either way. Permission is asked for now if it never was, and a no leaves the plan
    /// without a reminder.
    @MainActor
    func save() {
        guard isOn else {
            UserDefaults.standard.set(false, forKey: QuranPlannerReminder.enabledKey)
            QuranPlannerReminder.cancel()
            return
        }
        let minutes = minutes
        Task { @MainActor in
            // With the app's own Allow Notifications off iOS is never asked: the choice is kept until that is back on.
            let isAllowed = Settings.shared.notificationsEnabled ? await Settings.shared.requestNotificationAuthorization() : true
            if isAllowed {
                QuranPlannerReminder.turnOn(minutes: minutes)
            } else {
                UserDefaults.standard.set(false, forKey: QuranPlannerReminder.enabledKey)
                QuranPlannerReminder.cancel()
            }
        }
    }
}

private struct PlannerReminderStep: View {
    @Binding var draft: PlannerReminderDraft

    var body: some View {
        Section {
            SettingsToggle(String(localized: "Daily Reminder"), isOn: $draft.isOn)
                .listRowSeparator(.hidden)
            if draft.isOn {
                DatePicker("Time", selection: QuranPlannerReminder.clock($draft.minutes), displayedComponents: .hourAndMinute)
                    .environment(\.locale, ClockFormat.locale)
                    .listRowSeparator(.hidden)
            }
        } header: {
            Text("REMINDER")
        } footer: {
            Text("It names the surahs and pages of the day.")
        }
        .themedListRowBackground()
    }
}

/// A surah to begin at, from all of them or from a revision's own.
struct PlannerSurahPicker: View {
    let surahs: [Surah]
    let chosen: Int?
    let choose: (Int) -> Void

    @Environment(\.pageOpening) private var pageOpening
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var searchText = ""
    @State private var didLand = false

    private var shown: [Surah] {
        let search = searchText.trimmingCharacters(in: .whitespaces)
        guard !search.isEmpty else { return surahs }
        let number = Int(search.normalizingArabicIndicDigitsToWestern)
        return surahs.filter { surah in number.map { surah.id == $0 } ?? surah.isNamed(search) }
    }

    var body: some View {
        let shown = shown
        ScrollViewReader { proxy in
            List {
                if shown.isEmpty {
                    EmptyStateView("No surahs match your search.", symbol: "magnifyingglass")
                } else {
                    Section { ForEach(shown) { row($0).id($0.id) } }
                        .themedListRowBackground()
                }
            }
            .applyConditionalListStyle()
            .adaptiveSafeArea(edge: .bottom) {
                SearchBar(text: $searchText, placeholder: String(localized: "Surah name or number"))
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            }
            .onAppear {
                guard !didLand else { return }
                didLand = true
                if let chosen, chosen != surahs.first?.id { pageOpening.whenBuilt { proxy.scrollTo(chosen, anchor: .center) } }
            }
        }
        .navigationTitle("Choose a Surah")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ surah: Surah) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            choose(surah.id)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: surah.numberedName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Page \(PlannerBook.ref(surah.id * 1000 + 1, quran: QuranData.shared.quran)?.page ?? 1)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if typeSize.isAccessibilitySize { arabic(surah) }
                }
                Spacer(minLength: 4)
                if !typeSize.isAccessibilitySize { arabic(surah) }
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(appearance.accent)
                    .opacity(surah.id == chosen ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(surah.id == chosen ? [.isSelected] : [])
        .accessibilityIdentifier("plannerSurah\(surah.id)")
    }

    @ViewBuilder private func arabic(_ surah: Surah) -> some View {
        if !AppLanguage.isArabicScript {
            Text(Settings.shared.cleanedQuranArabic(surah.nameArabic))
                .arabicName(.subheadline, face: .quran)
                .foregroundStyle(.secondary)
        }
    }
}
#endif
