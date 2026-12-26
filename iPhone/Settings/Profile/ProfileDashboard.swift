#if os(iOS)
import SwiftUI

// The profile's activity surfaces, fed by ActivityLog: today's three rings (read, listen, dhikr),
// the streak with its monthly freeze, the last seven days as stacked bars, twelve weeks as a grid,
// the milestone ladder, and an analytics screen that filters every chart by day, week, month, year
// or lifetime. Every number is derived from what the reader actually did; nothing is padded.
// Apple-Activity-leaning, one accent, per-kind opacity steps. After Tilawa's profile (Jamil
// Hammoudeh).

private enum ActivityGoal {
    /// Today's targets the rings fill toward: the reading plan's own daily amount when a plan is
    /// running, otherwise a modest default; one surah listened; a hundred counts of dhikr. The plan
    /// is read unobserved: the card refreshes it on appear and on every summary publish, which is
    /// enough for a value that changes from the planner screen.
    @MainActor
    static func read() -> Int {
        // The reading plan is the Quran planner's (HAS_QURAN); without it the default stands.
        #if HAS_QURAN
        if var plan = Settings.shared.quranPlan {
            let surahs = QuranData.shared.quran
            let total = QuranPlannerMath.totalAyahs(quran: surahs)
            // The stored plan's day is still yesterday until the Quran tab has settled it, so on a new
            // day the ring's goal was worked out from yesterday's morning total while "Today's target"
            // on the same page rolled its own copy first: 216 beside 208 (2026-12-26). The same roll,
            // on a copy.
            let todayKey = QuranPlan.dayKey(for: Date())
            if plan.dayKey != todayKey {
                let completed = Settings.shared.khatmTotalCompleted(in: surahs)
                plan.dayStartCompleted = max(0, completed - (plan.history?[todayKey] ?? 0))
                plan.dayKey = todayKey
            }
            let target = QuranPlannerMath.todayTarget(plan: plan, totalAyahs: total, dayStartCompleted: plan.dayStartCompleted)
            if target > 0 { return target }
        }
        #endif
        return 10
    }
    static let listen = 1
    static let dhikr = 100
}

private extension ActivityKind {
    /// The one accent, stepped by kind so a stacked bar still reads.
    func tint(_ accent: Color) -> Color {
        switch self {
        case .read: return accent
        case .listen: return accent.opacity(0.7)
        case .dhikr: return accent.opacity(0.45)
        case .hadith: return accent.opacity(0.28)
        }
    }
}

// MARK: - The card on the profile

