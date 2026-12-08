import SwiftUI

#if os(iOS)

// Hadith in Numbers (Abu, 2026-12-06, after the Shortest Chains page grew a length for every chain:
// "would be nice to have diagrams and histograms for all stuff related to that could be fire to see
// data better"): the shelf's chains, kinds and narrators as charts, one section each, reached from the
// Narrators & Chains page. Nothing is counted here that the app does not already count for its other
// pages (HadithKindCounts, the trees pack's most-chains list, the narrators pack's profiles), so a
// chart here and the page behind it always agree.

/// Everything the page draws, counted once off the main thread.
struct HadithNumbers {
    struct BookLength {
        let slug: String
        let title: String
        /// The compiler's year of death (AH), from the catalog's era line; nil where it gives none.
        let died: Int?
        let mean: Double
        let count: Int
    }

    var lengths: [(length: Int, count: Int)] = []
    var bookLengths: [BookLength] = []
    var narrowness: [(name: HadithNarrowness, count: Int)] = []
    var attribution: [(kind: HadithAttribution, count: Int)] = []
    var unplaced = 0
    /// The hadiths with the most chains (three or more), by how many chains: "3" ... "9", "10–19", "20+".
    var chains: [(label: String, count: Int)] = []
    /// The most chains any one hadith came down by.
    var mostChains = 0
    var generations: [(generation: Int, count: Int)] = []
    var unplacedNarrators = 0
    var topNarrators: [(id: Int, name: String, narrations: Int)] = []

    static func make() -> HadithNumbers {
        var numbers = HadithNumbers()
        let counts = HadithKindCounts.shelf()
        numbers.lengths = counts.lengths
        numbers.bookLengths = HadithCatalogBook.all.compactMap { book in
            var count = 0, sum = 0
            for (length, books) in counts.lengthRows {
                let rows = books[book.slug]?.count ?? 0
                count += rows
                sum += rows * length
            }
            guard count > 0 else { return nil }
            return BookLength(slug: book.slug, title: book.displayTitle, died: died(book.era),
                              mean: Double(sum) / Double(count), count: count)
        }
        numbers.narrowness = HadithNarrowness.allCases.map { ($0, counts.narrowness[$0] ?? 0) }
        numbers.attribution = HadithAttribution.allCases.map { ($0, counts.attribution[$0] ?? 0) }
        numbers.unplaced = counts.unplaced

        let store = HadithIsnadTreeStore.shared
        var bins: [String: Int] = [:]
        for row in store.mostChains() {
            guard let chains = store.summary(slug: row.slug, idInBook: row.idInBook)?.chains, chains >= 3 else { continue }
            bins[chainBin(chains), default: 0] += 1
            numbers.mostChains = max(numbers.mostChains, chains)
        }
        numbers.chains = chainBins.map { ($0, bins[$0] ?? 0) }

        let profiles = HadithNarratorStore.shared.allProfiles()
        var byGeneration: [Int: Int] = [:]
        for profile in profiles { byGeneration[profile.generation, default: 0] += 1 }
        numbers.unplacedNarrators = byGeneration[0] ?? 0
        numbers.generations = byGeneration.keys.filter { $0 > 0 }.sorted().map { ($0, byGeneration[$0] ?? 0) }
        numbers.topNarrators = profiles.sorted { $0.narrations > $1.narrations }.prefix(10)
            .map { ($0.id, $0.english.isEmpty ? $0.name : $0.english, $0.narrations) }
        return numbers
    }

    static let chainBins = ["3", "4", "5", "6", "7", "8", "9", "10–19", "20+"]

    private static func chainBin(_ chains: Int) -> String {
        switch chains {
        case ..<10: return "\(chains)"
        case 10...19: return "10–19"
        default: return "20+"
        }
    }

    /// "d. 256 AH / 870 CE" -> 256.
    static func died(_ era: String) -> Int? {
        guard let range = era.range(of: #"\d+(?= AH)"#, options: .regularExpression) else { return nil }
        return Int(era[range])
    }
}

/// The door on the Narrators & Chains page.
struct HadithInNumbersDoor: View {
    private let settings = Settings.shared
    let open: () -> Void

