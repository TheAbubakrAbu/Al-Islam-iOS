#if os(iOS)
import SwiftUI

/// Behind the planner's Progress door: how far, this week, the streak, and the line to the finish.
struct PlannerProgressPage: View {
    let kind: PlannerKind
    let read: PlannerRead

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @Environment(\.appearance) private var appearance

    var body: some View {
        List {
            switch kind {
            case .khatm: if let plan = settings.quranPlan { khatm(plan) }
            case .revision: if let plan = settings.quranRevisionPlan { revision(plan) }
            }
        }
        .applyConditionalListStyle()
        .navigationTitle("Progress")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: How it stands

    /// Read since the day began. A day not settled yet (the first look after midnight) has nothing done in it.
    private static func doneToday(_ plan: QuranPlan) -> Int {
        plan.dayKey == QuranPlan.dayKey(for: Date()) ? max(0, Settings.shared.khatmCompletedAyahCount - plan.dayStartCompleted) : 0
    }

    /// Ahead of the straight line to its date, or behind it, in days. The chart on this page speaks of the same ones.
    static func daysAhead(_ plan: QuranPlan, quran: [Surah]) -> Double {
        KhatmRoad.lines(plan: plan, length: KhatmLength.of(plan, quran: quran), completed: Settings.shared.khatmCompletedAyahCount, doneToday: doneToday(plan)).daysAhead
    }

    /// For the door: "On track", "2 days behind", "Day 4 of 14".
    static func standing(_ kind: PlannerKind, quran: [Surah]) -> String? {
        switch kind {
        case .khatm:
            guard let plan = Settings.shared.quranPlan, plan.endDate != nil, !plan.isPastItsDate else { return nil }
            let ahead = daysAhead(plan, quran: quran), days = Int(ahead.magnitude.rounded())
            if days < 1 { return String(localized: "On track") }
            if ahead > 0 { return days == 1 ? String(localized: "\(days) day ahead") : String(localized: "\(days) days ahead") }
            return days == 1 ? String(localized: "\(days) day behind") : String(localized: "\(days) days behind")
        case .revision:
            guard let plan = Settings.shared.quranRevisionPlan, !Calendar.current.isDateInTomorrow(plan.cycleStartDate) else { return nil }
            return String(localized: "Day \(min(plan.cycleDay(), plan.cycleDays)) of \(plan.cycleDays)")
        }
    }

    // MARK: The khatm

    @ViewBuilder
    private func khatm(_ plan: QuranPlan) -> some View {
        let quran = quranData.quran, doneToday = Self.doneToday(plan), length = KhatmLength.of(plan, quran: quran)
        let completed = settings.khatmCompletedAyahCount, content = PlannerMapContent(.khatm, quran: quran)
        let days = QuranPlannerMath.daysElapsed(since: plan.startDate) + 1
        Section {
            share(String(localized: "\(Self.percent(length.completed, of: length.total))% of the pages"), pages: content.pagesRead, of: content.sheets.count, share: length.completed / max(length.total, 1),
                  since: String(localized: "Since \(PlannerWords.date(plan.startDate))") + " · " + (days == 1 ? String(localized: "\(days) day") : String(localized: "\(days) days")))

            week(Self.pages(history: plan.history, doneToday: doneToday, completed: completed, length: length))
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)

            khatmTiles(plan, length: length, doneToday: doneToday)
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)

            KhatmRoad(plan: plan, length: length, completed: completed, doneToday: doneToday)
                .listRowSeparator(.hidden)
        }
        .themedListRowBackground()