/// Reads the log's maintained `Summary` and the appearance snapshot, nothing else: it used to walk
/// the streak and allocate formatters per body, and observe Settings and QuranData for an accent
/// and a surah count.
struct ActivityDashboardCard: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var log = ActivityLog.shared

    /// The rings fill from zero once per screen visit, never again on a scroll back into view, and
    /// not at all when animations are reduced.
    @State private var animatedIn = false

    private var accent: Color { appearance.accent }

    var body: some View {
        let _ = RenderCounter.hit("ActivityDashboardCard")
        let summary = log.summary
        let streak = summary.streak
        let readGoal = ActivityGoal.read()
        let rings: [(kind: ActivityKind, done: Int, goal: Int)] = [
            (.read, summary.today[.read] ?? 0, readGoal),
            (.listen, summary.today[.listen] ?? 0, ActivityGoal.listen),
            (.dhikr, summary.today[.dhikr] ?? 0, ActivityGoal.dhikr),
        ]
        let animated = !appearance.reduceAnimations
        let filled = animatedIn || !animated

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                AccentIconChip(systemImage: "chart.bar.fill", size: 24)
                Text("Activity")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                // Greyed while Your Stats is open behind this page: from a Stats page's View All, its title
                // menu and this door would otherwise walk into each other forever.
                OpenScreenLink(screen: .yourStats, captionless: true) {
                    StatsHost(.you)
                } label: {
                    HStack(spacing: 3) {
                        Text("Your Stats")
                        Image(systemName: "chevron.forward")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundColor(accent)
                }
                .buttonStyle(.plain)
            }

            // Today: three rings, and what they stand for.
            HStack(spacing: 16) {
                ZStack {
                    ForEach(Array(rings.enumerated()), id: \.offset) { index, ring in
                        let fraction = ring.goal > 0 ? min(1, Double(ring.done) / Double(ring.goal)) : 0
                        ActivityRing(fraction: filled ? fraction : 0, color: ring.kind.tint(accent), lineWidth: 9, animated: animated)
                            .padding(CGFloat(index) * 13)
                    }
                }
                .frame(width: 96, height: 96)
                .placedAsOnePiece()

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(rings.enumerated()), id: \.offset) { _, ring in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(ring.kind.tint(accent))
                                .frame(width: 8, height: 8)
                            Text(ring.kind.title)
                                .font(.caption.weight(.semibold))
                            Spacer(minLength: 4)
                            Text("\(ring.done) / \(ring.goal)")
                                .font(.caption.monospacedDigit())
                                .foregroundColor(.secondaryOnGlass)
                        }
                        // "Read, 3 of 10 ayahs": the dot, the name and "3 / 10" were three stops.
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(ring.kind.title)
                        .accessibilityValue("\(ring.done) of \(ring.kind.amount(ring.goal))")
                    }
                    Text(Self.todayLine(summary.today))
                        .font(.caption2)
                        .foregroundColor(.secondaryOnGlass)
                        .padding(.top, 2)
                }
            }
            .onAppear {
                log.refreshSummaryIfDayChanged()
            }
            .task {
                // Before iOS 17 the rings wait for the first layout, or they slide in from the corner
                // (`placedAsOnePiece`).
                if #unavailable(iOS 17.0) { try? await Task.sleep(nanoseconds: 80_000_000) }
                if !animatedIn { animatedIn = true }
            }

            // The streak.
            HStack(spacing: 10) {
                streakStat("\(streak.current)".localizedDigits, String(localized: "Streak"), systemImage: "flame.fill",
                           spoken: (String(localized: "Activity streak"), Self.days(streak.current)))
                streakStat("\(streak.longest)".localizedDigits, String(localized: "Longest"), systemImage: "trophy.fill",
                           spoken: (String(localized: "Longest activity streak"), Self.days(streak.longest)))
                streakStat(streak.freezeUsed ? String(localized: "Used") : "1".localizedDigits, String(localized: "Freeze"), systemImage: "snowflake",
                           spoken: (String(localized: "Streak freeze"), streak.freezeUsed ? String(localized: "Used this month") : String(localized: "1 left this month")))
            }
            // The three one height, whichever label wraps.
            .fixedSize(horizontal: false, vertical: true)

            if UIDevice.current.userInterfaceIdiom != .phone, #available(iOS 16.0, *) {
                // An iPad and a Mac: the weeks beside the days. Across a whole page their squares came
                // out 65 pt wide, and twelve weeks filled the screen.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 20) {
                        VStack(alignment: .leading, spacing: 12) {
                            weekBars(summary, height: 102)
                            milestones(streak.current)
                        }
                        .frame(minWidth: 320, idealWidth: 320, maxWidth: .infinity)
                        weeks(summary)
                            .frame(width: 330)
                    }
                    stackedPictures(summary)
                }
            } else {
                stackedPictures(summary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .contentSurface(rectangle: true, interactive: false)
    }

    private func stackedPictures(_ summary: ActivityLog.Summary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            weekBars(summary)
            weeks(summary)
            milestones(summary.streak.current)
        }
    }

    private func weekBars(_ summary: ActivityLog.Summary, height: CGFloat = 56) -> some View {
        WeekBars(week: summary.week, accent: accent, height: height)
            .equatable()
    }

    private func weeks(_ summary: ActivityLog.Summary) -> some View {
        HeatmapGrid(totals: summary.recentTotals, todayWeekday: summary.todayWeekday,
                    weeks: appearance.isReducedTier ? 6 : 12, accent: accent)
            .equatable()
    }

    private func milestones(_ current: Int) -> some View {
        MilestoneLadder(current: current, accent: accent)
            .equatable()
    }

    private static func todayLine(_ today: [ActivityKind: Int]) -> String {
        let parts = ActivityKind.allCases.compactMap { kind -> String? in
            let n = today[kind] ?? 0
            return n > 0 ? kind.amount(n) : nil
        }
        return parts.isEmpty ? String(localized: "Nothing logged yet today.") : String(localized: "Today: \(parts.sentenceList { $0.joined(separator: ", ") }).")
    }

    private static func days(_ n: Int) -> String { n == 1 ? String(localized: "1 day") : String(localized: "\(n) days") }

    /// `spoken` is the stat's name and value for VoiceOver, which read the icon ("Snow Flurry") and
    /// every value in the row before any of the labels.
    private func streakStat(_ value: String, _ label: String, systemImage: String,
                            spoken: (label: String, value: String)) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.caption2.weight(.semibold))
                Text(value)
                    .font(.subheadline.weight(.bold).monospacedDigit())
            }
            .foregroundColor(accent)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondaryOnGlass)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent.opacity(0.08)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken.label)
        .accessibilityValue(spoken.value)
    }
}

