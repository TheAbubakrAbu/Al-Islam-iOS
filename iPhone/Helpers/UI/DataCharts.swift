import SwiftUI

#if os(iOS)
import Charts

// The charts on the app's data pages (Abu, 2026-12-06: "would be nice to have diagrams and histograms
// for all stuff related to that could be fire to see data better. Not just in hadith but also qiraat
// and analysis of that and the words of the quran resource and just all over"): the chain lengths and
// the Hadith Stats page, the Riwayah Statistics page, Quran Words, and the tajweed rule counts.
//
// One look for all of them. One series takes the accent alone; a chosen bar keeps full ink while the
// rest fade; the grid is a hairline; a number is printed only where it is needed: on the chosen bar,
// on a bar too short to read, at the end of a ranked bar. Every mark carries its value for VoiceOver,
// and each page keeps its figures in text too, so no number lives only in a chart.

/// How wide the widest of some words is at a size, so a chart can keep room for them: "1,896 Zählungen"
/// needs more than "1,896 counts".
enum DataTextWidth {
    static func widest(_ texts: [String], size: CGFloat, weight: UIFont.Weight = .regular) -> CGFloat {
        let font = UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
        return texts.map { ceil(($0 as NSString).size(withAttributes: [.font: font]).width) }.max() ?? 0
    }
}

/// One bar: what the axis names it, its value, and what VoiceOver says for the value.
struct DataBar: Identifiable, Hashable {
    let id: String
    let label: String
    let value: Double
    /// "1,053 hadiths": the value in words.
    let spoken: String

    init(id: String? = nil, label: String, value: Double, spoken: String) {
        self.id = id ?? label
        self.label = label
        self.value = value
        self.spoken = spoken
    }
}

/// One point of a line.
struct DataPoint: Identifiable, Hashable {
    let x: Double
    let y: Double
    var id: Double { x }
}

/// Hues for parts that are told apart by WHO they are, not how much (an estate's heirs): eight, in a
/// fixed order, each a step tuned for the light ground and another for the dark one, the order checked
/// for colour-blind separation between neighbours. A ninth part takes grey; it never cycles back.
enum DataPalette {
    private static let light: [UInt32] = [0x257de0, 0xf47230, 0x00b894, 0xf2a600, 0xee7fac, 0x008a17, 0x6a4ce2, 0xec4647]
    private static let dark: [UInt32] = [0x338ced, 0xe76624, 0x00a888, 0xd28e05, 0xe24d8b, 0x0aac23, 0x9887ef, 0xeb6263]

    static func categorical(_ index: Int) -> Color {
        guard index >= 0, index < light.count else { return Color(.systemGray) }
        let lightHex = light[index], darkHex = dark[index]
        return Color(UIColor { traits in
            uiColor(traits.userInterfaceStyle == .dark ? darkHex : lightHex)
        })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
                blue: CGFloat(hex & 0xff) / 255, alpha: 1)
    }
}

enum DataChartFormat {
    /// "23K", "1,053": short enough for an axis or a bar's end.
    static func short(_ value: Double) -> String {
        let figure = whole(value)
        return figure >= 10_000 ? figure.formatted(.number.notation(.compactName)) : figure.formatted()
    }

    /// A chart's figure as a whole number, for every label here. `Int(_:)` of a value too large for one,
    /// or of one that is not a number, stops the app: a twenty-digit number pasted into a money field of
    /// the Zakah Calculator did, and since the field is remembered, did again each time the page was
    /// opened (2026-12-25). Such a figure is held at the largest whole number instead.
    static func whole(_ value: Double) -> Int {
        guard value.isFinite else { return 0 }
        return Int(min(max(value.rounded(), -9e18), 9e18))
    }

    static func percent(_ value: Double, digits: Int = 1) -> String {
        (value / 100).formatted(.percent.precision(.fractionLength(digits)))
    }
}

/// A chart with its title above and its note below, the shape every chart row takes. The button at the end of
/// the title sends the block as a picture (`ShareChartButton`); `shares: false` for one that is not a chart
/// (a row of tiles, a door).
struct DataChartBlock<Chart: View>: View {
    let title: String
    var note: String? = nil
    var shares = true
    @ViewBuilder let chart: Chart

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                // A translation that writes a number out ("the 28") follows the reader's digits like every figure beside it.
                Text(title.localizedDigits)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ShareChartButton()
            }
            chart
            if let note {
                Text(note.localizedDigits)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sharesChart(title, off: !shares)
        .padding(.vertical, 6)
    }
}

/// Columns of counts in one hue. With `selected`, that column keeps full ink and the others fade; with
/// `select`, a tap anywhere over a column chooses it.
struct DataColumnChart: View {
    @Environment(\.appearance) private var appearance

    let bars: [DataBar]
    var selected: String? = nil
    var height: CGFloat = 160
    var xTitle: String? = nil
    var select: ((DataBar) -> Void)? = nil

    var body: some View {
        let top = max(bars.map(\.value).max() ?? 1, 1)
        let accent = appearance.accent
        titled(
            Chart(bars) { bar in
                let chosen = selected == nil || bar.id == selected
                BarMark(x: .value("Group", bar.id), y: .value("Count", bar.value), width: .ratio(0.66))
                    .foregroundStyle(chosen ? accent : accent.opacity(0.3))
                    .cornerRadius(4)
                    .annotation(position: .top, alignment: .center, spacing: 3) {
                        // The chosen bar's number, and any bar too short to be read as more than nothing.
                        if bar.id == selected || bar.value < top * 0.08 {
                            Text(DataChartFormat.short(bar.value))
                                .font(.caption2.weight(bar.id == selected ? .bold : .regular))
                                .monospacedDigit()
                                .foregroundStyle(bar.id == selected ? Color.primary : Color.secondary)
                                // Whole, wider than its bar if need be: the annotation is offered only
                                // the bar's width, and a narrow column cut "3,049" to "3,0..." (Abu,
                                // 2026-12-14, of a hadith book's chains: "chopped").
                                .fixedSize()
                        }
                    }
                    .accessibilityLabel(bar.label)
                    .accessibilityValue(bar.spoken)
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel(anchor: .top) {
                        if let id = value.as(String.self), let bar = bars.first(where: { $0.id == id }) {
                            Text(bar.label)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    AxisValueLabel(anchor: .trailing) {
                        if let number = value.as(Double.self) { Text(DataChartFormat.short(number)) }
                    }
                }
            }
            .dataChartScrub(tap: select.map { select -> (DataScrubPoint) -> Void in
                { point in
                    if let bar = bars.first(where: { AnyHashable($0.id) == point.id }) { select(bar) }
                }
            }) { proxy, location in
                guard let category = proxy.dataCategory(atX: location.x),
                      let bar = bars.first(where: { $0.id == category.id }) else { return nil }
                return DataScrubPoint(id: bar.id, x: category.x, callout: DataCallout(bar.label.isEmpty ? nil : bar.label, value: bar.spoken))
            }
        )
        .frame(height: height)
    }

    @ViewBuilder
    private func titled<Content: View>(_ chart: Content) -> some View {
        if let xTitle {
            chart.chartXAxisLabel(xTitle, position: .bottom, alignment: .center)
        } else {
            chart
        }
    }
}

/// The widest of a column of names, as they lay out unconstrained.
private struct DataLabelWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// A row chart's name column: every name measured at its natural width, the column as wide as the
/// widest up to `limit`, a longer name cut short with an ellipsis. No width is a line of its own.
private struct DataRowLabel: View {
    let text: String
    let font: Font
    let width: CGFloat?

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(Color.primary)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(width: width, alignment: .leading)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .background(
                Text(text).font(font).lineLimit(1).fixedSize().hidden()
                    .background(GeometryReader { proxy in
                        Color.clear.preference(key: DataLabelWidthKey.self, value: proxy.size.width)
                    })
            )
    }
}

