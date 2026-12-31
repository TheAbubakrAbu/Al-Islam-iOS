import SwiftUI

#if os(iOS)
// "The Hijri Calendar in Pictures" (Abu, 2026-12-16: "artwork graphics diagrams charts ... then tools"):
// the month as its moons, the year as a wheel, Ramadan walking back through the seasons, an age counted
// both ways, and every year since the Hijrah. All of it follows the date chosen on the converter, and all
// of it is counted by the Umm al-Qura calendar, as the converter is.

/// The two calendars, and the few questions the pictures ask of them.
enum HijriDates {
    // Each follows the device's time zone: a calendar keeps the one it was made in (2026-12-25).
    static let hijri: Calendar = {
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()
    static let gregorian: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    /// Noon of a Hijri date, so no clock change can carry it into a neighbouring day.
    static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        hijri.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? Date()
    }

    /// The same day as a reader who moves the calendar by `shift` days meets it (the Adhan tab's own
    /// adjustment): a Hijri date they are shown falls that many days earlier than the tables place it.
    static func date(_ year: Int, _ month: Int, _ day: Int, shift: Int) -> Date {
        let plain = date(year, month, day)
        return shift == 0 ? plain : gregorian.date(byAdding: .day, value: -shift, to: plain) ?? plain
    }

    static func days(inMonth month: Int, of year: Int) -> Int {
        hijri.range(of: .day, in: .month, for: date(year, month, 1))?.count ?? 30
    }

    /// "18 February 2026", in the interface's own order.
    static func text(_ date: Date) -> String { longForm.string(from: date).localizedDigits }
    /// "18 February – 19 March 2026".
    static func text(_ from: Date, _ to: Date) -> String {
        // Russian's own range uses a longer dash than the rest of the app.
        span.string(from: from, to: to).replacingOccurrences(of: "\u{2014}", with: "\u{2013}").localizedDigits
    }

    private static let longForm: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = gregorian
        formatter.timeZone = .autoupdatingCurrent   // not the zone of first use
        formatter.setLocalizedDateFormatFromTemplate("dMMMMyyyy")
        return formatter
    }()
    private static let span: DateIntervalFormatter = {
        let formatter = DateIntervalFormatter()
        formatter.calendar = gregorian
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateTemplate = "dMMMMyyyy"
        return formatter
    }()
    /// "Jan" to "Dec", as the interface shortens them.
    static let solarMonths: [String] = {
        let formatter = DateFormatter()
        formatter.calendar = gregorian
        return formatter.shortStandaloneMonthSymbols ?? []
    }()

    /// How far into its solar year a date is, from 0 at 1 January.
    static func turn(_ date: Date) -> Double {
        let day = gregorian.ordinality(of: .day, in: .year, for: date) ?? 1
        return Double(day - 1) / Double(gregorian.range(of: .day, in: .year, for: date)?.count ?? 365)
    }

    /// The first days of Ramadan between two moments.
    static func ramadans(from start: Date, to end: Date) -> [Date] {
        let first = hijri.component(.year, from: start), last = hijri.component(.year, from: end)
        guard first <= last else { return [] }
        return (first ... last).map { date($0, 9, 1) }.filter { $0 >= start && $0 <= end }
    }
}

/// The twelve names as the interface writes them.
private var monthNames: [String] { HijriMonthsGridArt.names }
/// A name that opens its line or stands alone: Russian and Spanish write months small within a sentence.
private func monthTitle(_ index: Int) -> String { monthNames[index].prefix(1).localizedUppercase + monthNames[index].dropFirst() }

// MARK: - The month as its moons

/// Each day of the month as the moon it has, in a ring on a night sky, with the chosen day's moon large
/// in the middle.
struct MonthOfMoons: View {
    private struct Day { let number: Int; let date: Date; let phase: MoonPhase }

    private let month: Int, year: Int
    private let days: [Day]
    @State private var chosen: Int

