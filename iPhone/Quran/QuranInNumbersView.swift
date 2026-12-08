#if os(iOS)
import SwiftUI
import Charts

// The Quran in Numbers (Abu, 2026-12-06, after the hadith, qiraat and word charts: "add diagrams and
// whatnot to other places too everywhere"): the 114 surahs as charts, from About the Quran. Every
// figure comes from the surah table the reader itself uses (`QuranData`: each surah's ayahs, words,
// Makki or Madani, place in the order of revelation) and the page lengths its surah rows print
// (`SurahPageLength`, the 604-page mushaf in twelfths), so a chart here and a row there never disagree.

struct QuranNumbers {
    struct SurahLine: Identifiable {
        let id: Int
        let name: String
        let makki: Bool
        let ayahs: Int
        let words: Int
        /// In pages of the 604-page mushaf.
        let pages: Double
        let revealed: Int?
    }

    var surahs: [SurahLine] = []

    var makki: [SurahLine] { surahs.filter(\.makki) }
    var madani: [SurahLine] { surahs.filter { !$0.makki } }

    static func make(_ quran: [Surah]) -> QuranNumbers {
        QuranNumbers(surahs: quran.map { surah in
            SurahLine(id: surah.id, name: surah.displayName, makki: surah.type == "makkan",
                      ayahs: surah.numberOfAyahs, words: surah.wordCount,
                      pages: Double(SurahPageLength.twelfths(surahID: surah.id) ?? 0) / 12,
                      revealed: surah.revelationOrder)
        })
    }
}

struct QuranInNumbersView: View {
    @Environment(\.appearance) private var appearance
    @State private var numbers: QuranNumbers?

    private let makkiName = String(localized: "Makki")
    private let madaniName = String(localized: "Madani")