        if quran.count == 114 {
            Section {
                PlannerPages(kind: .read, atlas: PlannerPages.atlas(quran, key: "all") { _, _ in true },
                             share: PlannerPages.share(quran, holds: { _, _ in true }, done: { settings.isKhatmAyahComplete(surah: $0, ayah: $1) }), open: open)
            }
            .themedListRowBackground()
        }
    }

    private static func percent(_ done: Double, of all: Double) -> Int {
        let percent = Int(done / max(all, 1) * 100)
        // Begun is never 0%, and short of the whole is never 100%.
        return done > 0 ? min(max(percent, 1), done < all - 0.001 ? 99 : 100) : 0
    }

    /// The last seven days in pages: a hundred ayahs of Juz 30 are under a third of a hundred of Al-Baqarah.
    private static func pages(history: [String: Int]?, doneToday: Int, completed: Int, length: KhatmLength) -> [(label: String, pages: Double, isToday: Bool)] {
        var count = completed
        return QuranPlannerMath.lastSevenDays(history: history, doneToday: doneToday).reversed().map { day in
            let pages = length.at(count) - length.at(count - day.count)
            count -= day.count
            return (day.label, max(pages, day.count > 0 ? 0.1 : 0), day.isToday)
        }.reversed()
    }

    private func khatmTiles(_ plan: QuranPlan, length: KhatmLength, doneToday: Int) -> some View {
        let streak = QuranPlannerMath.streak(plan: plan, doneToday: doneToday)
        // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on each self-sizing
        // pass, which iOS 26 traps on.
        return SummaryTileGrid(columns: 2) {
            if let end = plan.endDate {
                let left = QuranPlannerMath.daysLeft(until: end)
                tile("\(left)", left == 1 ? String(localized: "day") : String(localized: "days"), String(localized: "Days Left"), "calendar")
                tile(Self.short(end), "", String(localized: "Finish By"), "flag.checkered")
            } else {
                let perDay = max(1, Int(plan.dailyPages.rounded()))
                tile("\(perDay)", perDay == 1 ? String(localized: "page") : String(localized: "pages"), String(localized: "Daily Amount"), "book")
                // The last day of the list behind Every Day, so the two never disagree.
                tile(Self.short(PlannerKind.khatm.comingDays(quranData.quran).last?.date ?? Date()), "", String(localized: "Projected"), "flag.checkered")
            }
            tile("\(streak)", streak == 1 ? String(localized: "day") : String(localized: "days"), String(localized: "Streak"), "flame.fill")
            if plan.endDate != nil {
                let ahead = Self.daysAhead(plan, quran: quranData.quran), days = Int(ahead.magnitude.rounded())
                let unit = days == 1 ? String(localized: "day") : String(localized: "days")
                if days < 1 {
                    tile(String(localized: "On track"), "", String(localized: "Pace"), "checkmark.circle.fill")
                } else if ahead > 0 {
                    tile("\(days)", unit, String(localized: "Ahead"), "hare.fill")
                } else {
                    tile("\(days)", unit, String(localized: "Behind"), "tortoise.fill")
                }
            } else {
                let pages = Int((length.at(settings.khatmCompletedAyahCount) - length.at(settings.khatmCompletedAyahCount - doneToday)).rounded())
                tile("\(pages)", pages == 1 ? String(localized: "page") : String(localized: "pages"), String(localized: "Read Today"), "text.book.closed.fill")
            }
        }
    }

    // MARK: The revision

    @ViewBuilder
    private func revision(_ plan: QuranRevisionPlan) -> some View {
        let quran = quranData.quran, refs = PlannerKind.revision.set(quran), revised = settings.revisionRevisedCount
        let doneToday = plan.dayKey == QuranPlan.dayKey(for: Date()) ? QuranRevisionMath.doneToday(plan: plan, revisedCount: revised) : 0
        let content = PlannerMapContent(.revision, quran: quran), all = PlannerBook.length(refs)
        let done = PlannerBook.length(refs.filter { PlannerKind.revision.isDone($0.key) })
        Section {
            share(String(localized: "\(Self.percent(done, of: all))% of \(QuranRevisionMath.scopeLabel(plan.scope, quran: quran))"), pages: content.pagesRead, of: content.sheets.count, share: done / max(all, 0.001),
                  since: plan.cycleDays == 1 ? String(localized: "Every day since \(PlannerWords.date(plan.startDate))") : String(localized: "Every \(plan.cycleDays) days since \(PlannerWords.date(plan.startDate))"))

            week(QuranPlannerMath.lastSevenDays(history: plan.history, doneToday: doneToday).map { ($0.label, Double($0.count), $0.isToday) })
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)

            revisionTiles(plan, doneToday: doneToday)
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)
        }
        .themedListRowBackground()

        if quran.count == 114, !plan.scope.isEmpty {
            Section {
                PlannerPages(kind: .revised, atlas: PlannerPages.atlas(quran, key: "\(plan.scope)", holds: plan.scope.holds),
                             share: PlannerPages.share(quran, holds: plan.scope.holds, done: { settings.isRevisionAyahRevised(surah: $0, ayah: $1) }), open: open)
            }
            .themedListRowBackground()
        }
    }

    private func revisionTiles(_ plan: QuranRevisionPlan, doneToday: Int) -> some View {
        let streak = QuranPlannerMath.streak(history: plan.history, doneToday: doneToday)
        let begins = Calendar.current.isDateInTomorrow(plan.cycleStartDate), left = plan.daysLeftInCycle(), day = min(plan.cycleDay(), plan.cycleDays)
        return SummaryTileGrid(columns: 2) {
            // The last cycle was finished today, and this one is tomorrow's to begin.
            tile(begins ? String(localized: "Tomorrow") : String(localized: "Day \(day)"), begins ? "" : String(localized: "of \(plan.cycleDays)"),
                 String(localized: "Cycle \(plan.cyclesCompleted + 1)"), "arrow.triangle.2.circlepath")
            tile("\(left)", left == 1 ? String(localized: "day") : String(localized: "days"), String(localized: "Days Left"), "calendar")
            tile("\(streak)", streak == 1 ? String(localized: "day") : String(localized: "days"), String(localized: "Streak"), "flame.fill")
            tile("\(plan.cyclesCompleted)", plan.cyclesCompleted == 1 ? String(localized: "pass") : String(localized: "passes"), String(localized: "Completed"), "checkmark.seal.fill")
        }
    }

    // MARK: Pieces

    /// Opens the reader on a page tapped in the picture, once the sheet is down.
    private func open(_ sheet: MushafAtlas.Sheet) {
        settings.hapticFeedback()
        read(sheet.firstSurah, sheet.firstAyah)
    }

    private func share(_ title: String, pages: Int, of all: Int, share: Double, since: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // The count drops under the line when the two miss one line, never the line shrunk.
            BesideOrBelow(spacing: 24) {
                Text(verbatim: title.localizedDigits)
                    .font(.headline)
                    .foregroundStyle(appearance.accent)
            } value: {
                Text("\(pages) of \(all) pages")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: min(max(share, 0), 1))
                .tint(appearance.accent)
            Text(verbatim: since.localizedDigits)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .listRowSeparator(.hidden)
        .accessibilityElement(children: .combine)
    }

    private func tile(_ value: String, _ unit: String, _ label: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.caption)
                    .foregroundStyle(settings.accentColor.accent2)
                // The tiles are equals, one height a row: a second line rather than a shrink (Abu, 2026-12-10).
                Text(label.localizedUppercase)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value.localizedDigits)
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        // As tall as its row, whichever tile's unit wraps.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .contentSurface(rectangle: true)
    }

    /// The last seven days as small bars: "did I keep up this week", at a glance.
    private func week(_ days: [(label: String, pages: Double, isToday: Bool)]) -> some View {
        let peak = max(days.map(\.pages).max() ?? 0, 0.01), hasAny = days.contains { $0.pages > 0 }
        return HStack(alignment: .bottom, spacing: 10) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(day.pages > 0 ? appearance.accent.opacity(day.isToday ? 1 : 0.6) : Color.secondary.opacity(0.16))
                        .frame(height: day.pages > 0 ? max(6, 28 * CGFloat(day.pages / peak)) : 4)
                        .frame(maxWidth: .infinity)
                    Text(day.label)
                        .font(.caption2.weight(day.isToday ? .bold : .regular))
                        .foregroundStyle(day.isToday ? AnyShapeStyle(appearance.accent) : AnyShapeStyle(.secondary))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: day.label))
                .accessibilityValue(day.pages > 0 ? Text("Done") : Text("Not done"))
            }
        }
        // Nothing read this week yet: no room kept for bars that are not there.
        .frame(height: hasAny ? 48 : nil, alignment: .bottom)
    }

    private static func short(_ date: Date) -> String { date.formatted(.dateTime.month(.abbreviated).day()) }
}
#endif