struct ActivityRing: View {
    let fraction: Double
    let color: Color
    var lineWidth: CGFloat = 9
    /// Off under reduced animations: the ring is drawn at its fraction, no sweep.
    var animated = true

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            // Hidden at zero, not left out: an empty trim's round cap is a stray dot, and a ring that is
            // added when its fraction arrives is drawn at once instead of filling.
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(animated ? .easeOut(duration: 0.55) : nil, value: fraction)
                .opacity(fraction > 0 ? 1 : 0)
        }
        // A ring fills from the top, clockwise, in every language: read right to left, the turn above is
        // mirrored and the ring started at its foot.
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// The last seven days, one stacked bar each, kinds stepped in opacity. Plain values in, Equatable,
/// wrapped in `.equatable()`: the card's other rows re-render without touching it.
private struct WeekBars: View, Equatable {
    let week: [ActivityLog.DayCounts]
    let accent: Color
    var height: CGFloat = 56

    var body: some View {
        let peak = max(1, week.map(\.total).max() ?? 1)
        VStack(alignment: .leading, spacing: 6) {
            Text("THIS WEEK")
                .font(.caption2.weight(.bold))
                .foregroundColor(.secondaryOnGlass)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(week, id: \.key) { day in
                    VStack(spacing: 4) {
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            ForEach(ActivityKind.allCases.reversed(), id: \.self) { kind in
                                let n = day.counts[kind] ?? 0
                                if n > 0 {
                                    Rectangle()
                                        .fill(kind.tint(accent))
                                        .frame(height: max(2, height * CGFloat(n) / CGFloat(peak)))
                                }
                            }
                        }
                        .frame(height: height)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.05)))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        Text(day.weekdayLetter)
                            .font(.caption2)
                            .foregroundColor(.secondaryOnGlass)
                    }
                }
            }
            // Each kind's amount that day, which the bar shows only as heights.
            .dataSlotScrub(.horizontal, count: week.count, spacing: 6) { index in
                let day = week[index]
                let title = ActivityLog.date(fromKey: day.key)?.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
                    ?? day.weekdayLetter
                let lines = ActivityKind.allCases.compactMap { kind -> DataCallout.Line? in
                    let n = day.counts[kind] ?? 0
                    return n > 0 ? DataCallout.Line(value: kind.amount(n), color: kind.tint(accent)) : nil
                }
                return DataCallout(title, lines: lines.isEmpty
                                   ? [DataCallout.Line(label: String(localized: "Actions"), value: 0.formatted())] : lines)
            }
        }
        // Spoken, the bars were nothing and their letters "M, T, W".
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("This week")
        .accessibilityValue(spokenWeek)
    }

    /// "Monday: 12 ayahs, 33 counts; Tuesday: nothing; ..." Weekday names from the calendar, no
    /// formatter, and only when the week itself changes (`.equatable()`).
    private var spokenWeek: String {
        let calendar = Calendar.current
        return week.map { day in
            let name = ActivityLog.date(fromKey: day.key).map { date in
                calendar.weekdaySymbols[calendar.component(.weekday, from: date) - 1]
            } ?? day.weekdayLetter
            let parts = ActivityKind.allCases.compactMap { kind -> String? in
                let n = day.counts[kind] ?? 0
                return n > 0 ? kind.amount(n) : nil
            }
            return "\(name): " + (parts.isEmpty ? String(localized: "nothing") : parts.sentenceList { $0.joined(separator: ", ") })
        }
        // Arabic's own semicolon between the days.
        .joined(separator: AppLanguage.isArabicScript ? "\u{061B} " : "; ")
    }
}

