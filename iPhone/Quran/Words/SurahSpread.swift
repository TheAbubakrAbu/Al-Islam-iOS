#if os(iOS)
import SwiftUI

/// Where a root, a word or a theme falls across the Quran: the 114 surahs as columns, over the list of its
/// ayahs (Abu, 2026-12-22). A finger slid along it reads each surah; a tap goes to that surah's first ayah in
/// the list, which for a root in nine hundred ayahs was a long way down.
struct SurahSpread: View {
    /// How many times in each surah, by the surah's number.
    let counts: [Int: Int]
    /// "36 times", "4 ayahs": what the count is of.
    let unit: (Int) -> String
    let go: (Int) -> Void

    @Environment(\.appearance) private var appearance

    /// Under three surahs the list says it all in its first screen.
    static func isWorthDrawing(_ counts: [Int: Int]) -> Bool { counts.count >= 3 && counts.values.reduce(0, +) >= 6 }

    var body: some View {
        let most = counts.max { ($0.value, -$0.key) < ($1.value, -$1.key) }
        DataChartBlock(title: String(localized: "Across the Quran"),
                       note: most.map { String(localized: "In \(counts.count) of the 114 surahs, most in \(Self.name($0.key)): \(unit($0.value)). Tap a column to go to that surah.") }) {
            SurahColumns(values: (1...114).map { Double(counts[$0] ?? 0) }, color: appearance.accent, height: 84,
                         label: String(localized: "Across the Quran"), tap: { index in
                if let nearest = counts.keys.min(by: { (abs($0 - index - 1), $0) < (abs($1 - index - 1), $1) }) { go(nearest) }
            }) { index in
                let count = counts[index + 1] ?? 0
                return DataCallout("\(index + 1). \(Self.name(index + 1))", value: count == 0 ? String(localized: "None") : unit(count))
            }
            .accessibilityValue(most.map { Text(verbatim: "\(Self.name($0.key)), \(unit($0.value))") } ?? Text(verbatim: ""))
        }
    }

    private static func name(_ surah: Int) -> String {
        Surah.displayName(id: surah, stored: QuranData.shared.surah(surah)?.nameTransliteration ?? "\(surah)")
    }
}
#endif
