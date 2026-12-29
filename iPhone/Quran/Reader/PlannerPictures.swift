#if os(iOS)
import SwiftUI
import Charts

// The planner's plans as pictures (Abu, 2026-12-22): the way to the finish date with the reading done so far
// beside it, and the pages of the mushaf filled in as they are read or revised. The ring, the week and the
// tiles say today; these say the whole plan.

/// The khatm plan as a road: where the plan has the reader each day, where they are, and where the pace they
/// have kept arrives.
struct KhatmRoad: View {
    let plan: QuranPlan
    let totalAyahs: Int
    let completed: Int
    let doneToday: Int

    @Environment(\.appearance) private var appearance

    struct Point: Identifiable, Equatable {
        let date: Date
        let ayahs: Double
        var id: Date { date }
    }

    /// The three lines, worked out apart from the drawing so a test can read them.
    struct Lines {
        /// The plan's own line, from the day it began to the day it ends.
        var planned: [Point] = []
        /// The days read, up to today.
        var walked: [Point] = []
        /// From today at the pace kept so far. Empty in the first days, when one good morning would promise
        /// the end of the week.
        var ahead: [Point] = []
        /// Where that pace arrives.
        var arrives: Date?
        /// How many days before the plan's line the reader is, below zero behind it.
        var daysAhead = 0.0
        /// What the plan asks for in a day.
        var perDay = 0.0
    }

    static func lines(plan: QuranPlan, totalAyahs: Int, completed: Int, doneToday: Int, now: Date = Date(), calendar: Calendar = .current) -> Lines {
        var lines = Lines()
        let total = Double(totalAyahs), begun = Double(plan.startCompleted)
        let start = calendar.startOfDay(for: plan.startDate), today = calendar.startOfDay(for: now)
        func day(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: today) ?? today }
        guard total > begun else { return lines }

