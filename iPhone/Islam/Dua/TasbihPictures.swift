import SwiftUI

#if os(iOS)
// "Your Dhikr in Pictures" (Abu, 2026-12-16: "artwork graphics diagrams charts ... worship and
// remembrance"): what this phone has counted, as a necklace of round numbers, a year of days, the hours and
// the days of the week. The counts are the tasbih's own (`TasbihCounters`); the phrases and the hours come
// from Your Stats' record, so they are there only while that is kept.

// MARK: - What is counted

private struct TasbihPast: Equatable {
    var lifetime = 0
    /// "yyyy-MM-dd" to the counts of that day.
    var days: [String: Int] = [:]
    var phrases: [(index: Int, count: Int)] = []
    var hours: [Int] = Array(repeating: 0, count: 24)

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.lifetime == rhs.lifetime && lhs.days == rhs.days && lhs.hours == rhs.hours
            && lhs.phrases.map(\.index) == rhs.phrases.map(\.index) && lhs.phrases.map(\.count) == rhs.phrases.map(\.count)
    }

    /// The phrases and the hours as they were last read. The total and the days are in memory, so with
    /// these a page is whole on its first frame, and `read` brings it up to date.
    @MainActor private static var last: TasbihPast?

    @MainActor
    static var known: TasbihPast? {
        guard var past = last else { return nil }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-usageSeed") { return past }
        #endif
        past.lifetime = TasbihCounters.shared.lifetimeCount
        past.days = TasbihCounters.shared.countsByDay
        return past
    }

    @MainActor
    static func read() async -> TasbihPast {
        let counters = TasbihCounters.shared
        var past = TasbihPast(lifetime: counters.lifetimeCount, days: counters.countsByDay)
        let book = await UsageLog.shared.snapshot().days
        var phrases: [Int: Int] = [:], counted: [String: Int] = [:]
        for (day, numbers) in book {
            for (key, amount) in numbers where key.hasPrefix("d") {
                switch UsageCounter(key: key) {
                case .dhikr(let phrase): phrases[phrase, default: 0] += amount; counted[day, default: 0] += amount
                case .dhikrHour(let hour): past.hours[hour] += amount
                default: break
                }
            }
        }
        past.phrases = phrases.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }
        #if DEBUG
        // `-usageSeed` makes up a half year of use; the pictures take their days and total from it too.
        if ProcessInfo.processInfo.arguments.contains("-usageSeed") {
            past.days = counted
            past.lifetime = counted.values.reduce(0, +)
        }
        #endif
        last = past
        return past
    }

    /// Each day of the week with the counts said on it, from the week's own first day.
    func weekdays() -> [DataBar] {
        var sums = Array(repeating: 0, count: 7)
        let gregorian = Calendar(identifier: .gregorian)
        for (key, count) in days {
            guard let date = ActivityLog.date(fromKey: key) else { continue }
            sums[gregorian.component(.weekday, from: date) - 1] += count
        }
        let calendar = Calendar.current
        let first = calendar.firstWeekday - 1
        return (0 ..< 7).map { step in
            let day = (first + step) % 7
            return DataBar(id: "\(day)", label: calendar.shortWeekdaySymbols[day], value: Double(sums[day]),
                           spoken: "\(calendar.weekdaySymbols[day]), \(ActivityKind.dhikr.amount(sums[day]))")
        }
    }
}

// MARK: - The necklace

/// A string of beads hanging across the page, a large bead for each round number and the thread between
/// them filled as far as the lifetime count has come. The count hangs in the middle of it.
private struct DhikrNecklace: View {
    let count: Int
    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    static let steps = [33, 100, 500, 1_000, 5_000, 10_000, 100_000]
    private static let between = 4
    private static let height: CGFloat = 206

    /// Every bead, the small ones between too: where it hangs, and how far along the string it is.
    private struct Bead: Identifiable { let id: Int; let place: CGPoint; let step: Int? }

    private func beads(_ width: CGFloat) -> [Bead] {
        let side: CGFloat = 34, top: CGFloat = 18, drop: CGFloat = 138
        let total = (Self.steps.count - 1) * (Self.between + 1) + 1
        func point(_ t: Double) -> CGPoint {
            let x = side + (width - side * 2) * CGFloat(t)
            let arc = 1 - pow(2 * t - 1, 2)
            return CGPoint(x: direction == .rightToLeft ? width - x : x, y: top + drop * CGFloat(arc))
        }
        // Evenly spaced along the string, not across the page.
        var walked: [CGFloat] = [0]
        for step in 1 ... 400 {
            let from = point(Double(step - 1) / 400), to = point(Double(step) / 400)
            walked.append(walked[step - 1] + hypot(to.x - from.x, to.y - from.y))
        }
        return (0 ..< total).map { index in
            let target = walked[400] * CGFloat(index) / CGFloat(total - 1)
            let at = walked.firstIndex { $0 >= target } ?? 400
            return Bead(id: index, place: point(Double(at) / 400), step: index.isMultiple(of: Self.between + 1) ? index / (Self.between + 1) : nil)
        }
    }