    var body: some View {
        Button {
            settings.hapticFeedback()
            open()
        } label: {
            SettingsRowLabel(title: String(localized: "Hadith in Numbers"),
                             systemImage: "chart.bar.xaxis",
                             subtitle: String(localized: "Chain lengths, kinds and narrators as charts"),
                             showsChevron: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct HadithInNumbersView: View {
    @State private var numbers: HadithNumbers?
    /// A chain length tapped in the first chart: its hadiths, on the Shortest Chains page.
    @State private var openLength: Int?
    @State private var openNarrator: Int?

    var body: some View {
        List {
            ResourceHeroSection(ResourceHero(
                eyebrow: String(localized: "HADITH IN NUMBERS"),
                systemImage: "chart.bar.xaxis",
                headline: String(localized: "The shelf at a glance"),
                message: String(localized: "How long the chains are, which kinds of hadith are common and which are rare, and who carried the most. Every figure is counted from the books here, the same counts their own pages use. Tap a chain length to see its hadiths.")
            ).folding(.message))

            if let numbers {
                lengthSection(numbers)
                bookSection(numbers)
                eraSection
                narrownessSection(numbers)
                attributionSection(numbers)
                chainsSection(numbers)
                generationSection(numbers)
                narratorsSection(numbers)
            }
        }
        .applyConditionalListStyle()
        .themedListRowBackground()
        .navigationTitle("Hadith in Numbers")
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $openLength) { length in
            HadithClassView(kind: .shortestChains, length: length)
        }
        .pushDestination(item: $openNarrator) { id in
            HadithNarratorView(narratorID: id)
        }
        .task {
            guard numbers == nil else { return }
            numbers = await Task.detached(priority: .userInitiated) { HadithNumbers.make() }.value
        }
    }

    // MARK: Sections

    private func lengthSection(_ numbers: HadithNumbers) -> some View {
        let total = numbers.lengths.reduce(0) { $0 + $1.count }
        return Section {
            DataChartBlock(title: String(localized: "Hadiths by narrators to the Prophet ﷺ"),
                           note: String(localized: "\(total.formatted()) hadiths with a whole chain, filed under their shortest. Five narrators is the usual chain.")) {
                DataColumnChart(
                    bars: numbers.lengths.map { entry in
                        DataBar(id: "\(entry.length)", label: "\(entry.length)", value: Double(entry.count),
                                spoken: String(localized: "\(entry.count) hadiths"))
                    },
                    selected: numbers.lengths.max { $0.count < $1.count }.map { "\($0.length)" },
                    xTitle: String(localized: "Narrators in the chain"),
                    select: { bar in openLength = Int(bar.id) }
                )
            }
        } header: {
            Text("CHAIN LENGTHS")
        }
    }

    private func bookSection(_ numbers: HadithNumbers) -> some View {
        // The oldest compiler first: the chains lengthen as the generations pass.
        let books = numbers.bookLengths.sorted { ($0.died ?? .max, $0.mean) < ($1.died ?? .max, $1.mean) }
        return Section {
            DataChartBlock(title: String(localized: "Average narrators in a chain, by book"),
                           note: String(localized: "The oldest compiler first. A later compiler stands further from the Prophet ﷺ, so his chains are longer: Malik's average about four, an-Nasa'i's nearly six.")) {
                DataRowChart(
                    bars: books.map { book in
                        DataBar(id: book.slug, label: book.title, value: book.mean,
                                spoken: String(localized: "\(book.mean.formatted(.number.precision(.fractionLength(2)))) narrators on average, \(book.count) hadiths"))
                    },
                    figure: { $0.value.formatted(.number.precision(.fractionLength(2))) }
                )
            }
        } header: {
            Text("BY BOOK")
        }
    }

    /// Every book on one line of years, at the year its compiler died (Abu, 2026-12-07: "theres gotta
    /// be even more places"): the six books close together in the third century, the gatherers of
    /// the later centuries after them. A book of our own time, with no year of death, is named under
    /// the chart instead of being set at the far end of it.
    private var eraSection: some View {
        let dated = HadithCatalogBook.all.compactMap { book -> (book: HadithCatalogBook, year: Int)? in
            HadithNumbers.died(book.era).map { (book, $0) }
        }
        .sorted { ($0.year, $0.book.displayTitle) < ($1.year, $1.book.displayTitle) }
        let undated = HadithCatalogBook.all.filter { HadithNumbers.died($0.era) == nil }.map(\.displayTitle)
        let six = dated.filter { ["bukhari", "muslim", "abudawud", "tirmidhi", "nasai", "ibnmajah"].contains($0.book.slug) }.map(\.year)
        var note = String(localized: "Each book at the year its compiler died, the way these books are dated. The Prophet ﷺ died in 11 AH.")
        if let first = six.min(), let last = six.max() {
            note += " " + String(localized: "The six books came within \(last - first) years of one another, from \(first) to \(last) AH.")
        }
        if !undated.isEmpty {
            note += " " + String(localized: "Not on the line, being of our own time: \(undated.formatted(.list(type: .and))).")
        }
        let top = Double(dated.map(\.year).max() ?? 900)
        return Section {
            DataChartBlock(title: String(localized: "When each book was written"), note: note.localizedDigits) {
                DataDotRowChart(
                    bars: dated.map { entry in
                        DataBar(id: entry.book.slug, label: entry.book.displayTitle, value: Double(entry.year),
                                spoken: entry.book.eraAccessibilityLabel)
                    },
                    domain: 150...max(top + 50, 900),
                    ticks: stride(from: 300, through: Int(top), by: 300).map { (Double($0), $0.formatted(.number.grouping(.never))) },
                    figure: { bar in dated.first { $0.book.slug == bar.id }?.book.eraStat.value ?? "" },
                    rowHeight: 24,
                    labelLimit: 140
                )
            }
        } header: {
            Text("THROUGH THE CENTURIES")
        }
    }

    private func narrownessSection(_ numbers: HadithNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Hadiths by their narrowest point"),
                           note: String(localized: "Ghareeb: at its narrowest, one narrator carried it. Azeez: two. Mashhoor: three to nine. Mutawaatir: ten or more. Most hadiths are ghareeb somewhere along the way.")) {
                DataColumnChart(bars: numbers.narrowness.map { entry in
                    DataBar(id: "\(entry.name.rawValue)", label: entry.name.title, value: Double(entry.count),
                            spoken: String(localized: "\(entry.count) hadiths"))
                })
            }
        } header: {
            Text("NARROWEST POINT")
        }
    }

    private func attributionSection(_ numbers: HadithNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Hadiths by whose words they are"),
                           note: String(localized: "Marfoo‘: the Prophet’s ﷺ. Mawqoof: a Companion’s. MaqToo‘: a later narrator’s. \(numbers.unplaced.formatted()) more are not placed.")) {
                DataColumnChart(bars: numbers.attribution.map { entry in
                    DataBar(id: "\(entry.kind.rawValue)", label: entry.kind.title, value: Double(entry.count),
                            spoken: String(localized: "\(entry.count) hadiths"))
                }, height: 140)
            }
        } header: {
            Text("WHOSE WORDS")
        }
    }