/// Twelve weeks of days (six on the reduced tier), Sunday at the top of each column, shaded by how
/// much was done. Takes the summary's recent totals and pads back to the Sunday that begins the
/// earliest week, so columns are whole weeks.
private struct HeatmapGrid: View, Equatable {
    /// Totals oldest first, ending today (`ActivityLog.Summary.recentTotals`).
    let totals: [Int]
    let todayWeekday: Int
    let weeks: Int
    let accent: Color

    var body: some View {
        let daysBack = (weeks - 1) * 7 + (todayWeekday - 1)
        let shown = Array(totals.suffix(daysBack + 1))
        let columns = stride(from: 0, to: shown.count, by: 7).map { Array(shown[$0..<min($0 + 7, shown.count)]) }
        let peak = max(1, shown.max() ?? 1)

        VStack(alignment: .leading, spacing: 6) {
            Text(weeks == 6 ? "LAST SIX WEEKS" : "LAST TWELVE WEEKS")
                .font(.caption2.weight(.bold))
                .foregroundColor(.secondaryOnGlass)
            HStack(alignment: .top, spacing: 3) {
                ForEach(Array(columns.enumerated()), id: \.offset) { _, column in
                    VStack(spacing: 3) {
                        ForEach(Array(column.enumerated()), id: \.offset) { _, n in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(n == 0 ? Color.primary.opacity(0.06)
                                      : accent.opacity(0.25 + 0.75 * min(1, Double(n) / Double(peak))))
                                .frame(maxWidth: .infinity)
                                .aspectRatio(1, contentMode: .fit)
                        }
                    }
                }
            }
            .modifier(HeatmapScrub(columns: columns.count, shown: shown, accent: accent))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(weeks == 6 ? "Last six weeks" : "Last twelve weeks")
        .accessibilityValue("Active on \(shown.filter { $0 > 0 }.count) of \(shown.count) days")
    }
}

/// The day under the finger on the grid: a ring round its square, its date and count over it. Its own
/// modifier so the grid keeps its plain values and its `Equatable`.
private struct HeatmapScrub: ViewModifier {
    /// Columns of seven squares, the last one cut off at today.
    let columns: Int
    let shown: [Int]
    let accent: Color

    @Environment(\.layoutDirection) private var direction
    /// The square under the finger as laid out on screen.
    @State private var square: (column: Int, row: Int)?

