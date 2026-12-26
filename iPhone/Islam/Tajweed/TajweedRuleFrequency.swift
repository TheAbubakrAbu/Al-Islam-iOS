import SwiftUI

// How often each tajweed rule comes (Tajweed Foundations' QUICK REFERENCE, iPhone): every colored
// stretch the reader paints on the Hafs text, counted by rule. The pair of Quran Words (Abu,
// 2026-11-16: "do something about this in tajweed and arabic"): a few words carry most of the Quran,
// and a few rules carry most of its tajweed. Counted by Scripts/build_quran_vocabulary.py from the
// engine's Hafs annotations, into QuranVocabulary.json.xz.

/// How many times each rule comes in the Quran, and in how many ayahs, for Hafs: the one figure the Rule
/// Wheel, the course and this page all print (Abu, 2026-12-22; iqlab was 562 on the wheel, 565 in the
/// course, which counted words in another copy of the text, and 1,058 here, which counts colors). The rules
/// of the noon, the meem and the laam are `RuleWheelBook`'s; the rest are the letters the reader colors, by
/// the course's own codes. `StatsAgreementTests` counts them again from the text.
enum TajweedRuleTimes {
    static let byRule: [String: (times: Int, ayahs: Int)] = [
        "iqlab": (562, 506), "idgham_ghunnah": (3_933, 2_510), "idgham_no_ghunnah": (1_035, 905), "ikhfa": (5_300, 2_993),
        "idgham_shafawi": (832, 718), "ikhfa_shafawi": (496, 453), "lam_shamsiyyah": (2_671, 1_956),
        "ghunnah": (7_258, 3_849), "qalqalah": (3_834, 2_641), "ra_tafkheem": (9_621, 4_515),
        // The full letters and the small ones the mushaf adds above the line.
        "madd_tabii": (38_813, 6_009),
        "madd_muttasil": (1_949, 1_483), "madd_munfasil": (3_220, 2_149), "madd_arid": (4_545, 4_545), "madd_lazim": (134, 128),
    ]

    private static func times(_ rule: String) -> String { (byRule[rule]?.times ?? 0).formatted() }

    /// What a color's stretches are, where it colors more than one rule or a rule wears more than one color.
    static func whatItColors(_ category: TajweedLegendCategory) -> String? {
        switch category {
        case .iqlaab:
            return String(localized: "\(times("iqlab")) nūns turned into a mīm, and \(times("ikhfa_shafawi")) mīms hidden before a bāʾ, in the same color.")
        case .idghamGhunnah:
            return String(localized: "A mīm into a mīm. A nūn merges with a ghunnah \(times("idgham_ghunnah")) times, and there the color is on the letter it merges into.")
        case .idghamBilaGhunnah:
            return String(localized: "\(times("idgham_no_ghunnah")) of them merge with no ghunnah. The others merge with one, which is colored on the next letter.")
        case .generalGhunnah:
            return String(localized: "\(times("ghunnah")) are a nūn or a mīm with a shaddah. The others are the wāw or yāʾ a nūn merges into.")
        case .ikhfaaLight:
            return String(localized: "With the heavy ones, a nūn is hidden \(times("ikhfa")) times.")
        case .lamShamsiyah:
            return String(localized: "The lām of al- is silent \(times("lam_shamsiyyah")) times. In al-layl, the night, one lām is written for the two, so there is none to color.")
        default:
            return nil
        }
    }
}

struct TajweedRuleFrequencyView: View {
    @Environment(\.appearance) private var appearance

    @State private var vocabulary: QuranVocabulary? = QuranVocabularyStore.shared.ifLoaded