/// Ranked bars, one row each, the name at the start and the figure at the end of the bar.
///
/// Plain SwiftUI rather than a `Chart`: on iOS 27 Swift Charts draws a category axis's names over
/// the bars when they do not fit beside them (the bars came out as hairlines under the names), and in
/// another layout it stops the app outright ("Custom UnitPoint values are not supported in
/// AxisValueLabel's anchor property", Quran Stats, 2026-12-06). A row of a name, a bar and a figure
/// needs no axis.
struct DataRowChart: View {
    @Environment(\.appearance) private var appearance

    let bars: [DataBar]
    var rowHeight: CGFloat = 26
    var labelFont: Font = .caption
    /// A ranked bar has room for the whole number: "10,231", never "10K" beside "6,689".
    var figure: (DataBar) -> String = { DataChartFormat.whole($0.value).formatted() }
    /// Bars beyond the first `emphasized` fade: the point is the first few.
    var emphasized: Int? = nil
    /// The widest the name column grows.
    var labelLimit: CGFloat = 170
    /// The bars' colour where it means something on the page (a tab's); nil is the accent.
    var tint: Color? = nil
    /// A tap on a row, where the row stands for something that opens.
    var select: ((DataBar) -> Void)? = nil

    @Environment(\.dynamicTypeSize) private var textSize
    @State private var labelWidth: CGFloat = 60
    /// A line of the names' text, for the rows that give a name a line of its own.
    @ScaledMetric(relativeTo: .caption) private var line: CGFloat = 17

    var body: some View {
        let top = bars.map(\.value).max().flatMap { $0 > 0 ? $0 : nil } ?? 1
        let accent = tint ?? appearance.accent
        let longest = DataTextWidth.widest(bars.prefix(40).map(figure), size: 11)
        // At the accessibility sizes a name cut to its column is no name ("Islamic Cent…" four times over).
        let stacked = textSize.isAccessibilitySize && labelWidth > labelLimit
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 8))
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                let ink = emphasized.map { index < $0 } ?? true ? accent : accent.opacity(0.35)
                layout {
                    DataRowLabel(text: bar.label, font: labelFont, width: stacked ? nil : min(labelWidth, labelLimit))
                    DataBarTrack(share: bar.value / top, figure: figure(bar), longest: longest) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(ink)
                    }
                }
                .frame(height: stacked ? line + rowHeight : rowHeight)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(bar.label)
                .accessibilityValue(bar.spoken)
                .modifier(DataRowAction(act: select.map { select -> () -> Void in { select(bar) } }))
            }
        }
        // The name in full (a long one is cut short in its column) and the value in words.
        .dataSlotScrub(.vertical, count: bars.count, tap: select.map { select -> (Int) -> Void in
            { index in
                Settings.shared.hapticFeedback()
                select(bars[index])
            }
        }) { index in
            DataCallout(bars[index].label, value: bars[index].spoken)
        }
        .onPreferenceChange(DataLabelWidthKey.self) { labelWidth = max($0, 20) }
    }
}

/// VoiceOver's way to open a row that opens on a tap; a row that only shows a figure is not a button.
private struct DataRowAction: ViewModifier {
    let act: (() -> Void)?

    func body(content: Content) -> some View {
        if let act {
            content.accessibilityAddTraits(.isButton).accessibilityAction { act() }
        } else {
            content
        }
    }
}

/// The rest of a row after its name: the bar, as long as its share of the longest, and its figure
/// just past its end. The longest bar leaves room for its own figure.
private struct DataBarTrack<Bar: View>: View {
    let share: Double
    let figure: String?
    /// The widest figure of the chart at the standard text size: every row keeps the same room, so the
    /// bars stay on one scale.
    let longest: CGFloat
    @ViewBuilder let bar: Bar

    /// How far the figures' text has grown from the standard size.
    @ScaledMetric(relativeTo: .caption2) private var grown: CGFloat = 1

    var body: some View {
        GeometryReader { geometry in
            let room: CGFloat = figure == nil ? 0 : min(max(50, longest + 5) * grown, geometry.size.width * 0.6)
            HStack(spacing: 4) {
                bar
                    .frame(width: max(2, (geometry.size.width - room) * CGFloat(min(max(share, 0), 1))))
                if let figure {
                    Text(figure)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .frame(height: geometry.size.height * 0.62)
            .frame(maxHeight: .infinity)
        }
    }
}

/// Rows on one shared scale, each a dot at its value on a faint track: WHEN each thing was, not how
/// much of it (a bar from zero would make a book of 256 AH look "bigger" than one of 179). The scale's
/// marks run as hairlines down every row and are named once, under the last.
struct DataDotRowChart: View {
    @Environment(\.appearance) private var appearance

    let bars: [DataBar]
    let domain: ClosedRange<Double>
    /// Where the scale is named: each value and what it says ("200 AH").
    var ticks: [(value: Double, label: String)] = []
    var figure: (DataBar) -> String = { DataChartFormat.whole($0.value).formatted() }
    /// A dot to set apart from the rest (the one the page is about), drawn larger in full ink.
    var highlighted: String? = nil
    var rowHeight: CGFloat = 26
    var labelFont: Font = .caption
    var labelLimit: CGFloat = 150

    @State private var labelWidth: CGFloat = 60
    private let figureWidth: CGFloat = 58

    var body: some View {
        let accent = appearance.accent
        let column = min(labelWidth, labelLimit)
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(bars) { bar in
                    let lit = highlighted == nil || bar.id == highlighted
                    HStack(spacing: 8) {
                        DataRowLabel(text: bar.label, font: labelFont, width: column)
                        GeometryReader { geometry in
                            let width = geometry.size.width
                            let size: CGFloat = bar.id == highlighted ? 11 : 9
                            ZStack(alignment: .leading) {
                                ForEach(ticks.indices, id: \.self) { index in
                                    Rectangle()
                                        .fill(Color.primary.opacity(0.08))
                                        .frame(width: 0.5)
                                        .offset(x: position(ticks[index].value, width: width))
                                }
                                Capsule()
                                    .fill(Color.primary.opacity(0.1))
                                    .frame(height: 2)
                                Circle()
                                    .fill(lit ? accent : accent.opacity(0.45))
                                    .frame(width: size, height: size)
                                    .offset(x: position(bar.value, width: width) - size / 2)
                            }
                            .frame(height: geometry.size.height)
                        }
                        Text(figure(bar))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(width: figureWidth, alignment: .trailing)
                    }
                    .frame(height: rowHeight)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(bar.label)
                    .accessibilityValue(bar.spoken)
                }
            }
            // The rows alone, not the scale's names under them.
            .dataSlotScrub(.vertical, count: bars.count) { index in
                DataCallout(bars[index].label, value: bars[index].spoken)
            }
            if !ticks.isEmpty {
                HStack(spacing: 8) {
                    Color.clear.frame(width: column, height: 1)
                    GeometryReader { geometry in
                        ForEach(ticks.indices, id: \.self) { index in
                            Text(ticks[index].label)
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .fixedSize()
                                .position(x: position(ticks[index].value, width: geometry.size.width),
                                          y: geometry.size.height / 2)
                        }
                    }
                    Color.clear.frame(width: figureWidth, height: 1)
                }
                .frame(height: 16)
                .accessibilityHidden(true)
            }
        }
        .onPreferenceChange(DataLabelWidthKey.self) { labelWidth = max($0, 20) }
    }