    @ViewBuilder
    private func chainsSection(_ numbers: HadithNumbers) -> some View {
        let total = numbers.chains.reduce(0) { $0 + $1.count }
        if total > 0 {
            Section {
                DataChartBlock(title: String(localized: "Hadiths with three chains or more, by how many"),
                               note: String(localized: "\(total.formatted()) hadiths came down by three different chains or more; the most by \(numbers.mostChains) chains.")) {
                    DataColumnChart(bars: numbers.chains.map { entry in
                        DataBar(id: entry.label, label: entry.label, value: Double(entry.count),
                                spoken: String(localized: "\(entry.count) hadiths"))
                    }, xTitle: String(localized: "Chains"))
                }
            } header: {
                Text("MOST CHAINS")
            }
        }
    }

    private func generationSection(_ numbers: HadithNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Narrators by generation"),
                           note: String(localized: "1 is the Companions, 2 the Successors, and so on down to the compilers' teachers. A narrator stands where his chains most often put him. \(numbers.unplacedNarrators.formatted()) whose chains never reach the Prophet ﷺ are left out.")) {
                DataColumnChart(bars: numbers.generations.map { entry in
                    DataBar(id: "\(entry.generation)", label: "\(entry.generation)", value: Double(entry.count),
                            spoken: String(localized: "\(HadithNarratorGeneration.title(entry.generation)): \(entry.count) narrators"))
                }, xTitle: String(localized: "Generation"))
            }
        } header: {
            Text("NARRATORS")
        }
    }

    private func narratorsSection(_ numbers: HadithNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "The ten names in the most narrations")) {
                DataRowChart(bars: numbers.topNarrators.map { entry in
                    DataBar(id: "\(entry.id)", label: entry.name, value: Double(entry.narrations),
                            spoken: String(localized: "\(entry.narrations) narrations"))
                }, emphasized: 3)
            }
            ForEach(numbers.topNarrators.prefix(3), id: \.id) { entry in
                Button {
                    openNarrator = entry.id
                } label: {
                    SettingsRowLabel(title: entry.name, systemImage: "person.text.rectangle",
                                     subtitle: String(localized: "\(entry.narrations) narrations"), showsChevron: true)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("MOST NARRATIONS")
        } footer: {
            Text("Names are counted as the chains write them, so one man written two ways is two rows.")
        }
    }
}

#endif