        let end: Date
        if let goal = plan.endDate {
            // The goal's day is a day of reading too: the line ends as it does.
            end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: goal)) ?? goal
        } else {
            let days = Int(((total - begun) / Double(max(plan.ayahsPerDay ?? 1, 1))).rounded(.up))
            end = calendar.date(byAdding: .day, value: days, to: start) ?? start
        }
        let length = max(1, Double(calendar.dateComponents([.day], from: start, to: end).day ?? 1))
        lines.perDay = (total - begun) / length
        lines.planned = [Point(date: start, ayahs: begun), Point(date: end, ayahs: total)]

        // Back from now: each day's morning is what stands less what was read since.
        var stands = Double(completed)
        var walked = [Point(date: min(now, day(1)), ayahs: stands)]
        stands -= Double(doneToday)
        if today > start { walked.append(Point(date: today, ayahs: stands)) }
        var ago = 1
        while ago <= 30, day(-ago) > start, let history = plan.history {
            stands -= Double(history[QuranPlan.dayKey(for: day(-ago))] ?? 0)
            walked.append(Point(date: day(-ago), ayahs: max(stands, 0)))
            ago += 1
        }
        walked.append(Point(date: start, ayahs: begun))
        lines.walked = walked.sorted { $0.date < $1.date }

        let gone = now.timeIntervalSince(start) / 86_400
        // Whole days: the reader owes yesterday, and today is theirs until it ends. Counted by the hour, someone
        // who kept every day read "1 day behind" each afternoon.
        let owed = begun + lines.perDay * min(Double(calendar.dateComponents([.day], from: start, to: today).day ?? 0), length)
        if Double(completed) < owed {
            lines.daysAhead = (Double(completed) - owed) / lines.perDay
        } else if Double(completed) > owed + lines.perDay {
            lines.daysAhead = (Double(completed) - owed - lines.perDay) / lines.perDay
        }
        let pace = (Double(completed) - begun) / max(gone, 1)
        if gone >= 3, pace > 0, total > Double(completed) {
            let left = (total - Double(completed)) / pace
            let arrives = now.addingTimeInterval(left * 86_400)
            lines.arrives = arrives
            // No farther than half the plan again: a slow week would shrink everything else to a corner.
            // Measured from today once the finish date is behind, or the pace line ran backward (2026-12-26).
            let edge = max(end, now).addingTimeInterval(length * 86_400 * 0.5)
            lines.ahead = [Point(date: now, ayahs: Double(completed)),
                           arrives <= edge ? Point(date: arrives, ayahs: total)
                               : Point(date: edge, ayahs: Double(completed) + pace * edge.timeIntervalSince(now) / 86_400)]
        }
        return lines
    }

    var body: some View {
        let lines = Self.lines(plan: plan, totalAyahs: totalAyahs, completed: completed, doneToday: doneToday)
        // The reading line ends today, which is past the plan's last day on a plan that ran late: without it
        // the line, its fill and the dot ran off the chart's right edge (2026-12-26).
        if let first = lines.planned.first,
           let last = [lines.planned.last, lines.walked.last, lines.ahead.last].compactMap({ $0?.date }).max() {
            DataChartBlock(title: String(localized: "The Way to the End"), note: note(lines)) {
                VStack(alignment: .leading, spacing: 10) {
                    chart(lines, from: first.date, to: last)
                    FlowLegend(names: [(String(localized: "Your reading"), appearance.accent), (String(localized: "The plan"), Color.secondary)]
                               + (lines.ahead.isEmpty ? [] : [(String(localized: "At your pace"), appearance.accent.opacity(0.45))]))
                }
            }
        }
    }

    private func chart(_ lines: Lines, from: Date, to: Date) -> some View {
        let accent = appearance.accent, total = Double(max(totalAyahs, 1))
        func share(_ ayahs: Double) -> Double { ayahs / total * 100 }
        return Chart {
            ForEach(lines.planned) { point in
                LineMark(x: .value("Day", point.date), y: .value("Share", share(point.ayahs)), series: .value("Line", "plan"))
                    .foregroundStyle(Color.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            }
            ForEach(lines.ahead) { point in
                LineMark(x: .value("Day", point.date), y: .value("Share", share(point.ayahs)), series: .value("Line", "ahead"))
                    .foregroundStyle(accent.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 5]))
            }
            ForEach(lines.walked) { point in
                AreaMark(x: .value("Day", point.date), y: .value("Share", share(point.ayahs)), series: .value("Line", "walked"))
                    .foregroundStyle(LinearGradient(colors: [accent.opacity(0.28), accent.opacity(0.03)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Day", point.date), y: .value("Share", share(point.ayahs)), series: .value("Line", "walked"))
                    .foregroundStyle(accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            }
            if let here = lines.walked.last {
                PointMark(x: .value("Day", here.date), y: .value("Share", share(here.ayahs)))
                    .foregroundStyle(accent)
                    .symbolSize(70)
                    .accessibilityHidden(true)
            }
        }
        // A little room at the end, where the last date's name would run off the card.
        .chartXScale(domain: from...max(to, from.addingTimeInterval(86_400)), range: .plotDimension(startPadding: 0, endPadding: 16))
        .chartYScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .top) {
                    if let date = value.as(Date.self) { Text(date, format: .dateTime.month(.abbreviated).day()) }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 25, 50, 75, 100]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let number = value.as(Double.self) { Text(verbatim: DataChartFormat.percent(number, digits: 0)) }
                }
            }
        }
        .dataChartScrub { proxy, location in
            guard let date = proxy.value(atX: location.x, as: Date.self) else { return nil }
            let day = Calendar.current.startOfDay(for: min(max(date, from), to))
            guard let x = proxy.position(forX: day) else { return nil }
            var said: [DataCallout.Line] = [], dots: [DataScrubPoint.Dot] = []
            func add(_ label: String, _ points: [Point], _ color: Color) {
                guard let ayahs = Self.height(points, at: day) else { return }
                said.append(DataCallout.Line(label: label, value: String(localized: "\(Int(ayahs.rounded()).formatted()) ayahs"), color: color))
                if let y = proxy.position(forY: share(ayahs)) { dots.append(DataScrubPoint.Dot(y: y, color: color)) }
            }
            add(String(localized: "Your reading"), lines.walked, accent)
            if said.isEmpty { add(String(localized: "At your pace"), lines.ahead, accent.opacity(0.45)) }
            add(String(localized: "The plan"), lines.planned, .secondary)
            guard !said.isEmpty else { return nil }
            return DataScrubPoint(id: day, x: x, dots: dots, callout: DataCallout(day.formatted(.dateTime.month(.abbreviated).day()), lines: said))
        }
        .frame(height: 180)
    }

    /// A line's height on a day inside it.
    private static func height(_ points: [Point], at date: Date) -> Double? {
        guard let first = points.first, let last = points.last, date >= first.date, date <= last.date,
              let after = points.firstIndex(where: { $0.date >= date }) else { return nil }
        guard after > 0 else { return first.ayahs }
        let low = points[after - 1], high = points[after], span = high.date.timeIntervalSince(low.date)
        return span <= 0 ? high.ayahs : low.ayahs + (high.ayahs - low.ayahs) * date.timeIntervalSince(low.date) / span
    }

    private func note(_ lines: Lines) -> String {
        let days = Int(lines.daysAhead.magnitude.rounded())
        var said: String
        if days < 1 {
            said = String(localized: "You are on your plan.")
        } else if lines.daysAhead > 0 {
            said = days == 1 ? String(localized: "You are \(days) day ahead of your plan.") : String(localized: "You are \(days) days ahead of your plan.")
        } else {
            said = days == 1 ? String(localized: "You are \(days) day behind your plan.") : String(localized: "You are \(days) days behind your plan.")
        }
        if let arrives = lines.arrives, arrives.timeIntervalSinceNow < 86_400 * 3650 {
            said += " " + String(localized: "At the pace you have kept, you finish on \(arrives.formatted(.dateTime.month(.wide).day().year())).")
        }
        return said
    }
}