    /// The x of `value` across a track `width` wide, clamped to the track.
    private func position(_ value: Double, width: CGFloat) -> CGFloat {
        let span = max(domain.upperBound - domain.lowerBound, 1)
        let share = min(max((value - domain.lowerBound) / span, 0), 1)
        return width * CGFloat(share)
    }
}

/// One stretch of time from what opens it to what ends it: the two ends named with their hours, the part gone by
/// filled, and how much is left between them. A fast from Fajr to Maghrib, the daylight, an adhan to its iqamah.
struct DataStretchBar: View {
    struct End {
        let title: String
        let systemImage: String
        let date: Date
    }

    let start: End
    let end: End
    /// Points inside the stretch, a symbol over each: a reminder before the iqamah.
    var marks: [(systemImage: String, date: Date)] = []
    var tint: Color? = nil

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            let now = timeline.date
            VStack(alignment: .leading, spacing: 8) {
                if dynamicTypeSize.isAccessibilitySize {
                    end(start, .leading)
                    end(end, .leading)
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        end(start, .leading)
                        Spacer(minLength: 0)
                        end(end, .trailing)
                    }
                }
                bar(now)
                Text(verbatim: standing(now))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .center)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func end(_ end: End, _ side: HorizontalAlignment) -> some View {
        VStack(alignment: side, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Image(systemName: end.systemImage).accessibilityHidden(true)
                Text(end.title).fixedSize(horizontal: false, vertical: true)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(ClockFormat.string(end.date)).font(.headline.monospacedDigit())
        }
    }

    private func share(_ date: Date) -> CGFloat {
        let whole = end.date.timeIntervalSince(start.date)
        return whole > 0 ? CGFloat(min(max(date.timeIntervalSince(start.date) / whole, 0), 1)) : 0
    }

    private func bar(_ now: Date) -> some View {
        let accent = tint ?? appearance.accent
        let head: CGFloat = marks.isEmpty ? 0 : 16
        return Canvas { context, size in
            let track = CGRect(x: 0, y: size.height - 8, width: size.width, height: 8)
            let place: (CGFloat) -> CGFloat = { direction == .rightToLeft ? size.width * (1 - $0) : size.width * $0 }
            context.fill(Path(roundedRect: track, cornerRadius: 4), with: .color(accent.opacity(0.2)))
            let gone = share(now)
            if gone > 0 {
                let edges = [place(0), place(gone)].sorted()
                context.fill(Path(roundedRect: CGRect(x: edges[0], y: track.minY, width: max(edges[1] - edges[0], 8), height: 8), cornerRadius: 4), with: .color(accent))
            }
            for mark in marks {
                let x = min(max(place(share(mark.date)), 8), size.width - 8)
                var symbol = context.resolve(Image(systemName: mark.systemImage))
                symbol.shading = .color(.primary)
                context.draw(symbol, in: CGRect(x: x - 6, y: 0, width: 12, height: 12))
                context.fill(Path(CGRect(x: x - 1, y: track.minY - 2, width: 2, height: 10)), with: .color(.primary))
            }
        }
        .frame(height: 8 + head)
        .accessibilityHidden(true)
    }

    /// "10 h 40 m" before it opens and after it ends, "3 h 5 m left" in it.
    private func standing(_ now: Date) -> String {
        let inside = now > start.date && now < end.date
        let minutes = max(Int((end.date.timeIntervalSince(inside ? now : start.date) / 60).rounded()), 0)
        let length = minutes >= 60 ? String(localized: "\(minutes / 60) h \(minutes % 60) m") : String(localized: "\(minutes) min")
        return (inside ? String(localized: "\(length) left") : length).localizedDigits
    }
}

/// Two times for each row on one run of hours: a dot for each and the distance between them, so how far they
/// stand apart is seen before either is read. The longest day against the shortest, one city against another.
struct DataPairRowChart: View {
    struct Row: Identifiable, Equatable {
        let id: String
        let label: String
        var systemImage: String? = nil
        /// Hours from the start of the day: under 0 or over 24 where the other place is on another date.
        let first: Double
        let second: Double
        let firstText: String
        let secondText: String
        /// What the distance means, for the finger: "3 h 20 m earlier in Makkah".
        let difference: String
    }

    let rows: [Row]
    let names: (first: String, second: String)
    let colors: (first: Color, second: Color)

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.layoutDirection) private var direction

    private var span: ClosedRange<Double> {
        let hours = rows.flatMap { [$0.first, $0.second] }
        return floor((hours.min() ?? 4) - 0.4)...ceil((hours.max() ?? 22) + 0.4)
    }

    var body: some View {
        VStack(spacing: 12) {
            ForEach(rows) { line($0) }
        }
        .dataSlotScrub(.vertical, count: rows.count, spacing: 12) { index in
            guard rows.indices.contains(index) else { return nil }
            return DataCallout(rows[index].label, value: rows[index].difference)
        }
    }

    private func line(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            let title = HStack(spacing: 7) {
                if let systemImage = row.systemImage {
                    Image(systemName: systemImage).font(.subheadline).foregroundStyle(.secondary).frame(width: 24).accessibilityHidden(true)
                }
                Text(row.label).font(.subheadline.weight(.semibold))
            }
            let times = HStack(spacing: 12) {
                time(row.firstText, colors.first, names.first)
                time(row.secondText, colors.second, names.second)
            }
            if dynamicTypeSize.isAccessibilitySize {
                title
                times
            } else {
                HStack(alignment: .firstTextBaseline) {
                    title
                    Spacer(minLength: 8)
                    times
                }
            }
            GeometryReader { geometry in
                let span = span, width = geometry.size.width
                let place: (Double) -> CGFloat = { hour in
                    let along = CGFloat((hour - span.lowerBound) / (span.upperBound - span.lowerBound)) * width
                    return direction == .rightToLeft ? width - along : along
                }
                let from = place(row.second), to = place(row.first)
                ZStack {
                    Capsule().fill(Color.primary.opacity(0.07)).frame(width: width, height: 4).position(x: width / 2, y: 7)
                    Capsule()
                        .fill(LinearGradient(colors: from < to ? [colors.second, colors.first] : [colors.first, colors.second],
                                             startPoint: UnitPoint(x: 0, y: 0.5), endPoint: UnitPoint(x: 1, y: 0.5)))
                        .opacity(0.55)
                        .frame(width: max(abs(to - from), 1), height: 4).position(x: (from + to) / 2, y: 7)
                    dot(colors.second).position(x: from, y: 7)
                    dot(colors.first).position(x: to, y: 7)
                }
                .environment(\.layoutDirection, .leftToRight)
            }
            .frame(height: 14)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private func dot(_ color: Color) -> some View {
        Circle().fill(color).frame(width: 12, height: 12).background(Circle().fill(.background).padding(-2))
    }

    private func time(_ text: String, _ ink: Color, _ name: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(ink).frame(width: 7, height: 7)
            Text(text).font(.caption).monospacedDigit().fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(text)")
    }
}

/// Rows on one shared run of slots, each marked at the slots it occurs in: WHERE along a surah a topic
/// comes up, not how much of it. Slots side by side join into one block, a lone slot is never thinner
/// than the eye can find, and the number of slots stands at the row's end. The run is named once, under
/// the last row, by its two ends.
struct DataTickRowChart: View {
    struct Row: Identifiable, Hashable {
        let id: String
        let label: String
        /// The slots it occurs in (ayah numbers), in order.
        let places: [Int]
        /// "8 ayahs, from ayah 3 to ayah 30": the row in words.
        let spoken: String
    }

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    let rows: [Row]
    /// The first and the last slot of the run every row shares.
    let slots: ClosedRange<Int>
    /// What the run's two ends are called ("Ayah 1", "Ayah 30").
    var ends: (first: String, last: String)? = nil
    var rowHeight: CGFloat = 26
    var labelFont: Font = .caption
    var labelLimit: CGFloat = 150
    /// The marks' colour where it means something on the page; nil is the accent.
    var tint: Color? = nil
    /// A slot a line runs down through every row at: the ayah the rows are about.
    var marked: Int? = nil
    /// A tap on a row, where the row stands for something that opens.
    var select: ((Row) -> Void)? = nil