    init(date: Date) {
        let parts = HijriDates.hijri.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1448, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    /// A month named by its own numbers, for a calendar that has them already. `shift` is the days its
    /// reader moves the calendar by, so each moon is the one over them that night.
    init(year: Int, month: Int, day: Int, shift: Int = 0) {
        self.year = year
        self.month = month
        days = (1 ... HijriDates.days(inMonth: month, of: year)).map { number in
            let date = HijriDates.date(year, month, number, shift: shift)
            return Day(number: number, date: date, phase: MoonPhase.on(date))
        }
        _chosen = State(initialValue: min(max(day, 1), days.count))
    }

    /// The 13th is a day of eating and drinking in Dhul-Hijjah, so it is not one of them there.
    private var white: ClosedRange<Int> { month == 12 ? 14 ... 15 : 13 ... 15 }

    var body: some View {
        let day = days[min(max(chosen, 1), days.count) - 1]
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { geometry in
                let side = min(geometry.size.width, geometry.size.height), center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
                let radius = side / 2 - 28, moon = min(radius * 2 * .pi / CGFloat(days.count) - 5, 26)
                let degrees = { (number: Int) -> Double in (Double(number) - 0.5) * 360 / Double(days.count) }
                ZStack {
                    Canvas { context, _ in
                        var arc = Path()
                        arc.addArc(center: center, radius: radius + moon / 2 + 7, startAngle: .degrees(degrees(white.lowerBound) - 96), endAngle: .degrees(degrees(white.upperBound) - 84), clockwise: false)
                        context.stroke(arc, with: .color(DataPalette.categorical(3)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        for day in days {
                            let at = YouRound.point(center, radius, degrees(day.number))
                            let box = CGRect(x: at.x - moon / 2, y: at.y - moon / 2, width: moon, height: moon)
                            context.fill(Path(ellipseIn: box), with: .color(.white.opacity(0.14)))
                            context.fill(MoonLitShape(illumination: day.phase.illumination, isWaxing: day.phase.isWaxing).path(in: box), with: .color(Color(white: 0.96)))
                            if day.number == chosen {
                                context.stroke(Path(ellipseIn: box.insetBy(dx: -3.5, dy: -3.5)), with: .color(DataPalette.categorical(3)), lineWidth: 2)
                            }
                        }
                    }
                    VStack(spacing: 8) {
                        MoonPhaseView(date: day.date, diameter: radius * 0.82, fades: false)
                        VStack(spacing: 2) {
                            Text(verbatim: "\(day.number.formatted()) \(monthNames[month - 1])".interfaceParagraph).font(.system(size: 17, weight: .bold))
                            Text(HijriDates.text(day.date)).font(.system(size: 13))
                            Text(verbatim: "\(day.phase.name)\(AppLanguage.isArabicScript ? "،" : ",") \(day.phase.illumination.formatted(.percent.precision(.fractionLength(0))))".interfaceParagraph).font(.system(size: 12)).opacity(0.75)
                        }
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .frame(width: radius * 1.5)
                    }
                    .position(center)
                    PictureScrub<Int>(find: { point in
                        guard hypot(point.x - center.x, point.y - center.y) > radius * 0.45 else { return nil }
                        let number = min(Int(YouRound.angle(of: point, from: center) / 360 * Double(days.count)) + 1, days.count)
                        let at = YouRound.point(center, radius, degrees(number))
                        return PictureSpot(id: number, frame: CGRect(x: at.x - moon / 2, y: at.y - moon / 2, width: moon, height: moon), corner: moon / 2)
                    }, callout: { _ in nil }, tap: { chosen = $0 }, reached: { chosen = $0 }, ringed: false,
                       turns: { point in hypot(point.x - center.x, point.y - center.y) > radius * 0.7 })
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 420)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.04, green: 0.06, blue: 0.17), Color(red: 0.10, green: 0.14, blue: 0.32)], startPoint: .top, endPoint: .bottom))
            )
            .frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(monthTitle(month - 1)) \(year)")
            .accessibilityValue("\(day.number.formatted()) \(monthNames[month - 1]), \(HijriDates.text(day.date)), \(day.phase.name)")
            .accessibilityAdjustableAction { direction in
                chosen = min(max(chosen + (direction == .increment ? 1 : -1), 1), days.count)
            }
            FlowLegend(names: [(String(localized: "The white days, best for a monthly fast"), DataPalette.categorical(3))])
            PictureSource("tirmidhi:761", "Tirmidhi 761, Hasan")
        }
    }
}

// MARK: - Two months on one ruler

/// The night of a date and where it falls in both calendars: its moon, and the whole Hijri month laid over the
/// solar months it runs through, day under day, with one line across them at the date. A finger along the ruler
/// moves the date.
struct TwoCalendars: View {
    @Binding var date: Date

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    private struct Solar { let name: String; let first: Int; let last: Int }

    private static let monthName = Date.FormatStyle(calendar: HijriDates.gregorian).month(.wide)

    /// The solar months under a Hijri month, each by the Hijri days it covers.
    private static func solar(_ days: [Date]) -> [Solar] {
        var spans: [Solar] = []
        for (index, day) in days.enumerated() {
            let name = day.formatted(monthName)
            if let last = spans.last, last.name == name {
                spans[spans.count - 1] = Solar(name: name, first: last.first, last: index + 1)
            } else {
                spans.append(Solar(name: name, first: index + 1, last: index + 1))
            }
        }
        return spans
    }

    var body: some View {
        let parts = HijriDates.hijri.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 1448, month = parts.month ?? 1, chosen = parts.day ?? 1
        let days = (1 ... HijriDates.days(inMonth: month, of: year)).map { HijriDates.date(year, month, $0) }
        let night = days[min(max(chosen, 1), days.count) - 1], phase = MoonPhase.on(night)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                MoonPhaseView(date: night, diameter: 56, fades: false)
                    .frame(width: 84, height: 84)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(LinearGradient(colors: [Color(red: 0.04, green: 0.06, blue: 0.17), Color(red: 0.10, green: 0.14, blue: 0.32)], startPoint: .top, endPoint: .bottom))
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text("The moon that night")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(phase.name)
                        .font(.headline)
                    Text(phase.illumination.formatted(.percent.precision(.fractionLength(0))))
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)