    var body: some View {
        List {
            ResourceHeroSection(ResourceHero(
                eyebrow: String(localized: "THE QURAN IN NUMBERS"),
                systemImage: "chart.bar.xaxis",
                headline: String(localized: "114 surahs at a glance"),
                message: String(localized: "How long each surah is, where it stands in the order of revelation, and how the Makki surahs, revealed before the Hijrah, differ from the Madani ones revealed after it. Every figure is counted from the surah list the reader uses.")
            ).folding(.message))

            if let numbers, !numbers.surahs.isEmpty {
                lengthSection(numbers)
                orderSection(numbers)
                splitSection(numbers)
                longestSection(numbers)
            }
        }
        .applyConditionalListStyle()
        .themedListRowBackground()
        .navigationTitle("The Quran in Numbers")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard numbers == nil else { return }
            QuranData.shared.ensureLoading()
            await QuranData.shared.waitUntilCoreLoaded()
            numbers = QuranNumbers.make(QuranData.shared.quran)
        }
    }

    /// Makki in the accent, Madani in grey, on every chart of the page (a paler step of the accent was
    /// lost on the dark ground).
    private var placeScale: (domain: [String], range: [Color]) {
        ([makkiName, madaniName], [appearance.accent, Color.primary.opacity(0.45)])
    }

    private func place(_ surah: QuranNumbers.SurahLine) -> String { surah.makki ? makkiName : madaniName }

    // MARK: Lengths

    private func lengthSection(_ numbers: QuranNumbers) -> some View {
        let longest = numbers.surahs.max { $0.pages < $1.pages }
        let firstEighteen = numbers.surahs.prefix(while: { $0.id <= 18 }).reduce(0) { $0 + $1.pages }
        let total = numbers.surahs.reduce(0) { $0 + $1.pages }
        // The run of surahs at the end that each take a page or less.
        let shortRun = numbers.surahs.reversed().prefix(while: { $0.pages <= 1 }).count
        let scale = placeScale
        return Section {
            DataChartBlock(title: String(localized: "Pages in each surah, in the mushaf's order"),
                           note: String(localized: "\(longest?.name ?? "") alone fills \(Self.pages(longest?.pages ?? 0)) pages. The surahs run roughly from the longest to the shortest: the first 18 fill \(Int(firstEighteen.rounded())) of the mushaf's \(Int(total.rounded())) pages, and the last \(shortRun) take a page or less each.")) {
                Chart(numbers.surahs) { surah in
                    BarMark(x: .value("Surah", surah.id), y: .value("Pages", surah.pages), width: .fixed(2))
                        .foregroundStyle(by: .value("Revealed", place(surah)))
                        .accessibilityLabel(String(localized: "Surah \(surah.id), \(surah.name)"))
                        .accessibilityValue(String(localized: "\(Self.pages(surah.pages)) pages, \(place(surah))"))
                }
                .chartForegroundStyleScale(domain: scale.domain, range: scale.range)
                .chartLegend(position: .top, alignment: .leading, spacing: 8)
                .chartXScale(domain: 0...115)
                .chartXAxis {
                    AxisMarks(values: [1, 20, 40, 60, 80, 100, 114]) { value in
                        AxisValueLabel(anchor: .top) {
                            if let number = value.as(Int.self) { Text("\(number)") }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        AxisValueLabel(anchor: .trailing)
                    }
                }
                .chartXAxisLabel(String(localized: "Surah"), position: .bottom, alignment: .center)
                .frame(height: 190)
            }
        } header: {
            Text("LENGTHS")
        }
    }

    // MARK: Order

    private func orderSection(_ numbers: QuranNumbers) -> some View {
        let scale = placeScale
        let placed = numbers.surahs.filter { $0.revealed != nil }
        let first = placed.first { $0.revealed == 1 }
        return Section {
            DataChartBlock(title: String(localized: "Order in the mushaf against order of revelation"),
                           note: String(localized: "Each dot is a surah: across, its place in the mushaf; up, its place in the order of revelation. The mushaf's order is not the order it came down in: the first revelation, \(first?.name ?? "") (\(first?.id ?? 0)), stands near the end, and the long Madani surahs, revealed later, stand near the front. The order of revelation is the list the standard Egyptian mushaf of 1924 printed; it is the scholars' reconstruction, and they differ over some surahs.")) {
                Chart(placed) { surah in
                    PointMark(x: .value("In the mushaf", surah.id), y: .value("Revealed", surah.revealed ?? 0))
                        .foregroundStyle(by: .value("Revealed", place(surah)))
                        .symbolSize(22)
                        .accessibilityLabel(String(localized: "Surah \(surah.id), \(surah.name)"))
                        .accessibilityValue(String(localized: "Revealed \(surah.revealed ?? 0) of 114, \(place(surah))"))
                }
                .chartForegroundStyleScale(domain: scale.domain, range: scale.range)
                .chartLegend(position: .top, alignment: .leading, spacing: 8)
                .chartXScale(domain: 0...115)
                .chartYScale(domain: 0...115)
                .chartXAxis {
                    AxisMarks(values: [1, 20, 40, 60, 80, 100, 114]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        AxisValueLabel(anchor: .top) {
                            if let number = value.as(Int.self) { Text("\(number)") }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: [1, 20, 40, 60, 80, 100, 114]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        AxisValueLabel(anchor: .trailing) {
                            if let number = value.as(Int.self) { Text("\(number)") }
                        }
                    }
                }
                .chartXAxisLabel(String(localized: "Place in the mushaf"), position: .bottom, alignment: .center)
                .chartYAxisLabel(String(localized: "Order of revelation"), position: .leading, alignment: .center)
                .frame(height: 260)
            }
        } header: {
            Text("ORDER")
        }
    }

    // MARK: Makki and Madani

    private func splitSection(_ numbers: QuranNumbers) -> some View {
        let makki = numbers.makki, madani = numbers.madani
        let rows: [(name: String, makki: Double, madani: Double)] = [
            (String(localized: "Surahs"), Double(makki.count), Double(madani.count)),
            (String(localized: "Ayahs"), Double(makki.reduce(0) { $0 + $1.ayahs }), Double(madani.reduce(0) { $0 + $1.ayahs })),
            (String(localized: "Words"), Double(makki.reduce(0) { $0 + $1.words }), Double(madani.reduce(0) { $0 + $1.words })),
            (String(localized: "Pages"), makki.reduce(0) { $0 + $1.pages }, madani.reduce(0) { $0 + $1.pages }),
        ]
        let makkiAyahs = max(makki.reduce(0) { $0 + $1.ayahs }, 1)
        let madaniAyahs = max(madani.reduce(0) { $0 + $1.ayahs }, 1)
        let makkiWords = Double(makki.reduce(0) { $0 + $1.words }) / Double(makkiAyahs)
        let madaniWords = Double(madani.reduce(0) { $0 + $1.words }) / Double(madaniAyahs)
        let scale = placeScale
        return Section {
            DataChartBlock(title: String(localized: "Makki and Madani, as shares of the whole"),
                           note: String(localized: "\(makki.count) surahs are Makki and \(madani.count) Madani, but the Madani surahs are the long ones, so they hold far more of the pages than of the surahs. A Madani ayah is longer too: \(madaniWords.formatted(.number.precision(.fractionLength(1)))) words on average against \(makkiWords.formatted(.number.precision(.fractionLength(1)))) in a Makki one. Each surah is counted whole, as the mushaf heads it, though a few Makki surahs hold Madani ayahs, and the scholars differ over a handful of surahs.")) {
                VStack(alignment: .leading, spacing: 8) {
                    legend(scale)
                    ForEach(rows, id: \.name) { row in
                        let whole = max(row.makki + row.madani, 1)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(row.name)
                                    .font(.caption.weight(.semibold))
                                Spacer()
                                Text("\(Int(row.makki.rounded()).formatted()) · \(Int(row.madani.rounded()).formatted())")
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            DataSplitBar(parts: [
                                DataSplitBar.Part(id: "makki", value: row.makki, color: scale.range[0],
                                                  spoken: "\(makkiName) \(DataChartFormat.percent(row.makki / whole * 100, digits: 0))"),
                                DataSplitBar.Part(id: "madani", value: row.madani, color: scale.range[1],
                                                  spoken: "\(madaniName) \(DataChartFormat.percent(row.madani / whole * 100, digits: 0))"),
                            ], height: 16)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        } header: {
            Text("MAKKI AND MADANI")
        }
    }

    private func legend(_ scale: (domain: [String], range: [Color])) -> some View {
        HStack(spacing: 14) {
            ForEach(Array(scale.domain.enumerated()), id: \.offset) { index, name in
                HStack(spacing: 5) {
                    Circle().fill(scale.range[index]).frame(width: 8, height: 8)
                    Text(name).font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Longest

    private func longestSection(_ numbers: QuranNumbers) -> some View {
        let longest = numbers.surahs.sorted { ($0.ayahs, -$0.id) > ($1.ayahs, -$1.id) }.prefix(10)
        return Section {
            DataChartBlock(title: String(localized: "The ten surahs with the most ayahs"),
                           note: String(localized: "Counted in ayahs, not pages: ash-Shu‘ara has more ayahs than al-A‘raf but its ayahs are short, so it fills fewer pages.")) {
                DataRowChart(bars: longest.map { surah in
                    DataBar(id: "\(surah.id)", label: "\(surah.id). \(surah.name)", value: Double(surah.ayahs),
                            spoken: String(localized: "\(surah.ayahs) ayahs"))
                }, emphasized: 1)
            }
        } header: {
            Text("MOST AYAHS")
        }
    }

    /// 48.25 -> "48¼", from the twelfths the surah rows print.
    static func pages(_ pages: Double) -> String {
        SurahPageLength.amount(twelfths: Int((pages * 12).rounded()))
    }
}

#endif
