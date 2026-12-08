import SwiftUI

#if os(iOS)
import Charts

// The charts on the app's data pages (Abu, 2026-12-06: "would be nice to have diagrams and histograms
// for all stuff related to that could be fire to see data better. Not just in hadith but also qiraat
// and analysis of that and the words of the quran resource and just all over"): the chain lengths and
// the Hadith in Numbers page, the Qiraat Textual Comparison, Quran Words, and the tajweed rule counts.
//
// One look for all of them. One series takes the accent alone; a chosen bar keeps full ink while the
// rest fade; the grid is a hairline; a number is printed only where it is needed: on the chosen bar,
// on a bar too short to read, at the end of a ranked bar. Every mark carries its value for VoiceOver,
// and each page keeps its figures in text too, so no number lives only in a chart.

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
        let whole = Int(value.rounded())
        return whole >= 10_000 ? whole.formatted(.number.notation(.compactName)) : whole.formatted()
    }

    static func percent(_ value: Double, digits: Int = 1) -> String {
        (value / 100).formatted(.percent.precision(.fractionLength(digits)))
    }
}

/// A chart with its title above and its note below, the shape every chart row takes.
struct DataChartBlock<Chart: View>: View {
    let title: String
    var note: String? = nil
    @ViewBuilder let chart: Chart

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            chart
            if let note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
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
            .chartOverlay { proxy in
                if let select {
                    GeometryReader { geometry in
                        Rectangle()
                            .fill(.clear)
                            .contentShape(Rectangle())
                            .onTapGesture { location in
                                let x = location.x - geometry[proxy.plotAreaFrame].origin.x
                                guard let id: String = proxy.value(atX: x),
                                      let bar = bars.first(where: { $0.id == id }) else { return }
                                select(bar)
                            }
                    }
                }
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
/// widest up to `limit`, a longer name cut short with an ellipsis.
private struct DataRowLabel: View {
    let text: String
    let font: Font
    let width: CGFloat

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(Color.primary)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(width: width, alignment: .leading)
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
/// AxisValueLabel's anchor property", Quran in Numbers, 2026-12-06). A row of a name, a bar and a figure
/// needs no axis.
struct DataRowChart: View {
    @Environment(\.appearance) private var appearance

    let bars: [DataBar]
    var rowHeight: CGFloat = 26
    var labelFont: Font = .caption
    /// A ranked bar has room for the whole number: "10,231", never "10K" beside "6,689".
    var figure: (DataBar) -> String = { Int($0.value.rounded()).formatted() }
    /// Bars beyond the first `emphasized` fade: the point is the first few.
    var emphasized: Int? = nil
    /// The widest the name column grows.
    var labelLimit: CGFloat = 170

    @State private var labelWidth: CGFloat = 60

    var body: some View {
        let top = max(bars.map(\.value).max() ?? 1, 1)
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                let ink = emphasized.map { index < $0 } ?? true ? accent : accent.opacity(0.35)
                HStack(spacing: 8) {
                    DataRowLabel(text: bar.label, font: labelFont, width: min(labelWidth, labelLimit))
                    DataBarTrack(share: bar.value / top, figure: figure(bar)) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(ink)
                    }
                }
                .frame(height: rowHeight)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(bar.label)
                .accessibilityValue(bar.spoken)
            }
        }
        .onPreferenceChange(DataLabelWidthKey.self) { labelWidth = max($0, 20) }
    }
}

/// The rest of a row after its name: the bar, as long as its share of the longest, and its figure
/// just past its end. The longest bar leaves room for its own figure.
private struct DataBarTrack<Bar: View>: View {
    let share: Double
    let figure: String?
    @ViewBuilder let bar: Bar

    var body: some View {
        GeometryReader { geometry in
            let room: CGFloat = figure == nil ? 0 : 50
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
    var figure: (DataBar) -> String = { Int($0.value.rounded()).formatted() }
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
    var spoken: (DataDayColumn) -> String = { Int($0.value.rounded()).formatted() }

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

    @State private var labelWidth: CGFloat = 60

    var body: some View {
        let accent = appearance.accent
        let top = max(rows.map { $0.parts.reduce(0, +) }.max() ?? 1, 1)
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
                        DataBarTrack(share: total / top, figure: figure?(row)) {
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
                }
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
    }

    let parts: [Part]
    var height: CGFloat = 14

    var body: some View {
        let total = max(parts.reduce(0) { $0 + $1.value }, 1)
        GeometryReader { geometry in
            let gaps = CGFloat(max(parts.count - 1, 0)) * 2
            HStack(spacing: 2) {
                ForEach(parts) { part in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(part.color)
                        .frame(width: max(1, (geometry.size.width - gaps) * CGFloat(part.value / total)))
                }
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(parts.map(\.spoken).joined(separator: ", "))
    }
}

#endif