    @State private var labelWidth: CGFloat = 60
    @ScaledMetric(relativeTo: .caption2) private var grown: CGFloat = 1

    var body: some View {
        let accent = tint ?? appearance.accent
        let column = min(labelWidth, labelLimit)
        let figureWidth = (DataTextWidth.widest(rows.map { $0.places.count.formatted() }, size: 11) + 2) * grown
        let mirrored = direction == .rightToLeft
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows) { row in
                    HStack(spacing: 8) {
                        DataRowLabel(text: row.label, font: labelFont, width: column)
                        Canvas { context, size in
                            let track = CGRect(x: 0, y: size.height / 2 - 1, width: size.width, height: 2)
                            context.fill(Path(roundedRect: track, cornerRadius: 1), with: .color(Color.primary.opacity(0.1)))
                            for run in Self.runs(of: row.places) {
                                let span = Self.span(of: run, in: slots, width: size.width, mirrored: mirrored)
                                let block = CGRect(x: span.lowerBound, y: size.height * 0.24,
                                                   width: span.upperBound - span.lowerBound, height: size.height * 0.52)
                                context.fill(Path(roundedRect: block, cornerRadius: 1.5), with: .color(accent))
                            }
                            if let marked {
                                let span = Self.span(of: marked...marked, in: slots, width: size.width, mirrored: mirrored)
                                let line = CGRect(x: (span.lowerBound + span.upperBound) / 2 - 0.75, y: 0, width: 1.5, height: size.height)
                                context.fill(Path(line), with: .color(.primary.opacity(0.75)))
                            }
                        }
                        Text(row.places.count.formatted())
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .frame(width: figureWidth, alignment: .trailing)
                    }
                    .frame(height: rowHeight)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(row.label)
                    .accessibilityValue(row.spoken)
                    .modifier(DataRowAction(act: select.map { select -> () -> Void in { select(row) } }))
                }
            }
            // The rows alone, not the run's names under them.
            .dataSlotScrub(.vertical, count: rows.count, tap: select.map { select -> (Int) -> Void in
                { index in
                    Settings.shared.hapticFeedback()
                    select(rows[index])
                }
            }) { index in
                DataCallout(rows[index].label, value: rows[index].spoken)
            }
            if let ends {
                HStack(spacing: 8) {
                    Color.clear.frame(width: column, height: 1)
                    HStack(spacing: 4) {
                        Text(ends.first)
                        Spacer(minLength: 4)
                        Text(ends.last)
                    }
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    Color.clear.frame(width: figureWidth, height: 1)
                }
                .padding(.top, 2)
                .accessibilityHidden(true)
            }
        }
        .onPreferenceChange(DataLabelWidthKey.self) { labelWidth = max($0, 20) }
    }

    /// Slots that follow one another, as runs: [3, 4, 5, 9] is 3...5 and 9...9.
    static func runs(of places: [Int]) -> [ClosedRange<Int>] {
        var runs: [ClosedRange<Int>] = []
        for place in places.sorted() {
            if let last = runs.last, place <= last.upperBound + 1 {
                runs[runs.count - 1] = last.lowerBound...max(last.upperBound, place)
            } else {
                runs.append(place...place)
            }
        }
        return runs
    }

    /// Where a run of slots lies across a track `width` wide: at least two points, kept inside the track,
    /// and from the right in a right-to-left interface.
    static func span(of run: ClosedRange<Int>, in slots: ClosedRange<Int>, width: CGFloat, mirrored: Bool) -> ClosedRange<CGFloat> {
        let slot = width / CGFloat(max(slots.count, 1))
        var from = CGFloat(run.lowerBound - slots.lowerBound) * slot
        var to = CGFloat(run.upperBound - slots.lowerBound + 1) * slot
        // A hairline between neighbours that do not touch, where a slot is wide enough to spare it.
        if slot >= 4 { to -= 1 }
        if to - from < 2 {
            let middle = (from + to) / 2
            from = middle - 1
            to = middle + 1
        }
        from = min(max(from, 0), max(width - 2, 0))
        to = min(max(to, from + 2), width)
        return mirrored ? (width - to)...(width - from) : from...to
    }
}

/// One day's count, for `DataDayColumnChart`.
struct DataDayColumn: Identifiable, Hashable {
    let day: Date
    let value: Double
    var id: Date { day }
}

/// A column a day over a run of days, in the accent, the days named by date every week under them.
/// With `goal`, a dashed line across at that height, named at its start.
struct DataDayColumnChart: View {
    @Environment(\.appearance) private var appearance

    let days: [DataDayColumn]
    var goal: Double? = nil
    var goalLabel: String? = nil
    var height: CGFloat = 140
    /// What VoiceOver says for a day's value ("4 made up").
    var spoken: (DataDayColumn) -> String = { DataChartFormat.whole($0.value).formatted() }

    var body: some View {
        let accent = appearance.accent
        let top = max(days.map(\.value).max() ?? 1, goal ?? 0, 1)
        Chart {
            ForEach(days) { day in
                BarMark(x: .value("Day", day.day, unit: .day), y: .value("Count", day.value))
                    .foregroundStyle(accent)
                    .cornerRadius(2)
                    .accessibilityLabel(day.day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .accessibilityValue(spoken(day))
            }
            if let goal {
                RuleMark(y: .value("Goal", goal))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(Color.primary.opacity(0.45))
                    .annotation(position: .top, alignment: .leading, spacing: 2) {
                        if let goalLabel {
                            Text(goalLabel)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityHidden(true)
            }
        }
        .chartYScale(domain: 0...(top * 1.15))
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(format: .dateTime.day().month(.abbreviated), anchor: .topLeading)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let number = value.as(Double.self) { Text(DataChartFormat.short(number)) }
                }
            }
        }
        .dataChartScrub { proxy, location in
            // A day's column stands across its whole day: its middle is noon.
            guard let near = proxy.dataNearest(days, toX: location.x, at: { $0.day.addingTimeInterval(12 * 3600) }) else { return nil }
            return DataScrubPoint(id: near.item.day, x: near.x,
                                  callout: DataCallout(near.item.day.formatted(.dateTime.weekday(.wide).day().month(.wide)),
                                                       value: spoken(near.item)))
        }
        .frame(height: height)
    }
}

/// One row per item, its parts laid end to end in steps of the accent (the first part palest), with
/// the legend above.
struct DataStackRow: Identifiable, Hashable {
    let id: String
    let label: String
    let parts: [Double]
    let spoken: String
}

/// Plain SwiftUI for the same reason as `DataRowChart`.
struct DataStackedRowChart: View {
    @Environment(\.appearance) private var appearance

    let rows: [DataStackRow]
    /// The parts' names, in the order of each row's `parts`.
    let partNames: [String]
    var rowHeight: CGFloat = 30
    var figure: ((DataStackRow) -> String)? = nil
    var labelLimit: CGFloat = 170
    /// A tap on a row, where the row stands for something that opens.
    var select: ((DataStackRow) -> Void)? = nil

    @State private var labelWidth: CGFloat = 60