    var body: some View {
        List {
            Group {
                if let vocabulary, !vocabulary.tajweed.isEmpty {
                    heroSection(vocabulary)
                    rulesSection(vocabulary)
                    wordsSection
                } else {
                    Section {
                        LoadingStateView(message: nil, symbol: "chart.bar", size: .page)
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar()
        .navigationTitle("How Often Each Rule Comes")
        .navigationBarTitleDisplayMode(.inline)
        .openScreen(.tajweedRuleFrequency)
        .task {
            if vocabulary == nil { vocabulary = await QuranVocabularyStore.shared.loaded() }
        }
    }

    /// How many of the most common rules it takes to make up most of the marks.
    private func topShare(_ vocabulary: QuranVocabulary, count: Int) -> Double {
        vocabulary.tajweed.prefix(count).reduce(0) { $0 + vocabulary.share(of: $1) }
    }

    private func heroSection(_ vocabulary: QuranVocabulary) -> some View {
        let top = topShare(vocabulary, count: 5)
        return ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "TAJWEED STATS"),
            systemImage: "chart.bar.fill",
            headline: String(localized: "Five rules are \(QuranWordsFormat.percent(top)) of all the tajweed colors"),
            message: String(localized: "The reader colors \(vocabulary.totals.tajweedMarks.formatted()) stretches of letters across the Quran in Hafs. Most of them are a handful of rules you meet on every line, so learning those first pays back on every page you recite."),
            stats: [
                ResourceHeroStat("\(vocabulary.tajweed.count)", String(localized: "rules colored")),
                ResourceHeroStat(vocabulary.totals.tajweedMarks.formatted(), String(localized: "colored stretches")),
                ResourceHeroStat(QuranWordsFormat.percent(top), String(localized: "from the top five")),
            ]
        ).folding(.message))
    }

    private func rulesSection(_ vocabulary: QuranVocabulary) -> some View {
        let largest = vocabulary.tajweed.map { vocabulary.share(of: $0) }.max() ?? 100
        let top = Array(vocabulary.tajweed.prefix(5))
        let rest = vocabulary.tajweed.dropFirst(5)
        return Section {
            // The whole at a glance (Abu, 2026-12-06: "diagrams and histograms ... all over"): the five
            // largest rules in their reader colors, the rest together in gray, then the rows that
            // carry each one's color and figure.
            DataChartBlock(title: String(localized: "Every colored stretch, by rule"),
                           note: String(localized: "The five largest in their colors; the other \(rest.count) rules together in gray.")) {
                DataSplitBar(parts: top.map { rule in
                    DataSplitBar.Part(id: rule.id, value: Double(rule.count), color: rule.category.color,
                                      spoken: "\(rule.category.englishTitle) \(QuranWordsFormat.percent(vocabulary.share(of: rule)))")
                } + [DataSplitBar.Part(id: "rest", value: Double(rest.reduce(0) { $0 + $1.count }), color: Color.secondary.opacity(0.35),
                                       spoken: String(localized: "the other \(rest.count) rules \(QuranWordsFormat.percent(rest.reduce(0) { $0 + vocabulary.share(of: $1) }))"))],
                             height: 18)
            }

            ForEach(Array(vocabulary.tajweed.enumerated()), id: \.element.id) { index, rule in
                NavigationLink(destination: LazyDestination { Self.topic(for: rule.category).destination }) {
                    TajweedRuleFrequencyRow(rank: index + 1, rule: rule, share: vocabulary.share(of: rule), largest: largest)
                }
            }
        } header: {
            Text("BY RULE")
        } footer: {
            Text("Counted from the colors this app paints on the Hafs text. One mark is one colored stretch: a lengthened letter, a heavy letter, a merged noon. Tap a rule for its page in Tajweed Foundations.")
        }
    }

    private var wordsSection: some View {
        Section(header: Text("THE SAME IN WORDS")) {
            OpenScreenLink(screen: .quranWords) {
                QuranWordsView()
            } label: {
                TajweedLinkLabel(systemImage: "character.book.closed.fill", title: String(localized: "Quran Words"),
                                 caption: String(localized: "The 500 most common words make up four in five of the words you recite"))
            }
        }
    }

    /// The Foundations page that teaches a color's rule.
    static func topic(for category: TajweedLegendCategory) -> TajweedTopic {
        switch category {
        case .lamShamsiyah: return .shamsQamar
        case .droppedLetter: return .mushafHints
        case .hamzatWaslSilent: return .hamzatulWasl
        case .idghamBilaGhunnah, .idghamGhunnah, .generalGhunnah, .ikhfaaLight, .ikhfaaHeavy, .iqlaab: return .noonSakinah
        case .qalqalah: return .qalqalah
        case .tafkhim: return .heavyLight
        case .maddNatural, .maddNaturalMiniature, .maddSukoon, .maddSeparated, .maddConnected, .maddNecessary: return .madd
        }
    }
}

/// One rule: its color, its name in English and Arabic, its share as a bar and a figure.
private struct TajweedRuleFrequencyRow: View {
    @Environment(\.appearance) private var appearance

    let rank: Int
    let rule: QuranVocabulary.RuleCount
    let share: Double
    let largest: Double

    var body: some View {
        let color = rule.category.color
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
                    .accessibilityHidden(true)
                Text(rule.category.englishTitle)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text(QuranWordsFormat.percent(share))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundColor(color)
            }
            ProgressView(value: share, total: max(largest, 0.1))
                .tint(color)
            HStack {
                Text(rule.category.arabicTitle)
                    .arabicName(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text("\(rule.count.formatted()) marks")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            if let colors = TajweedRuleTimes.whatItColors(rule.category) {
                Text(colors)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