    /// How many beads are lit: every one up to the last round number passed, and the share of the way to
    /// the next among the small ones after it.
    private var lit: Int {
        let passed = Self.steps.filter { count >= $0 }.count
        guard passed > 0 else { return 0 }
        guard passed < Self.steps.count else { return Int.max }
        let from = Self.steps[passed - 1], to = Self.steps[passed]
        return (passed - 1) * (Self.between + 1) + 1 + Int(Double(Self.between) * Double(count - from) / Double(to - from))
    }

    private var next: Int? { Self.steps.first { $0 > count } }

    var body: some View {
        HeightFromWidth(height: { _ in Self.height }) {
            GeometryReader { geometry in
                let beads = beads(geometry.size.width)
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        var string = Path()
                        for (index, bead) in beads.enumerated() { index == 0 ? string.move(to: bead.place) : string.addLine(to: bead.place) }
                        context.stroke(string, with: .color(.primary.opacity(0.18)), lineWidth: 1)
                        for bead in beads {
                            let on = bead.id < lit
                            let radius: CGFloat = bead.step.map { 8.5 + CGFloat($0) * 0.9 } ?? 4
                            let box = CGRect(x: bead.place.x - radius, y: bead.place.y - radius, width: radius * 2, height: radius * 2)
                            context.fill(Path(ellipseIn: box.insetBy(dx: -1.5, dy: -1.5)), with: .color(Color(.secondarySystemGroupedBackground)))
                            context.fill(Path(ellipseIn: box), with: .color(on ? appearance.accent : appearance.accent.opacity(0.2)))
                            if bead.step != nil {
                                // A light on the bead, as on polished wood.
                                let light = CGRect(x: box.minX + radius * 0.45, y: box.minY + radius * 0.35, width: radius * 0.6, height: radius * 0.42)
                                context.fill(Path(ellipseIn: light), with: .color(.white.opacity(on ? 0.5 : 0.18)))
                            }
                        }
                    }
                    ForEach(beads.filter { $0.step != nil }) { bead in
                        let step = bead.step ?? 0
                        Text(Self.steps[step].formatted(.number.notation(.compactName)))
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(bead.id < lit ? Color.primary : Color.secondary)
                            .fixedSize()
                            // Outside the curve, clear of the next bead on the string.
                            .position(x: bead.place.x + (bead.place.x - geometry.size.width / 2) / (geometry.size.width / 2) * 22,
                                      y: bead.place.y + 14 + CGFloat(step) * 0.9 + 6 * (1 - abs(bead.place.x / geometry.size.width * 2 - 1)))
                    }
                    VStack(spacing: 2) {
                        Text(count.formatted())
                            .font(.largeTitle.weight(.bold))
                            .monospacedDigit()
                        Text(next.map { String(localized: "\(($0 - count).formatted()) more to \($0.formatted())") } ?? String(localized: "Past every bead on the string"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .frame(width: geometry.size.width * 0.56)
                    .position(x: geometry.size.width / 2, y: 58)
                    PictureScrub<Int>(find: { point in
                        nearestSpot(beads.compactMap { bead in
                            bead.step.map { PictureSpot(id: $0, frame: CGRect(x: bead.place.x - 11, y: bead.place.y - 11, width: 22, height: 22), corner: 11) }
                        }, to: point, reach: 26)
                    }, callout: { step in
                        let goal = Self.steps[step]
                        return DataCallout(goal.formatted(), value: count >= goal ? String(localized: "Reached") : String(localized: "\((goal - count).formatted()) to go"))
                    })
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Lifetime"))
        .accessibilityValue(count.formatted())
    }
}

// MARK: - The page

struct TasbihPicturesView: View {
    @Environment(\.appearance) private var appearance
    @State private var past = TasbihPast.known
    /// The day the counter is on (`TasbihCounters.today`).
    private let today = TasbihCounters.dayKey(TasbihCounters.today)

    /// Read ahead of the page, for its door.
    static func warm() async { _ = await TasbihPast.read() }

    private var prayers: [DayRose.Prayer] {
        let calendar = Calendar.current
        return WorshipDay.today().prayers.map { prayer in
            DayRose.Prayer(name: prayer.name, at: Double(calendar.component(.hour, from: prayer.time)) + Double(calendar.component(.minute, from: prayer.time)) / 60)
        }
    }

    private func phrase(_ index: Int) -> String {
        guard commonDhikrItems.indices.contains(index) else { return String(localized: "Free count") }
        let item = commonDhikrItems[index]
        return AppLanguage.isArabicScript ? item.arabicText : item.transliteration
    }

    var body: some View {
        List {
            Group {
                SceneSection(scene: "beads")
                if let past {
                    Section {
                        DataChartBlock(title: String(localized: "Every count you have ever made"), note: nil) { DhikrNecklace(count: past.lifetime) }
                    } header: {
                        ResourceSectionHeader(String(localized: "YOUR STRING OF BEADS"), icon: "circles.hexagonpath")
                    }

                    if past.days.isEmpty {
                        Section {
                            Text("Count a dhikr and its day takes its place here: a year of days, the hours you remember Allah, and what you say most.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Section {
                            DataChartBlock(title: String(localized: "A square for every day, a row for every month"), note: nil) {
                                YearSquares(months: YearSquares.lastYear(past.days, today: today), color: appearance.accent, text: { ActivityKind.dhikr.amount($0) }, today: today) { _ in }
                            }
                            DataChartBlock(title: String(localized: "Day by day through the week"), note: nil) {
                                DataColumnChart(bars: past.weekdays(), height: 130)
                            }
                        } header: {
                            ResourceSectionHeader(String(localized: "YOUR YEAR"), icon: "calendar")
                        }
                    }

                    if !past.phrases.isEmpty {
                        Section {
                            DataChartBlock(title: String(localized: "What you say most"), note: nil) {
                                DataRowChart(bars: past.phrases.prefix(8).map { entry in
                                    DataBar(id: "\(entry.index)", label: phrase(entry.index), value: Double(entry.count), spoken: ActivityKind.dhikr.amount(entry.count))
                                }, tint: appearance.accent)
                            }
                            if past.hours.contains(where: { $0 > 0 }) {
                                DataChartBlock(title: String(localized: "The hours you remember Allah"), note: nil) {
                                    DayRose(hours: [past.hours], parts: [YouPart(name: String(localized: "Dhikr"), color: appearance.accent)], prayers: prayers,
                                            text: { $0.formatted() })
                                }
                            }
                        } header: {
                            ResourceSectionHeader(String(localized: "YOUR WORDS AND HOURS"), icon: "quote.bubble")
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "tasbihCounter")
        .navigationTitle(String(localized: "Your Dhikr in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
        .task { past = await TasbihPast.read() }
    }
}

/// The necklace in miniature, for the door on the Tasbih page.
struct NecklacePlate: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        Canvas { context, size in
            for index in 0 ..< 13 {
                let t = Double(index) / 12
                let big = index.isMultiple(of: 3), radius: CGFloat = big ? 4.2 : 2.1
                let place = CGPoint(x: 4 + (size.width - 8) * CGFloat(t), y: 6 + (size.height - 13) * CGFloat(1 - pow(2 * t - 1, 2)))
                context.fill(Path(ellipseIn: CGRect(x: place.x - radius, y: place.y - radius, width: radius * 2, height: radius * 2)),
                             with: .color(index < 8 ? appearance.accent : appearance.accent.opacity(0.3)))
            }
        }
    }
}

// MARK: - The counter's ring as beads

/// A turn of the counter as the tasbih it stands for: a bead for each count, a larger one at each third of
/// a long string, the counted ones lit. Two drawings, so a count moves only the lit one.
struct BeadRing: View {
    let count: Int
    let cycle: Int
    let color: Color

    /// Beads stay beads up to a hundred; past that the counter keeps its plain ring.
    static func suits(_ cycle: Int) -> Bool { (1 ... 100).contains(cycle) }

    var body: some View {
        ZStack {
            Beads(cycle: cycle, lit: cycle, color: color.opacity(0.22)).equatable()
            Beads(cycle: cycle, lit: count % max(cycle, 1), color: color).equatable()
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private struct Beads: View, Equatable {
        let cycle: Int
        let lit: Int
        let color: Color

        var body: some View {
            Canvas { context, size in
                let middle = CGPoint(x: size.width / 2, y: size.height / 2)
                // Room at the top for the long bead the string is tied at.
                let ring = min(size.width, size.height) / 2 - 5
                let turn = 2 * Double.pi / Double(cycle + 1)
                let pitch = ring * CGFloat(turn)
                let small = min(pitch * 0.43, 5)
                var beads = Path()
                for index in 0 ..< lit {
                    let angle = turn * Double(index + 1) - .pi / 2
                    let marks = cycle > 40 && (index + 1).isMultiple(of: 33) && index + 1 < cycle
                    let radius = marks ? small * 1.9 : small
                    beads.addEllipse(in: CGRect(x: middle.x + ring * CGFloat(cos(angle)) - radius, y: middle.y + ring * CGFloat(sin(angle)) - radius,
                                                width: radius * 2, height: radius * 2))
                }
                context.fill(beads, with: .color(color))
                if lit == cycle || lit > 0 {
                    context.fill(Path(roundedRect: CGRect(x: middle.x - 2.2, y: middle.y - ring - 5, width: 4.4, height: 12), cornerRadius: 2.2), with: .color(color))
                }
            }
        }
    }
}
#endif