            ruler(days: days, solar: Self.solar(days), month: month, chosen: chosen, night: night) {
                date = HijriDates.date(year, month, $0)
            }
        }
        .padding(.vertical, 4)
    }

    private func ruler(days: [Date], solar: [Solar], month: Int, chosen: Int, night: Date, move: @escaping (Int) -> Void) -> some View {
        let lunar = appearance.accent, other = DataPalette.categorical(0)
        let solarDay = HijriDates.gregorian.component(.day, from: night)
        return GeometryReader { geometry in
            let size = geometry.size, step = size.width / CGFloat(days.count), mirrored = direction == .rightToLeft
            /// The left edge of a run of days, however the ruler runs.
            let left = { (first: Int, last: Int) -> CGFloat in mirrored ? size.width - CGFloat(last) * step : CGFloat(first - 1) * step }
            let at = left(chosen, chosen) + step / 2
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    func bar(_ name: String, first: Int, last: Int, top: CGFloat, color: Color) {
                        let box = CGRect(x: left(first, last) + 1, y: top, width: CGFloat(last - first + 1) * step - 2, height: 30)
                        context.fill(Path(roundedRect: box, cornerRadius: 8), with: .color(color.opacity(0.2)))
                        for day in first ..< last {
                            let x = mirrored ? size.width - CGFloat(day) * step : CGFloat(day) * step
                            var tick = Path()
                            tick.move(to: CGPoint(x: x, y: top + 23)); tick.addLine(to: CGPoint(x: x, y: top + 30))
                            context.stroke(tick, with: .color(color.opacity(0.6)), lineWidth: 1)
                        }
                        let fit = WordFit.size(name, from: 13, weight: .semibold, width: box.width - 8)
                        if fit >= 7 {
                            context.draw(Text(name).font(.system(size: fit, weight: .semibold)).foregroundColor(.primary), at: CGPoint(x: box.midX, y: top + 12))
                        }
                    }
                    bar(monthNames[month - 1], first: 1, last: days.count, top: 24, color: lunar)
                    for span in solar { bar(span.name, first: span.first, last: span.last, top: 58, color: other) }

                    var line = Path()
                    line.move(to: CGPoint(x: at, y: 20)); line.addLine(to: CGPoint(x: at, y: 92))
                    context.stroke(line, with: .color(.primary), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    func number(_ value: Int, y: CGFloat, color: Color) {
                        let mark = context.resolve(Text(value.formatted()).font(.system(size: 13, weight: .bold)).foregroundColor(color))
                        let wide = mark.measure(in: size).width / 2
                        context.draw(mark, at: CGPoint(x: min(max(at, wide), size.width - wide), y: y))
                    }
                    number(chosen, y: 9, color: lunar)
                    number(solarDay, y: 103, color: other)
                }
                PictureScrub<Int>(find: { point in
                    let along = mirrored ? size.width - point.x : point.x
                    let day = min(max(Int(along / step) + 1, 1), days.count)
                    return PictureSpot(id: day, frame: CGRect(x: left(day, day), y: 24, width: step, height: 64))
                }, callout: { _ in nil }, tap: move, reached: move, ringed: false)
            }
        }
        .frame(height: 112)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(chosen.formatted()) \(monthNames[month - 1]), \(HijriDates.text(night))"))
        .accessibilityAdjustableAction { way in
            move(min(max(chosen + (way == .increment ? 1 : -1), 1), days.count))
        }
    }
}

// MARK: - The year as a wheel

/// The twelve months round a wheel, each as long as it is this year, with the days that are marked in it,
/// the solar months running behind it, and a hand on the chosen day.
struct YearWheel: View {
    private struct Marked: Identifiable { let month: Int; let day: Int; let name: String; var id: Int { month * 100 + day } }

    private static let marked: [Marked] = [
        Marked(month: 1, day: 10, name: String(localized: "‘Aashuraa’")),
        Marked(month: 9, day: 1, name: String(localized: "First fast")),
        Marked(month: 10, day: 1, name: String(localized: "‘Eid al-FiTr")),
        Marked(month: 12, day: 9, name: String(localized: "‘Arafah")),
        Marked(month: 12, day: 10, name: String(localized: "‘Eid al-ADHa")),
    ]

    private let year: Int, shift: Int
    private let lengths: [Int]
    /// Days into the year the hand stands at, from 0; nil on a year that is not the one being lived.
    private let today: Int?
    @State private var month: Int