/// The mushaf's pages filled in: a row for each juz, a square for each page.
struct PlannerPages: View {
    enum Kind { case read, revised }

    let kind: Kind
    /// The ayahs that count: the whole Quran, or the revision's own set.
    let atlas: MushafAtlas
    let share: [Int: Double]
    let open: (MushafAtlas.Sheet) -> Void

    @Environment(\.appearance) private var appearance

    var body: some View {
        let full = share.values.filter { $0 >= 1 }.count, all = atlas.sheets.count
        DataChartBlock(title: kind == .read ? String(localized: "The Pages You Have Read") : String(localized: "The Pages You Have Revised"),
                       note: (kind == .read ? String(localized: "\(full.formatted()) of \(all.formatted()) pages read in full.")
                              : String(localized: "\(full.formatted()) of \(all.formatted()) pages revised in full this cycle."))
                           + " " + String(localized: "A row for each juz, a square for each page. Tap a page to open it.")) {
            ReadPages(atlas: atlas, read: share, color: appearance.accent, revises: kind == .revised, open: open)
        }
    }

    private static var kept: [String: MushafAtlas] = [:]

    /// The pages of a set of ayahs, by their juz, with each surah's name. Kept: the whole mushaf's never change.
    static func atlas(_ quran: [Surah], key: String, holds: (_ surah: Int, _ juz: Int?) -> Bool) -> MushafAtlas {
        let key = "\(key)|\(quran.count)|\(AppLanguage.isArabicScript)"
        if let made = kept[key] { return made }
        var atlas = MushafAtlas(), seen = Set<Int>()
        for surah in quran {
            var pages: ClosedRange<Int>?
            for ayah in surah.ayahs where holds(surah.id, ayah.juz) && ayah.existsInQiraah(nil, surahID: surah.id) {
                guard let page = ayah.page else { continue }
                pages = min(pages?.lowerBound ?? page, page)...max(pages?.upperBound ?? page, page)
                guard seen.insert(page).inserted else { continue }
                atlas.sheets.append(MushafAtlas.Sheet(id: page, juz: ayah.juz ?? 1, firstSurah: surah.id, firstAyah: ayah.id, parts: [], sajdah: false))
            }
            if let pages {
                atlas.surahs.append(MushafAtlas.SurahSpan(id: surah.id, name: surah.displayName, arabic: surah.nameArabic, makki: false, start: 0, length: 0,
                                                          ayahs: 0, words: 0, pages: pages, juz: 1...1, firstIndex: 0))
            }
        }
        if !quran.isEmpty { kept[key] = atlas }
        return atlas
    }