    func body(content: Content) -> some View {
        content.overlay(
            GeometryReader { geometry in
                // A square and the 3-point gap after it.
                let step = (geometry.size.width + 3) / CGFloat(max(columns, 1))
                let side = max(step - 3, 1)
                ZStack(alignment: .topLeading) {
                    DataScrubSurface { location in
                        let next = location.flatMap { location -> (column: Int, row: Int)? in
                            let column = min(max(Int((location.x + 1.5) / step), 0), max(columns - 1, 0))
                            let row = min(max(Int((location.y + 1.5) / step), 0), 6)
                            return day(column, row) == nil ? nil : (column, row)
                        }
                        DataScrubFeedback.step(from: square.map { AnyHashable($0.column * 7 + $0.row) },
                                               to: next.map { AnyHashable($0.column * 7 + $0.row) })
                        square = next
                    }
                    if let square, let index = day(square.column, square.row) {
                        let x = CGFloat(square.column) * step + side / 2
                        RoundedRectangle(cornerRadius: 3)
                            .strokeBorder(Color.primary, lineWidth: 1.5)
                            .frame(width: side + 3, height: side + 3)
                            .position(x: x, y: CGFloat(square.row) * step + side / 2)
                        DataCalloutPlacement(x: x, top: CGFloat(square.row) * step) {
                            DataCalloutView(callout: callout(index))
                                .environment(\.layoutDirection, direction)
                        }
                        .allowsHitTesting(false)
                    }
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
        )
    }

    /// The day in `shown` at a square as laid out (the weeks run right to left in Arabic and Urdu),
    /// nil past today.
    private func day(_ column: Int, _ row: Int) -> Int? {
        let week = direction == .rightToLeft ? columns - 1 - column : column
        let index = week * 7 + row
        return index >= 0 && index < shown.count ? index : nil
    }

    private func callout(_ index: Int) -> DataCallout {
        let date = Calendar.current.date(byAdding: .day, value: index - (shown.count - 1), to: Settings.shared.dailyAnchor())
        return DataCallout(date?.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)), lines: [
            DataCallout.Line(label: String(localized: "Actions"), value: shown[index].formatted(), color: accent),
        ])
    }
}

/// 3, 7, 14, 30, 50, 100: where the streak stands and what comes next.
private struct MilestoneLadder: View, Equatable {
    let current: Int
    let accent: Color

    private static let steps = [3, 7, 14, 30, 50, 100]

    var body: some View {
        let next = Self.steps.first { $0 > current }
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("MILESTONES")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(.secondaryOnGlass)
                Spacer()
                if let next {
                    Text(next - current == 1 ? String(localized: "1 day to \(next)") : String(localized: "\(next - current) days to \(next)"))
                        .font(.caption2)
                        .foregroundColor(.secondaryOnGlass)
                }
            }
            HStack(spacing: 6) {
                ForEach(Self.steps, id: \.self) { step in
                    let reached = current >= step
                    let isNext = step == next
                    Text("\(step)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundColor(reached ? .white : (isNext ? accent : .secondaryOnGlass))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(reached ? accent : accent.opacity(isNext ? 0.15 : 0.06))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(isNext ? accent : .clear, lineWidth: 1.5)
                        )
                }
            }
        }
        // Spoken, the ladder was six bare numbers with no word on which were reached.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Streak milestones")
        .accessibilityValue(spokenValue(next: next))
    }

    private func spokenValue(next: Int?) -> String {
        let reached = Self.steps.filter { current >= $0 }
        let done = reached.isEmpty ? String(localized: "None reached yet")
            : String(localized: "Reached \(reached.map { $0.formatted() }.sentenceList { $0.joined(separator: ", ") }) days")
        // Arabic's own semicolon between the two halves, as in the week's spoken value.
        let separator = AppLanguage.isArabicScript ? "\u{061B} " : "; "
        guard let next else { return done + separator + String(localized: "every milestone reached") }
        let left = next - current
        return done + separator + (left == 1 ? String(localized: "next \(next) days, 1 day to go") : String(localized: "next \(next) days, \(left) days to go"))
    }
}

// MARK: - What counts

/// Your Stats' footnote under what was done: what counts as one action, and when a day turns over, naming only
/// what this app ships (the hadith reader is HAS_HADITH; the Fajr boundary needs prayer times).
let analyticsActionFootnote: String = {
    var actions: [String] = []
    #if HAS_QURAN
    actions += [String(localized: "one ayah marked read"), String(localized: "one surah played")]
    #endif
    actions.append(String(localized: "one count of dhikr"))
    #if HAS_HADITH
    actions.append(String(localized: "one hadith opened"))
    #endif
    let list = actions.count > 1
        ? actions.sentenceList(.or) { String(localized: "\($0.dropLast().joined(separator: ", ")), or \($0[$0.count - 1])") }
        : actions.joined()
    #if HAS_ADHAN
    let turnover = String(localized: "Days turn over with the daily features (at Fajr by default).")
    #else
    let turnover = String(localized: "Days turn over at midnight, with the daily features.")
    #endif
    return String(localized: "One action is \(list). \(turnover) One missed day a month is forgiven by the streak. Reading and listening on your Apple Watch count too, once it syncs.")
}()
#endif