    init(date: Date) {
        let parts = HijriDates.hijri.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1448, month: parts.month ?? 1, today: (parts.month ?? 1, parts.day ?? 1))
    }

    /// A year named by its own number, open on `month`. `today` is the day being lived, or nil where the
    /// year shown is another one (the wheel then has no hand); `shift` is the days its reader moves the
    /// calendar by.
    init(year: Int, month: Int, today: (month: Int, day: Int)?, shift: Int = 0) {
        self.year = year
        self.shift = shift
        let lengths = (1 ... 12).map { HijriDates.days(inMonth: $0, of: year) }
        self.lengths = lengths
        self.today = today.map { today in
            let month = min(max(today.month, 1), 12)
            return lengths.prefix(month - 1).reduce(0, +) + min(max(today.day, 1), lengths[month - 1]) - 1
        }
        _month = State(initialValue: min(max(month, 1), 12))
    }

    private var total: Int { lengths.reduce(0, +) }
    /// Days before a month begins.
    private func before(_ month: Int) -> Int { lengths.prefix(month - 1).reduce(0, +) }
    private func degrees(_ days: Double) -> Double { days * 360 / Double(total) }

    /// Where the year stands under its number: the day it is on, or its length where it is not this year.
    private var standing: String {
        today.map { String(localized: "Day \($0 + 1) of \(total)") } ?? String(localized: "\(total) days")
    }

    private static func color(_ month: Int) -> Color {
        if month == 9 { return DataPalette.categorical(5) }
        return hijriMonths[month - 1].isSacred ? DataPalette.categorical(6) : Color.secondary.opacity(0.35)
    }

    var body: some View {
        let first = HijriDates.date(year, 1, 1, shift: shift)
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { geometry in
                let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2), side = min(geometry.size.width, geometry.size.height)
                let outer = side / 2 - 30, inner = outer * 0.66
                ZStack {
                    Canvas { context, _ in
                        for number in 1 ... 12 {
                            let from = degrees(Double(before(number))) + 0.8, to = degrees(Double(before(number) + lengths[number - 1])) - 0.8
                            let chosen = number == month
                            context.fill(YouRound.slice(center, inner: inner, outer: outer + (chosen ? 5 : 0), from: from, to: to), with: .color(Self.color(number)))
                            if chosen { context.stroke(YouRound.slice(center, inner: inner, outer: outer + 5, from: from, to: to), with: .color(.primary), lineWidth: 1.5) }
                            let middle = (from + to) / 2
                            context.draw(Text(verbatim: number.formatted()).font(.system(size: 15, weight: .bold)).foregroundColor(hijriMonths[number - 1].isSacred || number == 9 ? .white : .primary),
                                         at: YouRound.point(center, (inner + outer) / 2, middle))
                        }
                        // The solar months, as ticks inside the ring with their short names between them.
                        for step in 0 ..< 13 {
                            guard let start = HijriDates.gregorian.date(byAdding: .month, value: step, to: HijriDates.gregorian.dateInterval(of: .month, for: first)?.start ?? first),
                                  let next = HijriDates.gregorian.date(byAdding: .month, value: 1, to: start) else { continue }
                            let from = max(start.timeIntervalSince(first) / 86_400, 0), to = min(next.timeIntervalSince(first) / 86_400, Double(total))
                            guard to > from else { continue }
                            var tick = Path()
                            tick.move(to: YouRound.point(center, inner - 3, degrees(from)))
                            tick.addLine(to: YouRound.point(center, inner - 15, degrees(from)))
                            context.stroke(tick, with: .color(.secondary.opacity(0.6)), lineWidth: 1)
                            if to - from > 14 {
                                context.draw(Text(HijriDates.solarMonths[HijriDates.gregorian.component(.month, from: start) - 1]).font(.system(size: 9.5, weight: .medium)).foregroundColor(.secondary),
                                             at: YouRound.point(center, inner - 13, degrees((from + to) / 2)))
                            }
                        }
                        for day in Self.marked {
                            let at = YouRound.point(center, outer + 11, degrees(Double(before(day.month) + day.day) - 0.5))
                            context.fill(PointedStar().path(in: CGRect(x: at.x - 6, y: at.y - 6, width: 12, height: 12)), with: .color(DataPalette.categorical(3)))
                        }
                        if let today {
                            var hand = Path()
                            hand.move(to: YouRound.point(center, inner - 2, degrees(Double(today) + 0.5)))
                            hand.addLine(to: YouRound.point(center, outer + 8, degrees(Double(today) + 0.5)))
                            context.stroke(hand, with: .color(.primary), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        }
                    }
                    VStack(spacing: 0) {
                        Text(verbatim: year.formatted(.number.grouping(.never))).font(.system(size: 26, weight: .bold)).monospacedDigit()
                        Text(standing).font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    .minimumScaleFactor(0.6).lineLimit(1)
                    .frame(width: inner * 0.9)
                    .position(center)
                    PictureScrub<Int>(find: { point in
                        let distance = hypot(point.x - center.x, point.y - center.y)
                        guard distance > inner * 0.5, distance < outer + 30 else { return nil }
                        let turned = YouRound.angle(of: point, from: center)
                        let number = (1 ... 12).last { degrees(Double(before($0))) <= turned } ?? 1
                        let at = YouRound.point(center, outer, degrees(Double(before(number)) + Double(lengths[number - 1]) / 2))
                        return PictureSpot(id: number, frame: CGRect(x: at.x - 4, y: at.y - 4, width: 8, height: 8))
                    }, callout: { _ in nil }, tap: { month = $0 }, reached: { month = $0 }, ringed: false,
                       turns: { point in
                        let distance = hypot(point.x - center.x, point.y - center.y)
                        return distance > inner - 16 && distance < outer + 20
                    })
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 440)
            .frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(year.formatted(.number.grouping(.never))), \(standing)")
            VStack(alignment: .leading, spacing: 3) {
                let start = HijriDates.date(year, month, 1, shift: shift), end = HijriDates.date(year, month, lengths[month - 1], shift: shift)
                Text(verbatim: "\(month.formatted()). \(monthTitle(month - 1))".interfaceParagraph).font(.headline)
                Text(HijriDates.text(start, end)).font(.subheadline).foregroundStyle(.secondary)
                Text("\(lengths[month - 1]) days").font(.subheadline).foregroundStyle(.secondary)
                ForEach(Self.marked.filter { $0.month == month }) { day in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        PointedStar().fill(DataPalette.categorical(3)).frame(width: 11, height: 11)
                        Text(verbatim: "\(day.name)\(AppLanguage.isArabicScript ? "،" : ",") \(HijriDates.text(HijriDates.date(year, day.month, day.day, shift: shift)))".interfaceParagraph).font(.subheadline)
                    }
                    .accessibilityElement(children: .combine)
                }
                Text(hijriMonths[month - 1].note).font(.subheadline).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
            }
            FlowLegend(names: [(String(localized: "The four sacred months"), DataPalette.categorical(6)), (monthTitle(8), DataPalette.categorical(5)),
                               (String(localized: "A marked day"), DataPalette.categorical(3))])
            PictureSource("bukhari:3197", "Bukhārī 3197")
        }
    }
}