    /// Each page's done ayahs out of the set's ayahs on it.
    static func share(_ quran: [Surah], holds: (_ surah: Int, _ juz: Int?) -> Bool, done: (_ surah: Int, _ ayah: Int) -> Bool) -> [Int: Double] {
        var all: [Int: Int] = [:], some: [Int: Int] = [:]
        for surah in quran {
            for ayah in surah.ayahs where holds(surah.id, ayah.juz) && ayah.existsInQiraah(nil, surahID: surah.id) {
                guard let page = ayah.page else { continue }
                all[page, default: 0] += 1
                if done(surah.id, ayah.id) { some[page, default: 0] += 1 }
            }
        }
        return some.reduce(into: [:]) { $0[$1.key] = Double($1.value) / Double(max(all[$1.key] ?? 1, 1)) }
    }
}

// MARK: - The khatm on the Quran tab
//
// Abu, 2026-12-29: "Make khatm surha look better list and grid. Not just the row but also everything else regarding
// it". A ring is how much of a thing is read, everywhere: the whole Quran on the card, a juz's square, a surah's
// number. The switches, the words and letters and the reset are one page down (`KhatmDetailsView`).

/// A ring filled the way the interface is read, with whatever stands in it.
struct KhatmRing<Middle: View>: View {
    let fraction: Double
    let color: Color
    let size: CGFloat
    let lineWidth: CGFloat
    @ViewBuilder let middle: Middle
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        middle
            .padding(.horizontal, lineWidth + 2)
            .frame(width: size, height: size)
            .background {
                // The mushaf's ring runs right to left; this one the way the page is read.
                MushafMeterRing(fraction: fraction, color: color, size: size, lineWidth: lineWidth)
                    .scaleEffect(x: layoutDirection == .rightToLeft ? 1 : -1, y: 1)
            }
    }
}

/// A surah's number in the khatm: the ring round it fills as the surah is read, and it is a full disc once all of it is.
struct KhatmSurahRing: View {
    let number: Int
    let read: Int
    let total: Int
    let color: Color
    let size: CGFloat

    private var done: Bool { total > 0 && read >= total }

    var body: some View {
        KhatmRing(fraction: total > 0 ? Double(read) / Double(total) : 0, color: color, size: size, lineWidth: 3) {
            Text(verbatim: "\(number)".localizedDigits)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(done ? Color.white : color)
        }
        .background { if done { Circle().fill(color) } }
    }
}

/// How the khatm stands, worked out once for the card and the page behind it.
struct KhatmStanding: Equatable {
    var read = 0
    var total = 0
    var surahs = 0
    var juz = 0
    var pages = 0
    var allPages = 604
    /// Each juz's share read, 0 to 1, by its number.
    var juzShares: [Int: Double] = [:]

    var percent: Int { total > 0 ? QuranData.wholePercent(read, of: total) : 0 }
    var done: Bool { total > 0 && read >= total }
    var fraction: Double { total > 0 ? Double(read) / Double(total) : 0 }
}