    var body: some View {
        let accent = appearance.accent
        let top = max(rows.map { $0.parts.reduce(0, +) }.max() ?? 1, 1)
        let longest = figure.map { DataTextWidth.widest(rows.map($0), size: 11) } ?? 0
        let steps: [Color] = partNames.indices.map { index in
            partNames.count < 2 ? accent : accent.opacity(0.35 + 0.65 * Double(index) / Double(partNames.count - 1))
        }
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                ForEach(Array(partNames.enumerated()), id: \.offset) { index, name in
                    HStack(spacing: 5) {
                        Circle().fill(steps[index]).frame(width: 8, height: 8)
                        Text(name).font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows) { row in
                    let total = row.parts.reduce(0, +)
                    HStack(spacing: 8) {
                        DataRowLabel(text: row.label, font: .caption, width: min(labelWidth, labelLimit))
                        DataBarTrack(share: total / top, figure: figure?(row), longest: longest) {
                            GeometryReader { geometry in
                                let gaps = CGFloat(max(row.parts.count - 1, 0)) * 2
                                HStack(spacing: 2) {
                                    ForEach(Array(row.parts.enumerated()), id: \.offset) { index, part in
                                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                                            .fill(steps[min(index, steps.count - 1)])
                                            .frame(width: max(0, (geometry.size.width - gaps) * CGFloat(total > 0 ? part / total : 0)))
                                    }
                                }
                            }
                        }
                    }
                    .frame(height: rowHeight)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(row.label)
                    .accessibilityValue(row.spoken)
                    .modifier(DataRowAction(act: select.map { select -> () -> Void in { select(row) } }))
                }
            }
            // Each part's own figure, which the row shows only as a length.
            .dataSlotScrub(.vertical, count: rows.count, tap: select.map { select -> (Int) -> Void in
                { index in
                    Settings.shared.hapticFeedback()
                    select(rows[index])
                }
            }) { index in
                let row = rows[index]
                return DataCallout(row.label, lines: row.parts.indices.map { part in
                    DataCallout.Line(label: partNames.indices.contains(part) ? partNames[part] : nil,
                                     value: DataChartFormat.whole(row.parts[part]).formatted(),
                                     color: steps[min(part, steps.count - 1)])
                })
            }
            .onPreferenceChange(DataLabelWidthKey.self) { labelWidth = max($0, 20) }
        }
    }
}

/// A rising share: the area under a line, and labelled points at the milestones.
struct DataCoverageChart: View {
    @Environment(\.appearance) private var appearance

    let points: [DataPoint]
    /// Points to mark and label with their share.
    let marked: [DataPoint]
    var xTitle: String
    var height: CGFloat = 190

    var body: some View {
        let accent = appearance.accent
        let last = points.last?.x ?? 1
        Chart {
            ForEach(points) { point in
                AreaMark(x: .value("Words", point.x), y: .value("Share", point.y))
                    .foregroundStyle(accent.opacity(0.14))
                LineMark(x: .value("Words", point.x), y: .value("Share", point.y))
                    .foregroundStyle(accent)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            ForEach(marked) { point in
                PointMark(x: .value("Words", point.x), y: .value("Share", point.y))
                    .foregroundStyle(accent)
                    .symbolSize(36)
                    // A point near the start labels to its right, clear of the axis; the last ends at
                    // its point, inside the plot.
                    .annotation(position: point.x < last * 0.08 ? .trailing : .top,
                                alignment: point.x > last * 0.9 ? .trailing : .center, spacing: 4) {
                        Text(DataChartFormat.percent(point.y))
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                    }
                    .accessibilityLabel(String(localized: "The \(Int(point.x)) most common"))
                    .accessibilityValue(DataChartFormat.percent(point.y))
            }
        }
        .chartXScale(domain: 1...last)
        .chartYScale(domain: 0...100)
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 25, 50, 75, 100]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let number = value.as(Double.self) { Text(DataChartFormat.percent(number, digits: 0)) }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: [1, 100, 200, 300, 400, 500].filter { $0 <= last }) { _ in
                AxisValueLabel(anchor: .top)
            }
        }
        .chartXAxisLabel(xTitle, position: .bottom, alignment: .center)
        .dataChartScrub { proxy, location in
            guard let near = proxy.dataNearest(points, toX: location.x, at: \.x),
                  let y = proxy.position(forY: near.item.y) else { return nil }
            return DataScrubPoint(id: near.item.x, x: near.x, dots: [.init(y: y, color: accent)],
                                  callout: DataCallout(String(localized: "The \(Int(near.item.x)) most common"),
                                                       value: DataChartFormat.percent(near.item.y)))
        }
        .frame(height: height)
    }
}

/// One whole split into a few parts, each its own color, laid end to end with a gap between: a thin
/// bar with no text, read beside a list whose rows carry the same colors and the figures.
struct DataSplitBar: View {
    struct Part: Identifiable, Hashable {
        let id: String
        let value: Double
        let color: Color
        let spoken: String
        /// A small line over the words in the callout, where a part has a name of its own ("Ayahs 1-5").
        var heading: String? = nil
    }

    let parts: [Part]
    var height: CGFloat = 14
    /// A tap on a part, where the part stands for something that opens.
    var select: ((Part) -> Void)? = nil
    /// "You are here": a place along the whole, counted in the parts' own unit from its start, where a pin
    /// stands. The part holding it keeps its color and the others pale beside it.
    var marker: Double? = nil

    @Environment(\.layoutDirection) private var direction
    /// The part under the finger.
    @State private var scrubbed: Int?

    /// The room the pin's head takes over the bar.
    private static let pinRoom: CGFloat = 8