// MARK: - Ramadan through the seasons

/// Thirty-three Ramadans on one solar year: January at the top, each Ramadan an arc where it falls, the
/// nearest year on the inside. Every one starts ten or eleven days before the last, so they wind back
/// through the seasons and come home.
struct RamadanWalk: View {
    private struct Month { let year: Int; let start: Date; let end: Date; let from: Double; let length: Double }

    private let months: [Month]
    private let twice: Int?
    @State private var chosen = 0

    init(date: Date) {
        self.init(year: HijriDates.hijri.component(.year, from: date))
    }

    /// From a Hijri year, with the days its reader moves the calendar by.
    init(year first: Int, shift: Int = 0) {
        let months = (first ... first + 32).map { year -> Month in
            let start = HijriDates.date(year, 9, 1, shift: shift), days = HijriDates.days(inMonth: 9, of: year)
            return Month(year: year, start: start, end: HijriDates.date(year, 9, days, shift: shift), from: HijriDates.turn(start), length: Double(days) / 365.25)
        }
        self.months = months
        let years = months.map { HijriDates.gregorian.component(.year, from: $0.start) }
        twice = zip(years, years.dropFirst()).first { $0 == $1 }?.0
    }

    /// Warm where the days are long and cool where they are short, where the reader lives.
    private static let southern: Bool = {
        #if HAS_ADHAN
        return (LiveState.shared.currentLocation?.latitude ?? 1) < 0
        #else
        return false
        #endif
    }()
    private static func color(_ turn: Double) -> Color {
        let long = (1 - cos((turn - 0.473 + 0.5) * 2 * .pi)) / 2, warmth = southern ? 1 - long : long
        return Color(red: 0.30 + 0.66 * warmth, green: 0.56 + 0.02 * warmth, blue: 0.95 - 0.75 * warmth)
    }

    var body: some View {
        let picked = months[chosen]
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { geometry in
                let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2), side = min(geometry.size.width, geometry.size.height)
                let outer = side / 2 - 22, hole = outer * 0.36, step = (outer - hole) / CGFloat(months.count)
                let ring = { (index: Int) -> CGFloat in hole + (CGFloat(index) + 0.5) * step }
                ZStack {
                    Canvas { context, _ in
                        let names = HijriDates.solarMonths
                        for month in 0 ..< 12 {
                            var ray = Path()
                            ray.move(to: YouRound.point(center, hole, Double(month) * 30))
                            ray.addLine(to: YouRound.point(center, outer + 3, Double(month) * 30))
                            context.stroke(ray, with: .color(.secondary.opacity(0.22)), lineWidth: 1)
                            context.draw(Text(names[month]).font(.system(size: 10.5, weight: .medium)).foregroundColor(.secondary), at: YouRound.point(center, outer + 13, Double(month) * 30 + 15))
                        }
                        for (index, month) in months.enumerated() {
                            var arc = Path()
                            arc.addArc(center: center, radius: ring(index), startAngle: .degrees(month.from * 360 - 90), endAngle: .degrees((month.from + month.length) * 360 - 90), clockwise: false)
                            let lit = index == chosen
                            if lit { context.stroke(arc, with: .color(.primary), style: StrokeStyle(lineWidth: step + 5, lineCap: .round)) }
                            context.stroke(arc, with: .color(Self.color(month.from + month.length / 2)), style: StrokeStyle(lineWidth: lit ? step + 1.5 : step * 0.8, lineCap: .round))
                        }
                    }
                    VStack(spacing: 0) {
                        Text(verbatim: picked.year.formatted(.number.grouping(.never))).font(.system(size: 21, weight: .bold)).monospacedDigit()
                        Text(verbatim: HijriDates.gregorian.component(.year, from: picked.start).formatted(.number.grouping(.never))).font(.system(size: 12)).foregroundStyle(.secondary).monospacedDigit()
                    }
                    .frame(width: hole * 1.6)
                    .minimumScaleFactor(0.6)
                    .position(center)
                    PictureScrub<Int>(find: { point in
                        let distance = hypot(point.x - center.x, point.y - center.y), turned = YouRound.angle(of: point, from: center) / 360
                        // The arc under the finger: near its own ring, and across its own weeks.
                        let found = months.indices.min { one, other in
                            func away(_ index: Int) -> CGFloat {
                                let month = months[index]
                                var along = turned - (month.from + month.length / 2)
                                along -= along.rounded()
                                return hypot(ring(index) - distance, CGFloat(max(0, abs(along) - month.length / 2) * 2 * .pi) * distance)
                            }
                            return away(one) < away(other)
                        } ?? 0
                        let at = YouRound.point(center, ring(found), (months[found].from + months[found].length / 2) * 360)
                        return PictureSpot(id: found, frame: CGRect(x: at.x - 2, y: at.y - 2, width: 4, height: 4))
                    }, callout: { _ in nil }, tap: { chosen = $0 }, reached: { chosen = $0 }, ringed: false,
                       turns: { point in
                        let distance = hypot(point.x - center.x, point.y - center.y)
                        return distance > hole && distance < outer + 8
                    })
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 440)
            .frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "Ramadan in each of 33 years"))
            .accessibilityValue("\(picked.year.formatted(.number.grouping(.never))): \(HijriDates.text(picked.start, picked.end))")
            .accessibilityAdjustableAction { direction in chosen = min(max(chosen + (direction == .increment ? 1 : -1), 0), months.count - 1) }
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: "\(monthTitle(8)) \(picked.year.formatted(.number.grouping(.never)))".interfaceParagraph).font(.headline)
                Text(HijriDates.text(picked.start, picked.end)).font(.subheadline).foregroundStyle(.secondary)
                if let twice {
                    Text("In \(twice.formatted(.number.grouping(.never))) Ramadan begins twice.").font(.subheadline).padding(.top, 2)
                }
            }
            FlowLegend(names: [(String(localized: "When your days are long"), Self.color(Self.southern ? 0.97 : 0.473)), (String(localized: "When your days are short"), Self.color(Self.southern ? 0.473 : 0.97))])
        }
    }
}