/// The top of the khatm: how much is read, where to read next, the thirty juz, and three counts.
struct KhatmCard: View {
    let standing: KhatmStanding
    /// The first ayah not read yet; nil once the whole Quran is.
    let next: QuranPlannerMath.TodaySpan?
    let nextJuz: Int?
    let openNext: () -> Void
    let openJuz: (Int) -> Void
    let startAgain: () -> Void

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title3) private var ring: CGFloat = 76

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if standing.done { finished } else { readNext }
            KhatmJuzBoard(shares: standing.juzShares, current: standing.done ? nil : nextJuz, open: openJuz)
            counts
        }
        .padding(.vertical, 6)
    }

    private var ringed: some View {
        KhatmRing(fraction: standing.fraction, color: appearance.accent, size: min(ring, 110), lineWidth: 7) {
            if standing.done {
                Image(systemName: "checkmark")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(appearance.accent)
            } else {
                Text(verbatim: DataChartFormat.percent(Double(standing.percent), digits: 0))
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(appearance.accent)
            }
        }
        .accessibilityHidden(true)
    }

    private var readNext: some View {
        Button(action: openNext) {
            HStack(spacing: 14) {
                ringed
                VStack(alignment: .leading, spacing: 3) {
                    Text(standing.read == 0 ? "Start your khatm" : "Read next")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(appearance.accent)
                    if let next {
                        Text("\(QuranData.shared.surah(next.startSurahID)?.displayName ?? next.startSurahName), ayah \(next.startAyah)")
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let page = next.startPage, let nextJuz {
                            Text("Page \(page) · Juz \(nextJuz)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text("\(standing.percent)% completed"))
        .accessibilityIdentifier("khatmReadNext")
    }

    private var finished: some View {
        HStack(spacing: 14) {
            ringed
            VStack(alignment: .leading, spacing: 8) {
                Text("Khatm complete")
                    .font(.headline)
                Button(action: startAgain) {
                    Label("Start Again", systemImage: "arrow.counterclockwise")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(appearance.accent)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(appearance.accent.opacity(0.14), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }

    /// Three counts side by side, one under another at the accessibility text sizes.
    @ViewBuilder
    private var counts: some View {
        let items = [(standing.surahs, 114, String(localized: "Surahs")), (standing.juz, 30, String(localized: "Juz")),
                     (standing.pages, standing.allPages, String(localized: "Pages"))]
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(items, id: \.2) { item in
                    HStack {
                        Text(verbatim: item.2).foregroundStyle(.secondary)
                        Spacer()
                        number(item.0, of: item.1)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } else {
            HStack(alignment: .top, spacing: 0) {
                ForEach(items, id: \.2) { item in
                    VStack(spacing: 2) {
                        number(item.0, of: item.1)
                        Text(verbatim: item.2)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func number(_ done: Int, of all: Int) -> some View {
        (Text(verbatim: done.formatted()).font(.title3.weight(.bold)).foregroundColor(done > 0 ? appearance.accent : .primary)
         + Text(verbatim: " / " + all.formatted()).font(.footnote).foregroundColor(.secondary))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

/// The thirty juz as a board, each square filled by how much of it is read. A tap reads on in that juz.
struct KhatmJuzBoard: View {
    let shares: [Int: Double]
    /// The juz to read next in, ringed.
    let current: Int?
    let open: (Int) -> Void

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 5 : 10
        Grid(horizontalSpacing: 5, verticalSpacing: 5) {
            ForEach(Array(stride(from: 1, through: 30, by: columns)), id: \.self) { first in
                GridRow {
                    ForEach(first..<(first + columns), id: \.self) { square($0) }
                }
            }
        }
    }

    private func square(_ juz: Int) -> some View {
        let share = min(max(shares[juz] ?? 0, 0), 1), full = share >= 1
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return Button {
            Settings.shared.hapticFeedback()
            open(juz)
        } label: {
            Text(verbatim: "\(juz)".localizedDigits)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(full ? Color.white : .primary)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background {
                    // Filled from the bottom, as a glass is; the full ones are solid.
                    GeometryReader { proxy in
                        appearance.accent.opacity(full ? 1 : 0.45)
                            // A single ayah read still shows.
                            .frame(height: share > 0 ? max(proxy.size.height * share, 3) : 0)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                    .background(appearance.accent.opacity(0.1))
                }
                .clipShape(shape)
                .overlay { if juz == current { shape.strokeBorder(appearance.accent, lineWidth: 1.5) } }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Juz \(juz)")
        .accessibilityValue(Text("\(Int((share * 100).rounded(.down)))% completed"))
        .accessibilityIdentifier("khatmJuz\(juz)")
    }
}

/// The khatm in full: every measure of it, the mushaf's pages filled in, whether reading marks it, and the reset.
struct KhatmDetailsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @Environment(\.appearance) private var appearance

    let open: (_ surah: Int, _ ayah: Int) -> Void

    @State private var confirmingReset = false

    private struct Measure: Identifiable {
        let name: String
        var done = 0
        var all = 0
        var id: String { name }
    }

    private var measures: [Measure] {
        var surahs = Measure(name: String(localized: "Surahs")), ayahs = Measure(name: String(localized: "Ayahs"))
        var words = Measure(name: String(localized: "Words")), letters = Measure(name: String(localized: "Letters"))
        var pages: [Int: Bool] = [:], juz: [Int: Bool] = [:]
        for surah in quranData.quran {
            var whole = true
            for ayah in surah.ayahs where ayah.existsInQiraah(nil, surahID: surah.id) {
                let read = settings.isKhatmAyahComplete(surah: surah.id, ayah: ayah.id)
                let (w, l) = (ayah.wordCount, ayah.letterCount)
                ayahs.all += 1; words.all += w; letters.all += l
                if read { ayahs.done += 1; words.done += w; letters.done += l } else { whole = false }
                if let page = ayah.page { pages[page] = (pages[page] ?? true) && read }
                if let number = ayah.juz { juz[number] = (juz[number] ?? true) && read }
            }
            surahs.all += 1
            if whole { surahs.done += 1 }
        }
        return [surahs,
                Measure(name: String(localized: "Juz"), done: juz.values.filter { $0 }.count, all: juz.count),
                Measure(name: String(localized: "Pages"), done: pages.values.filter { $0 }.count, all: pages.count),
                ayahs, words, letters]
    }

    var body: some View {
        List {
            Section(header: SectionIconHeader(String(localized: "HOW MUCH YOU HAVE READ"), icon: "flag.checkered", accentTitle: true)) {
                ForEach(measures) { row($0) }
            }
            .themedListRowBackground()

            Section {
                PlannerPages(kind: .read, atlas: PlannerPages.atlas(quranData.quran, key: "all") { _, _ in true },
                             share: PlannerPages.share(quranData.quran, holds: { _, _ in true },
                                                       done: { settings.isKhatmAyahComplete(surah: $0, ayah: $1) })) { sheet in
                    settings.hapticFeedback()
                    open(sheet.firstSurah, sheet.firstAyah)
                }
            }
            .themedListRowBackground()

            Section(header: SectionIconHeader(String(localized: "OPTIONS"), icon: "slider.horizontal.3")) {
                SettingsToggle(String(localized: "Automatically Mark Ayahs"),
                               caption: String(localized: "When on, ayahs are marked as completed as soon as they appear while you read. Turn this off to mark ayahs only when you tap them."),
                               isOn: $quranDisplay.automaticKhatmCompletion)
                    .onChange(of: settings.automaticKhatmCompletion) { _ in settings.hapticFeedback() }

                Button(role: .destructive) {
                    settings.hapticFeedback()
                    confirmingReset = true
                } label: {
                    Label("Reset Khatm Progress", systemImage: "arrow.counterclockwise")
                        .foregroundStyle(.red)
                }
                .disabled(settings.khatmCompletedAyahCount == 0)
                .holdToConfirm(String(localized: "Reset Khatm Progress?"), isPresented: $confirmingReset,
                               action: String(localized: "Reset Progress"), systemImage: "arrow.counterclockwise",
                               message: String(localized: "Every ayah you marked as read goes back to unread. This cannot be undone.")) {
                    withAnimation { settings.resetAllKhatmProgress() }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Khatm Details")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ measure: Measure) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: measure.name)
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text("\(measure.done.formatted()) of \(measure.all.formatted())")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                Text(verbatim: DataChartFormat.percent(Double(QuranData.wholePercent(measure.done, of: measure.all)), digits: 0))
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundStyle(appearance.accent)
                    .frame(minWidth: 44, alignment: .trailing)
            }
            TinyProgressBar(fraction: measure.all > 0 ? Double(measure.done) / Double(measure.all) : 0, color: appearance.accent)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

extension QuranRevisionPlan.Scope {
    /// Whether an ayah of this surah and juz is one of the set.
    func holds(surah: Int, juz: Int?) -> Bool {
        switch self {
        case .juzRange(let from, let to): return juz.map { (from...max(from, to)).contains($0) } ?? false
        case .surahs(let ids): return ids.contains(surah)
        }
    }
}
#endif