    var body: some View {
        let total = max(parts.reduce(0) { $0 + $1.value }, 1)
        let holder = Self.holder(of: marker, in: parts)?.part
        GeometryReader { geometry in
            let gaps = CGFloat(max(parts.count - 1, 0)) * 2
            HStack(spacing: 2) {
                ForEach(Array(parts.enumerated()), id: \.element.id) { index, part in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(part.color.opacity(holder == nil || holder == index ? 1 : 0.4))
                        .frame(width: max(1, (geometry.size.width - gaps) * CGFloat(part.value / total)))
                }
            }
        }
        .frame(height: height)
        .overlay(pinLayer(total: total))
        .overlay(scrubLayer(total: total))
        .padding(.top, marker == nil ? 0 : Self.pinRoom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(parts.map { part in part.heading.map { "\($0): \(part.spoken)" } ?? part.spoken }.joined(separator: ", "))
    }

    /// The part a marked place falls in, and how far through that part it is (0 at its start, 1 at its end).
    /// A place past the end belongs to the last part.
    static func holder(of marker: Double?, in parts: [Part]) -> (part: Int, through: Double)? {
        guard let marker, !parts.isEmpty else { return nil }
        var passed = 0.0
        for (index, part) in parts.enumerated() {
            if marker <= passed + part.value || index == parts.count - 1 {
                let through = part.value > 0 ? (marker - passed) / part.value : 0.5
                return (index, min(max(through, 0), 1))
            }
            passed += part.value
        }
        return nil
    }

    /// The pin: a rule through the bar where the marked place is, and a head over it. Rimmed in the page's
    /// ground so it reads on every color.
    @ViewBuilder
    private func pinLayer(total: Double) -> some View {
        if let held = Self.holder(of: marker, in: parts) {
            GeometryReader { geometry in
                let frame = partFrames(width: geometry.size.width, total: total)[held.part]
                let along = direction == .rightToLeft ? 1 - held.through : held.through
                let x = min(max(frame.start + frame.length * CGFloat(along), 1.5), geometry.size.width - 1.5)
                ZStack {
                    Capsule()
                        .fill(Color(.systemBackground))
                        .frame(width: 5, height: height + 6)
                    Capsule()
                        .fill(Color.primary)
                        .frame(width: 3, height: height + 4)
                    Image(systemName: "arrowtriangle.down.fill")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Color.primary)
                        .offset(y: -(height / 2 + Self.pinRoom / 2 + 1))
                }
                .position(x: x, y: geometry.size.height / 2)
            }
            .environment(\.layoutDirection, .leftToRight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// A ring round the part under the finger and its words over it. The finger's strip reaches a
    /// little above and below the bar, which can be as thin as 8 points.
    private func scrubLayer(total: Double) -> some View {
        let reach: CGFloat = 8
        return GeometryReader { geometry in
            let frames = partFrames(width: geometry.size.width, total: total)
            ZStack(alignment: .topLeading) {
                let part = { (location: CGPoint) in
                    frames.indices.min { distance(location.x, frames[$0]) < distance(location.x, frames[$1]) }
                }
                DataScrubSurface(track: { location in
                    let next = location.flatMap(part)
                    DataScrubFeedback.step(from: scrubbed.map { AnyHashable($0) }, to: next.map { AnyHashable($0) })
                    scrubbed = next
                }, tap: select.map { select -> (CGPoint) -> Void in
                    { location in
                        guard let found = part(location) else { return }
                        Settings.shared.hapticFeedback()
                        select(parts[found])
                    }
                })
                if let scrubbed, frames.indices.contains(scrubbed), parts.indices.contains(scrubbed) {
                    let frame = frames[scrubbed]
                    let middle = frame.start + frame.length / 2
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(Color.primary, lineWidth: 1.5)
                        .frame(width: frame.length + 4, height: height + 4)
                        .position(x: middle, y: geometry.size.height / 2)
                    DataCalloutPlacement(x: middle, top: reach) {
                        DataCalloutView(callout: DataCallout(parts[scrubbed].heading, value: parts[scrubbed].spoken, color: parts[scrubbed].color))
                            .environment(\.layoutDirection, direction)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .padding(.vertical, -reach)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    /// Each part's span across the bar as drawn: in reading order, the first part on the right in a
    /// right-to-left language.
    private func partFrames(width: CGFloat, total: Double) -> [(start: CGFloat, length: CGFloat)] {
        let room = width - CGFloat(max(parts.count - 1, 0)) * 2
        var start: CGFloat = 0
        return parts.map { part in
            let length = max(1, room * CGFloat(part.value / total))
            defer { start += length + 2 }
            return (direction == .rightToLeft ? width - start - length : start, length)
        }
    }

    private func distance(_ x: CGFloat, _ frame: (start: CGFloat, length: CGFloat)) -> CGFloat {
        max(frame.start - x, 0, x - (frame.start + frame.length))
    }
}

// MARK: - The point under the finger

// Every chart reads out the point under a finger slid across it, as Health and Stocks do (Abu,
// 2026-12-14: "allow me to move my finger over them and it tells me the data point at that time"): a
// rule or a band marks the point, a callout over it says what it is, a light tick marks each new point,
// and it all goes when the finger lifts. A sideways slide scrubs at once and a touch held still scrubs
// in any direction; an up or down swipe stays the page's scroll.

/// What the callout says: a heading (the day, the surah) and a line for each value there, with its
/// series' colour beside it where the chart has more than one.
struct DataCallout {
    struct Line {
        var label: String? = nil
        var value: String
        var color: Color? = nil
        /// A sentence under the line: what a word means.
        var note: String? = nil
    }

    var title: String?
    var lines: [Line]
    /// The same for all the lines together.
    var note: String?

    init(_ title: String?, lines: [Line], note: String? = nil) {
        self.title = title
        self.lines = lines
        self.note = note
    }

    init(_ title: String?, value: String, color: Color? = nil) {
        self.init(title, lines: [Line(value: value, color: color)])
    }
}

/// The callout's one look on every chart: the heading small and grey, the values in full ink, on a
/// card that floats over whatever the chart draws.
struct DataCalloutView: View {
    let callout: DataCallout

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let title = callout.title {
                Text(title.localizedDigits.interfaceParagraph)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            ForEach(callout.lines.indices, id: \.self) { index in
                let line = callout.lines[index]
                HStack(spacing: 5) {
                    if let color = line.color {
                        Circle().fill(color).frame(width: 7, height: 7)
                    }
                    if let label = line.label {
                        Text(label)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 10)
                    }
                    Text(line.value.localizedDigits)
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.primary)
                }
                if let note = line.note { written(note) }
            }
            if let note = callout.note { written(note) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        // Opaque: a material let the bars under it tint the card.
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(uiColor: .tertiarySystemBackground))
                .shadow(color: .black.opacity(0.16), radius: 6, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
    }

    @ViewBuilder
    private func written(_ note: String) -> some View {
        if !note.isEmpty {
            Text(note)
                .font(.caption2)
                .lineLimit(3)
                .frame(maxWidth: 190, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .leftToRightContent()
                .padding(.bottom, 2)
        }
    }
}

/// Where the finger reading a chart is, for the callout over it (Abu, 2026-12-20: "Sometimes the popover
/// is covered by my finger so be smart about it"). Every chart reads the finger through one
/// `DataScrubSurface`, which keeps this, and every callout is placed by one `DataCalloutPlacement`, which
/// stays clear of it.
@MainActor
final class DataScrubFinger: ObservableObject {
    static let shared = DataScrubFinger()

    struct Place: Equatable {
        /// In the window, which is SwiftUI's global space.
        var point: CGPoint
        /// What a callout can be drawn on there without being cut: the card the chart is on, inside
        /// what the page shows between its bars.
        var room: CGRect
    }

    /// Nil while no finger is reading a chart.
    @Published private(set) var place: Place?

    func follow(_ recognizer: UIGestureRecognizer) {
        guard let view = recognizer.view, view.window != nil else { return }
        let next = Place(point: recognizer.location(in: nil), room: Self.room(around: view))
        if next != place { place = next }
    }

    func lift() {
        if place != nil { place = nil }
    }

    /// The window, cut down by everything round the chart that clips: a List's card, the page's scroll
    /// view short of its bars.
    private static func room(around view: UIView) -> CGRect {
        guard let window = view.window else { return .infinite }
        var room = window.bounds
        var ancestor = view.superview
        while let next = ancestor, next !== window {
            if let scroll = next as? UIScrollView {
                room = room.intersection(scroll.convert(scroll.bounds.inset(by: scroll.adjustedContentInset), to: nil))
            } else if next.clipsToBounds || next is UICollectionViewCell || next is UITableViewCell {
                room = room.intersection(next.convert(next.bounds, to: nil))
            }
            ancestor = next.superview
        }
        return room.isNull ? window.bounds : room
    }
}

/// Places a callout over what it marks, inside its container's width: centred on `x` just above `top`,
/// or, where that would rise past `ceiling`, at the ceiling beside `x` (after it where it fits, else
/// before it). A List cell clips what leaves it, so a chart gives its own top as the ceiling.
///
/// Where that place is under the finger, the callout rises over the fingertip instead, past the chart's
/// top and up to the card's where it must, and with no room there it stands beside the finger, on the
/// left first: a right hand covers what is to its right.
struct DataCalloutPlacement<Callout: View>: View {
    private let x: CGFloat
    private let top: CGFloat
    private let ceiling: CGFloat?
    private let callout: () -> Callout
    @ObservedObject private var finger = DataScrubFinger.shared

    /// `top`: the top of what the callout marks (a row, a square, the plot).
    init(x: CGFloat, top: CGFloat, ceiling: CGFloat? = nil, @ViewBuilder callout: @escaping () -> Callout) {
        self.x = x
        self.top = top
        self.ceiling = ceiling
        self.callout = callout
    }

    var body: some View {
        GeometryReader { geometry in
            let frame = geometry.frame(in: .global)
            let place = finger.place
            DataCalloutLayout(x: x, top: top, ceiling: ceiling,
                              finger: place.map { CGPoint(x: $0.point.x - frame.minX, y: $0.point.y - frame.minY) },
                              roof: place.map { $0.room.minY - frame.minY + 2 }) {
                callout()
            }
        }
    }
}

struct DataCalloutLayout: Layout {
    var x: CGFloat
    var top: CGFloat
    var ceiling: CGFloat?
    /// The finger, and the highest a callout may start, both in the container's space.
    var finger: CGPoint?
    var roof: CGFloat?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let callout = subviews.first else { return }
        let widest = max(min(bounds.width, 260), 120)
        var size = callout.sizeThatFits(.unspecified)
        if size.width > widest { size = callout.sizeThatFits(ProposedViewSize(width: widest, height: nil)) }
        let origin = Self.origin(of: size, width: bounds.width, x: x, top: top, ceiling: ceiling, finger: finger, roof: roof)
        callout.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                      anchor: .topLeading, proposal: ProposedViewSize(size))
    }

    /// How far over the point it reports a fingertip still covers the screen, and how far to each side:
    /// a fingertip is about 16 mm wide, some 90 points, and lies pointing up from the hand.
    static let fingertip: CGFloat = 44
    static let fingerSide: CGFloat = 46

    static func origin(of size: CGSize, width: CGFloat, x: CGFloat, top: CGFloat, ceiling: CGFloat?,
                       finger: CGPoint?, roof: CGFloat?) -> CGPoint {
        func inside(_ left: CGFloat) -> CGFloat { min(max(left, 0), max(width - size.width, 0)) }

        var origin = CGPoint(x: inside(x - size.width / 2), y: top - 6 - size.height)
        if let ceiling, origin.y < ceiling {
            origin = CGPoint(x: inside(x + 10 + size.width <= width ? x + 10 : x - 10 - size.width), y: ceiling + 2)
        }
        guard let finger else { return origin }

        let left = finger.x - fingerSide, right = finger.x + fingerSide
        let tip = finger.y - fingertip
        let covered = origin.x < right && origin.x + size.width > left && origin.y + size.height > tip
        guard covered else { return origin }

        // Over the fingertip, as high as the card allows.
        let roof = roof ?? ceiling ?? 0
        let raised = tip - size.height
        if raised >= roof { return CGPoint(x: inside(x - size.width / 2), y: raised) }

        // No room over it: beside it, at the top.
        let beside: CGFloat
        if left - size.width >= 0 {
            beside = left - size.width
        } else if right + size.width <= width {
            beside = right
        } else {
            beside = finger.x > width / 2 ? 0 : width - size.width
        }
        return CGPoint(x: inside(beside), y: roof)
    }
}

/// A light tick each time the finger reaches a new point, as a picker wheel gives; none when the
/// app's haptics are off.
@MainActor
enum DataScrubFeedback {
    private static let generator = UISelectionFeedbackGenerator()

    static func step(from old: AnyHashable?, to new: AnyHashable?) {
        guard let new else { return }
        if old == nil { generator.prepare() }
        guard new != old, Settings.shared.hapticOn else { return }
        generator.selectionChanged()
        generator.prepare()
    }
}

/// Where a chart reads the finger. UIKit recognizers rather than a SwiftUI drag: inside a List a drag
/// either took the page's scroll from it or, made simultaneous, scrubbed while the page moved. Here a
/// sideways pan wins at once, a touch held still wins after a moment, and any other pan on the page
/// (the scroll, a sheet's drag, the swipe back) waits for the sideways one to fail, so an up or down
/// swipe scrolls as before.
struct DataScrubSurface: UIViewRepresentable {
    /// The finger's place in this view, nil when it lifts.
    var track: (CGPoint?) -> Void
    var tap: ((CGPoint) -> Void)? = nil
    /// Where a drag that starts up or down reads the picture too: the ring of a round one, which runs that
    /// way at both its sides, so following it there used to scroll the page from under the finger (Abu,
    /// 2026-12-20: "its beautiful but moving it around is annoying"). A quick flick still scrolls.
    var turns: ((CGPoint) -> Bool)? = nil

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        let coordinator = context.coordinator

        let pan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.follow(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = coordinator
        let hold = UILongPressGestureRecognizer(target: coordinator, action: #selector(Coordinator.follow(_:)))
        hold.minimumPressDuration = 0.3
        hold.delegate = coordinator
        let tap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tapped(_:)))

        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(hold)
        view.addGestureRecognizer(tap)
        coordinator.pan = pan
        coordinator.hold = hold
        coordinator.tapRecognizer = tap
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.track = track
        context.coordinator.tap = tap
        context.coordinator.turns = turns
        context.coordinator.tapRecognizer?.isEnabled = tap != nil
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var track: ((CGPoint?) -> Void)?
        var tap: ((CGPoint) -> Void)?
        var turns: ((CGPoint) -> Bool)?
        /// Where the finger came down: by the time the pan asks to begin, it has already moved off.
        private var landed = CGPoint.zero
        weak var pan: UIPanGestureRecognizer?
        weak var hold: UILongPressGestureRecognizer?
        weak var tapRecognizer: UITapGestureRecognizer?

        @objc func follow(_ recognizer: UIGestureRecognizer) {
            switch recognizer.state {
            case .began, .changed:
                DataScrubFinger.shared.follow(recognizer)
                track?(recognizer.location(in: recognizer.view))
            default:
                DataScrubFinger.shared.lift()
                track?(nil)
            }
        }

        @objc func tapped(_ recognizer: UITapGestureRecognizer) {
            tap?(recognizer.location(in: recognizer.view))
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan, recognizer === pan else { return true }
            // By the finger's speed, not how far it has come: at this moment the pan still reports no
            // translation at all (iOS 26 and 27), and a test on that turned every sideways slide away.
            let speed = pan.velocity(in: pan.view)
            if abs(speed.x) > abs(speed.y) { return true }
            return abs(speed.y) < Self.flick && turns?(landed) == true
        }

        /// Points a second: an up or down swipe faster than this is a scroll, wherever it starts.
        static let flick: CGFloat = 350

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            landed = touch.location(in: recognizer.view)
            return true
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard other.view !== recognizer.view else { return false }
            if recognizer === pan, other is UIPanGestureRecognizer { return true }
            guard recognizer === pan || recognizer === hold else { return false }
            // The swipe back, from the edge and (iOS 26) from anywhere in the page. It waits for the
            // hold as well: a finger that rested a moment before it slid had the sideways pan give way
            // to the hold, and the page then left from under the picture it was reading.
            var responder: UIResponder? = recognizer.view
            while let next = responder {
                if let navigation = next as? UINavigationController {
                    if other === navigation.interactivePopGestureRecognizer { return true }
                    if #available(iOS 26.0, *), other === navigation.interactiveContentPopGestureRecognizer { return true }
                }
                responder = next.next
            }
            return false
        }
    }
}

/// What lies under the finger on a Swift Charts chart: where its rule stands across the plot, a dot
/// on each line there, and what the callout says.
struct DataScrubPoint {
    struct Dot {
        var y: CGFloat
        var color: Color
    }

    let id: AnyHashable
    var x: CGFloat
    var dots: [Dot] = []
    var callout: DataCallout

    init(id: some Hashable, x: CGFloat, dots: [Dot] = [], callout: DataCallout) {
        self.id = AnyHashable(id)
        self.x = x
        self.dots = dots
        self.callout = callout
    }
}

extension ChartProxy {
    /// The category whose band holds `x` across the plot, and the band's centre.
    func dataCategory(atX x: CGFloat) -> (id: String, x: CGFloat)? {
        guard let id = value(atX: x, as: String.self), let center = position(forX: id) else { return nil }
        return (id, center)
    }

    /// Of `items` on a numeric x axis, the one nearest `x` across the plot, and where it stands.
    func dataNearest<Item>(_ items: [Item], toX x: CGFloat, at place: (Item) -> Double) -> (item: Item, x: CGFloat)? {
        guard let value = value(atX: x, as: Double.self),
              let item = items.min(by: { abs(place($0) - value) < abs(place($1) - value) }),
              let position = position(forX: place(item)) else { return nil }
        return (item, position)
    }

    /// Of `items` on a date axis, the one nearest `x` across the plot, and where it stands. A bar a day
    /// or a month long gives its middle, not the midnight it starts at.
    func dataNearest<Item>(_ items: [Item], toX x: CGFloat, at place: (Item) -> Date) -> (item: Item, x: CGFloat)? {
        guard let value = value(atX: x, as: Date.self),
              let item = items.min(by: { abs(place($0).timeIntervalSince(value)) < abs(place($1).timeIntervalSince(value)) }),
              let position = position(forX: place(item)) else { return nil }
        return (item, position)
    }
}

extension View {
    /// A finger on a Swift Charts chart reads out the point under it: a rule through it, a dot on each
    /// line there, and the callout at the plot's top beside the rule. `point` gets the finger's place
    /// in the plot area and answers what lies there; `tap`, when given, is a plain tap on a point.
    func dataChartScrub(tap: ((DataScrubPoint) -> Void)? = nil,
                        point: @escaping (ChartProxy, CGPoint) -> DataScrubPoint?) -> some View {
        chartOverlay { proxy in
            DataChartScrubOverlay(proxy: proxy, tap: tap, point: point)
        }
    }

    /// A finger over a run of equal slots along `axis` (a row chart's rows, a column chart's columns)
    /// reads out the slot under it: a faint band behind the slot and its callout over it. `callout`
    /// takes the slot's index in reading order; nil leaves that slot unmarked. `tap`, when given, is a
    /// plain tap on a slot.
    func dataSlotScrub(_ axis: Axis, count: Int, spacing: CGFloat = 0, tap: ((Int) -> Void)? = nil,
                       callout: @escaping (Int) -> DataCallout?) -> some View {
        modifier(DataSlotScrub(axis: axis, count: count, spacing: spacing, tap: tap, callout: callout))
    }
}

/// The rule's ink: the grid's hairline grey, a step darker.
private let dataScrubRule = Color.primary.opacity(0.35)

/// Drawn left to right whatever the reading direction: Swift Charts gives its places in the view's
/// own coordinates, the bars of a right-to-left chart already mirrored, and so does the finger.
private struct DataChartScrubOverlay: View {
    let proxy: ChartProxy
    let tap: ((DataScrubPoint) -> Void)?
    let point: (ChartProxy, CGPoint) -> DataScrubPoint?

    @Environment(\.layoutDirection) private var direction
    @State private var shown: DataScrubPoint?

    var body: some View {
        GeometryReader { geometry in
            let plot = geometry[proxy.plotAreaFrame]
            ZStack(alignment: .topLeading) {
                DataScrubSurface(
                    track: { location in
                        let found = location.flatMap { find($0, plot: plot) }
                        DataScrubFeedback.step(from: shown?.id, to: found?.id)
                        shown = found
                    },
                    tap: tap.map { tap -> (CGPoint) -> Void in
                        { location in
                            if let found = find(location, plot: plot) { tap(found) }
                        }
                    }
                )
                if let shown {
                    marks(shown, plot: plot)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func find(_ location: CGPoint, plot: CGRect) -> DataScrubPoint? {
        guard plot.width > 0, plot.height > 0 else { return nil }
        return point(proxy, CGPoint(x: min(max(location.x - plot.minX, 0), plot.width),
                                    y: min(max(location.y - plot.minY, 0), plot.height)))
    }

    private func marks(_ point: DataScrubPoint, plot: CGRect) -> some View {
        let x = plot.minX + point.x
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(dataScrubRule)
                .frame(width: 1, height: plot.height)
                .position(x: x, y: plot.midY)
            ForEach(point.dots.indices, id: \.self) { index in
                Circle()
                    .fill(point.dots[index].color)
                    .frame(width: 8, height: 8)
                    .background(Circle().fill(.background).padding(-2))
                    .position(x: x, y: plot.minY + point.dots[index].y)
            }
            DataCalloutPlacement(x: x, top: plot.minY, ceiling: plot.minY) {
                DataCalloutView(callout: point.callout)
                    .environment(\.layoutDirection, direction)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct DataSlotScrub: ViewModifier {
    let axis: Axis
    let count: Int
    let spacing: CGFloat
    let tap: ((Int) -> Void)?
    let callout: (Int) -> DataCallout?

    @Environment(\.layoutDirection) private var direction
    /// The slot under the finger as laid out on screen, and the finger's place.
    @State private var shown: (slot: Int, finger: CGPoint)?

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { geometry in
                    if let shown {
                        let band = span(shown.slot, in: geometry.size)
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.primary.opacity(0.07))
                            .frame(width: axis == .horizontal ? band.length + 4 : geometry.size.width + 8,
                                   height: axis == .horizontal ? geometry.size.height + 8 : band.length)
                            .position(x: axis == .horizontal ? band.start + band.length / 2 : geometry.size.width / 2,
                                      y: axis == .horizontal ? geometry.size.height / 2 : band.start + band.length / 2)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
            )
            .overlay(
                GeometryReader { geometry in
                    ZStack(alignment: .topLeading) {
                        DataScrubSurface(track: { location in
                            let next = location.flatMap { location -> (slot: Int, finger: CGPoint)? in
                                let found = slot(at: location, in: geometry.size)
                                return callout(index(found)) == nil ? nil : (found, location)
                            }
                            DataScrubFeedback.step(from: shown.map { AnyHashable($0.slot) },
                                                   to: next.map { AnyHashable($0.slot) })
                            shown = next
                        }, tap: count == 0 ? nil : tap.map { tap -> (CGPoint) -> Void in
                            { location in tap(index(slot(at: location, in: geometry.size))) }
                        })
                        if let shown, let said = callout(index(shown.slot)) {
                            let band = span(shown.slot, in: geometry.size)
                            // Columns: at the top, beside the column, as on a Swift Charts chart.
                            // Rows: over the row, or beside the finger where the first rows leave no room.
                            DataCalloutPlacement(x: axis == .horizontal ? band.start + band.length / 2 : shown.finger.x,
                                                 top: axis == .horizontal ? 0 : band.start, ceiling: 0) {
                                DataCalloutView(callout: said)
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

    /// One slot and the gap after it, along the axis.
    private func step(in size: CGSize) -> CGFloat {
        ((axis == .horizontal ? size.width : size.height) + spacing) / CGFloat(max(count, 1))
    }

    private func slot(at location: CGPoint, in size: CGSize) -> Int {
        let along = axis == .horizontal ? location.x : location.y
        return min(max(Int((along + spacing / 2) / step(in: size)), 0), max(count - 1, 0))
    }

    private func span(_ slot: Int, in size: CGSize) -> (start: CGFloat, length: CGFloat) {
        let step = step(in: size)
        return (CGFloat(slot) * step, max(step - spacing, 1))
    }

    /// A row of columns runs right to left in Arabic and Urdu; rows run down in every language.
    private func index(_ slot: Int) -> Int {
        axis == .horizontal && direction == .rightToLeft ? count - 1 - slot : slot
    }
}

#endif