// MARK: - An age counted both ways

/// A life measured in years of the moon and years of the sun, one bar over the other, with the fifteenth
/// moon year marked: the age most scholars hold a person accountable at, if nothing came earlier.
private struct TwoAges: View {
    @Environment(\.appearance) private var appearance
    @State private var born: Date

    /// The converter's date when it is an old one, since that is likely the date being asked about.
    init(date: Date) {
        let now = Date(), years = HijriDates.gregorian.dateComponents([.year], from: date, to: now).year ?? 0
        _born = State(initialValue: (5 ... 120).contains(years) ? date : HijriDates.gregorian.date(byAdding: .year, value: -20, to: now) ?? now)
    }

    var body: some View {
        let now = Date(), solar = HijriDates.gregorian, lunar = HijriDates.hijri
        let moon = lunar.dateComponents([.year, .month], from: born, to: now), sun = solar.dateComponents([.year, .month], from: born, to: now)
        let moons = now.timeIntervalSince(born) / 86_400 / 354.367, suns = now.timeIntervalSince(born) / 86_400 / 365.2425
        let fifteen = lunar.date(byAdding: .year, value: 15, to: born) ?? now
        let fasts = HijriDates.ramadans(from: born, to: now).count, owed = fifteen <= now ? HijriDates.ramadans(from: fifteen, to: now).count : nil
        VStack(alignment: .leading, spacing: 14) {
            DatePicker("Born", selection: $born, in: ...now, displayedComponents: .date)
                .font(.headline)
            ruler(String(localized: "By the moon"), years: moons, longest: moons, words: words(moon), color: appearance.accent, mark: 15)
            ruler(String(localized: "By the sun"), years: suns, longest: moons, words: words(sun), color: DataPalette.categorical(3), mark: nil)
            VStack(alignment: .leading, spacing: 6) {
                fact(String(localized: "Ramadans in this life so far"), fasts.formatted())
                fact(fifteen <= now ? String(localized: "Turned fifteen by the moon") : String(localized: "Turns fifteen by the moon"), HijriDates.text(fifteen))
                if let owed { fact(String(localized: "Ramadans since then"), owed.formatted()) }
            }
            Text("Zakaah's year and the age of fifteen are both counted by the moon.")
                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            PictureSource("bukhari:2664", "Bukhārī 2664")
        }
    }

    private func words(_ parts: DateComponents) -> String {
        Self.age.string(from: DateComponents(year: max(parts.year ?? 0, 0), month: max(parts.month ?? 0, 0))).map(\.localizedDigits) ?? ""
    }
    private static let age: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        formatter.allowedUnits = [.year, .month]
        return formatter
    }()

    private func fact(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name).font(.subheadline).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value).font(.subheadline.weight(.semibold)).monospacedDigit().multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private func ruler(_ name: String, years: Double, longest: Double, words: String, color: Color, mark: Int?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(name).font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text(words).font(.subheadline).foregroundStyle(.secondary)
            }
            Canvas { context, size in
                let unit = size.width / CGFloat(max(longest.rounded(.up), 1)), gap: CGFloat = unit > 6 ? 1.5 : 0.6
                for index in 0 ..< Int(years.rounded(.up)) {
                    let part = min(years - Double(index), 1), five = (index + 1).isMultiple(of: 5)
                    let box = CGRect(x: CGFloat(index) * unit, y: 0, width: max(unit * CGFloat(part) - gap, 0.5), height: size.height)
                    context.fill(Path(roundedRect: box, cornerRadius: min(unit / 4, 4)), with: .color(color.opacity(index + 1 == mark ? 1 : five ? 0.8 : 0.45)))
                    if index + 1 == mark { context.stroke(Path(roundedRect: box, cornerRadius: min(unit / 4, 4)), with: .color(.primary), lineWidth: 1.5) }
                }
            }
            .frame(height: 24)
            // A canvas counts from its left whatever the language: in Arabic the years began at the
            // far side from the name over them. Boxes only, so the mirror turns no text (2026-12-25).
            .flipsForRightToLeftLayoutDirection(true)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Every year since the Hijrah

/// One square for each year since the Prophet ﷺ came to Madinah, forty to a row, with the years that
/// closed a life or opened a chapter lit.
struct YearsSinceHijrah: View {
    struct Note { let year: Int; let words: String; let kind: Int }

    static let notes: [Note] = [
        Note(year: 1, words: String(localized: "The Prophet ﷺ comes to Madinah"), kind: 0),
        Note(year: 2, words: String(localized: "Badr"), kind: 0),
        Note(year: 5, words: String(localized: "The Trench"), kind: 0),
        Note(year: 8, words: String(localized: "Makkah opened"), kind: 0),
        Note(year: 10, words: String(localized: "The Farewell Hajj"), kind: 0),
        Note(year: 11, words: String(localized: "The Prophet ﷺ dies, and Abu Bakr leads"), kind: 0),
        Note(year: 13, words: String(localized: "Abu Bakr dies, and ‘Umar leads"), kind: 1),
        Note(year: 23, words: String(localized: "‘Umar is killed, and ‘Uthmaan leads"), kind: 1),
        Note(year: 35, words: String(localized: "‘Uthmaan is killed, and ‘Ali leads"), kind: 1),
        Note(year: 40, words: String(localized: "‘Ali is killed"), kind: 1),
        Note(year: 150, words: String(localized: "Abu Hanifah dies"), kind: 2),
        Note(year: 179, words: String(localized: "Maalik dies"), kind: 2),
        Note(year: 204, words: String(localized: "Ash-Shaafi‘i dies"), kind: 2),
        Note(year: 241, words: String(localized: "Ahmad ibn Hanbal dies"), kind: 2),
        Note(year: 256, words: String(localized: "Al-Bukhaari dies"), kind: 2),
        Note(year: 261, words: String(localized: "Muslim dies"), kind: 2),
        Note(year: 273, words: String(localized: "Ibn Maajah dies"), kind: 2),
        Note(year: 275, words: String(localized: "Abu Daawood dies"), kind: 2),
        Note(year: 279, words: String(localized: "At-Tirmidhi dies"), kind: 2),
        Note(year: 303, words: String(localized: "An-Nasaa’i dies"), kind: 2),
        Note(year: 310, words: String(localized: "At-Tabari dies"), kind: 2),
        Note(year: 656, words: String(localized: "Baghdad falls to the Mongols"), kind: 1),
        Note(year: 676, words: String(localized: "An-Nawawi dies"), kind: 2),
        Note(year: 728, words: String(localized: "Ibn Taymiyyah dies"), kind: 2),
        Note(year: 751, words: String(localized: "Ibn al-Qayyim dies"), kind: 2),
        Note(year: 774, words: String(localized: "Ibn Katheer dies"), kind: 2),
        Note(year: 852, words: String(localized: "Ibn Hajar dies"), kind: 2),
        Note(year: 1206, words: String(localized: "Muhammad ibn ‘Abd al-Wahhaab dies"), kind: 2),
        Note(year: 1420, words: String(localized: "Ibn Baaz and al-Albaani die"), kind: 2),
        Note(year: 1421, words: String(localized: "Ibn ‘Uthaymeen dies"), kind: 2),
    ]
    private static func color(_ kind: Int) -> Color { DataPalette.categorical([5, 1, 0][kind]) }
    private static let across = 40

    @Environment(\.layoutDirection) private var direction
    private let last = HijriDates.hijri.component(.year, from: Date())
    @State private var chosen = 1

    /// What a year is in: the Prophet's ﷺ years in Madinah, then the four who led after him.
    private static func ground(_ year: Int) -> Color {
        year <= 11 ? color(0).opacity(0.5) : year <= 40 ? color(1).opacity(0.45) : Color.secondary.opacity(0.2)
    }

    /// The square of a year: the first at the side the language reads from.
    private func box(_ year: Int, _ width: CGFloat) -> CGRect {
        let step = (width - Self.edge * 2) / CGFloat(Self.across), column = (year - 1) % Self.across, row = (year - 1) / Self.across
        return CGRect(x: Self.edge + CGFloat(direction == .rightToLeft ? Self.across - 1 - column : column) * step + 0.6, y: Self.edge + CGFloat(row) * step + 0.6, width: step - 1.2, height: step - 1.2)
    }
    /// Room for the ring round a square on the edge.
    private static let edge: CGFloat = 4

    var body: some View {
        let rows = (last + Self.across - 1) / Self.across, note = Self.notes.first { $0.year == chosen }
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        for year in 1 ... last { context.fill(Path(roundedRect: box(year, width), cornerRadius: 1.5), with: .color(Self.ground(year))) }
                        for note in Self.notes { context.fill(Path(roundedRect: box(note.year, width).insetBy(dx: -0.6, dy: -0.6), cornerRadius: 2), with: .color(Self.color(note.kind))) }
                        context.stroke(Path(roundedRect: box(last, width).insetBy(dx: -1.5, dy: -1.5), cornerRadius: 2.5), with: .color(.primary.opacity(0.7)), lineWidth: 1)
                        context.stroke(Path(roundedRect: box(chosen, width).insetBy(dx: -3, dy: -3), cornerRadius: 3.5), with: .color(.primary), lineWidth: 2)
                    }
                    PictureScrub<Int>(find: { point in
                        // A lit year near the finger first, since the squares are smaller than a fingertip.
                        let lit = Self.notes.map { PictureSpot(id: $0.year, frame: box($0.year, width)) }
                        if let near = nearestSpot(lit, to: point, reach: 9) { return near }
                        let step = (width - Self.edge * 2) / CGFloat(Self.across)
                        let column = Int((point.x - Self.edge) / step), row = Int((point.y - Self.edge) / step)
                        guard (0 ..< Self.across).contains(column), row >= 0 else { return nil }
                        let year = row * Self.across + (direction == .rightToLeft ? Self.across - 1 - column : column) + 1
                        guard (1 ... last).contains(year) else { return nil }
                        return PictureSpot(id: year, frame: box(year, width))
                    }, callout: { _ in nil }, tap: { chosen = $0 }, reached: { chosen = $0 }, ringed: false)
                }
                .environment(\.layoutDirection, .leftToRight)
            }
            .aspectRatio((CGFloat(Self.across) + 1) / (CGFloat(rows) + 1), contentMode: .fit)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "\(last) years since the Hijrah"))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(chosen.formatted(.number.grouping(.never))) AH").font(.headline).monospacedDigit()
                Text(verbatim: solar(chosen)).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                Text(note?.words ?? (chosen == last ? String(localized: "This year") : " ")).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            FlowLegend(names: [(String(localized: "The Prophet ﷺ in Madinah"), Self.color(0)), (String(localized: "The four caliphs, and what befell the Muslims"), Self.color(1)), (String(localized: "A scholar's death"), Self.color(2))])
        }
    }

    /// The solar years a Hijri year falls in: one, or the two it crosses.
    private func solar(_ year: Int) -> String {
        let start = HijriDates.gregorian.component(.year, from: HijriDates.date(year, 1, 1)), end = HijriDates.gregorian.component(.year, from: HijriDates.date(year, 12, 29))
        let range = start == end ? start.formatted(.number.grouping(.never)) : "\(start.formatted(.number.grouping(.never))) – \(end.formatted(.number.grouping(.never)))"
        return String(localized: "\(range.interfaceParagraph) CE")
    }
}

// MARK: - The page

struct HijriPicturesView: View {
    private let year: Int, month: Int, day: Int, shift: Int
    private let date: Date

    /// The converter's way in: a moment, read off the calendar as it stands.
    init(date: Date) {
        let parts = HijriDates.hijri.dateComponents([.year, .month, .day], from: date)
        year = parts.year ?? 1448
        month = parts.month ?? 1
        day = parts.day ?? 1
        shift = 0
        self.date = date
    }

    /// The Adhan tab's way in: its own day, and the days its reader moves the calendar by, so every date
    /// here is the one that tab shows.
    init(year: Int, month: Int, day: Int, shift: Int) {
        self.year = year
        self.month = month
        self.day = day
        self.shift = shift
        date = HijriDates.date(year, month, day, shift: shift)
    }

    var body: some View {
        List {
            Group {
                SceneSection(scene: "moonRow")
                Section {
                    DataChartBlock(title: String(localized: "Slide round the month and watch its moon"), note: nil) { MonthOfMoons(year: year, month: month, day: day, shift: shift) }
                } header: {
                    ResourceSectionHeader(String(localized: "THE MONTH"), icon: "moonphase.waxing.crescent")
                }
                Section {
                    DataChartBlock(title: String(localized: "Twelve months, four of them sacred"), note: nil) { YearWheel(year: year, month: month, today: (month, day), shift: shift) }
                } header: {
                    ResourceSectionHeader(String(localized: "hijri.year", defaultValue: "THE YEAR"), icon: "circle.dashed")
                }
                Section {
                    DataChartBlock(title: String(localized: "Ramadan walks back through the seasons, and comes home after 33 years"), note: nil) { RamadanWalk(year: year, shift: shift) }
                } header: {
                    ResourceSectionHeader(String(localized: "RAMADAN'S WALK"), icon: "arrow.counterclockwise")
                }
                Section {
                    DataChartBlock(title: String(localized: "You are older by the moon"), note: nil) { TwoAges(date: date) }
                } header: {
                    ResourceSectionHeader(String(localized: "TWO AGES"), icon: "ruler")
                }
                Section {
                    DataChartBlock(title: String(localized: "Every year since the Hijrah, one square each"), note: nil) { YearsSinceHijrah() }
                } header: {
                    ResourceSectionHeader(String(localized: "SINCE THE HIJRAH"), icon: "square.grid.4x3.fill")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "hijriCalendarConverter")
        .navigationTitle(String(localized: "The Calendar in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A ring of moons from new to full and back, for the door on the converter.
struct MoonRingPlate: View {
    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2), count = 12, moon = min(size.width, size.height) * 0.2, radius = min(size.width, size.height) / 2 - moon / 2
            for index in 0 ..< count {
                let turn = Double(index) / Double(count), at = YouRound.point(center, radius, turn * 360)
                let box = CGRect(x: at.x - moon / 2, y: at.y - moon / 2, width: moon, height: moon)
                context.fill(Path(ellipseIn: box), with: .color(.white.opacity(0.18)))
                context.fill(MoonLitShape(illumination: (1 - cos(turn * 2 * .pi)) / 2, isWaxing: turn < 0.5).path(in: box), with: .color(Color(white: 0.96)))
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(red: 0.07, green: 0.10, blue: 0.25)))
    }
}
#endif
