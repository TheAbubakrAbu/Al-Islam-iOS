#if os(iOS)
import SwiftUI
import Charts

// Quran Stats (Abu, 2026-12-06, after the hadith, qiraat and word charts: "add diagrams and
// whatnot to other places too everywhere"): the 114 surahs as charts, from About the Quran. Every
// figure comes from the surah table the reader itself uses (`QuranData`: each surah's ayahs, words,
// Makki or Madani, place in the order of revelation) and the page lengths its surah rows print
// (`SurahPageLength`, the 604-page mushaf in twelfths), so a chart here and a row there never disagree.
//
// 2026-12-14 (Abu: "diagrams galore for Quran"): the whole mushaf as a wheel, every ayah's length, the
// letters that open 29 surahs, the places of prostration and the ayahs said again, drawn in
// QuranInNumbersVisuals.swift. The page opens from the Quran tab's Stats capsule too, and there a
// tap on a surah or an ayah opens it in the reader (`open`).
//
// 2026-12-23: sixteen charts on one scroll had become a lot to get through, so the page has four parts
// (`QuranNumbersTopic`), one shown at a time, as Hadith Stats and Qiraat Stats have.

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
    var atlas = MushafAtlas()
    var forms: [MuqattaatForm] = []
    var refrains: [RefrainGroup] = []
    var openings: [SurahOpeningKind] = []
    /// Al-Fatihah's first ayah, the basmalah, for its picture.
    var basmalah: Ayah?

    var makki: [SurahLine] { surahs.filter(\.makki) }
    var madani: [SurahLine] { surahs.filter { !$0.makki } }

    /// Counted once a session (`StatsCount`), with no place marked: the place last read was the key until
    /// 2026-12-23, so reading one ayah threw the whole count away and the next visit waited for it again.
    private static let kept = StatsCount<Int, QuranNumbers>()

    /// These figures with the place last read marked on the wheel and the pages.
    @MainActor private var marked: QuranNumbers {
        let reading = ReadingState.shared
        var numbers = self
        numbers.atlas.mark(lastRead: (reading.lastReadSurah, reading.lastReadAyah))
        return numbers
    }

    /// The figures, if they have been counted.
    @MainActor static var ifMade: QuranNumbers? { kept.ifMade(0)?.marked }

    /// The figures, counted off the main thread the first time.
    @MainActor static func counted(priority: TaskPriority = .userInitiated) async -> QuranNumbers {
        QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        let quran = QuranData.shared.quran
        return await kept.counted(0, priority: priority) { make(quran) }.marked
    }

    /// For `StatsWarmup`: counted ahead of the page, quietly.
    @MainActor static func warm() async {
        guard ifMade == nil else { return }
        _ = await counted(priority: .utility)
    }

    /// Off the main thread: it reads every ayah's words once (about 6,000 of them).
    static func make(_ quran: [Surah]) -> QuranNumbers {
        let atlas = MushafAtlas.make(quran, lastRead: nil)
        return QuranNumbers(
            surahs: quran.map { surah in
                // The words as read, the ۞ ornament left out (`spokenWordCount`): the pack's own count
                // took it for a word and gave 77,629 for the Quran's 77,430.
                SurahLine(id: surah.id, name: surah.displayName, makki: surah.type == "makkan",
                          ayahs: surah.numberOfAyahs, words: atlas.span(surah.id)?.words ?? surah.wordCount,
                          pages: Double(SurahPageLength.twelfths(surahID: surah.id) ?? 0) / 12,
                          revealed: surah.revelationOrder)
            },
            atlas: atlas,
            forms: MuqattaatForm.make(quran),
            refrains: RefrainGroup.make(quran),
            openings: SurahOpeningKind.make(quran),
            basmalah: quran.first { $0.id == 1 }?.ayahs.first { $0.id == 1 }
        )
    }
}

/// The page's four parts.
enum QuranNumbersTopic: String, StatsTopic {
    case mushaf, surahs, ayahs, revelation

    /// The painting over each part's card.
    var scene: String {
        switch self {
        case .mushaf: return "openMushaf"
        case .surahs: return "writing"
        case .ayahs: return "reedPen"
        case .revelation: return "hira"
        }
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mushaf: return String(localized: "Mushaf")
        case .surahs: return String(localized: "Surahs")
        case .ayahs: return String(localized: "Ayahs")
        case .revelation: return String(localized: "Revelation")
        }
    }

    var systemImage: String {
        switch self {
        case .mushaf: return "book.closed.fill"
        case .surahs: return "list.number"
        case .ayahs: return "text.alignright"
        case .revelation: return "sparkles"
        }
    }

    var summary: String {
        switch self {
        // The first part is never the next one.
        case .mushaf: return ""
        case .surahs: return String(localized: "How long each is, how they open, and the letters that open 29 of them")
        case .ayahs: return String(localized: "Every ayah's length, the places of prostration, and the ayahs said again")
        case .revelation: return String(localized: "The order they came down in, and how Makki and Madani surahs differ")
        }
    }
}

/// The surahs a count on Quran Stats stands for.
enum QuranSurahSet: String, Hashable, Identifiable {
    case makki, madani

    var id: String { rawValue }
    var title: String { self == .makki ? String(localized: "Makki") : String(localized: "Madani") }
    func holds(_ surah: QuranNumbers.SurahLine) -> Bool { surah.makki == (self == .makki) }
}

/// The surahs behind a count (Abu, 2026-12-22: "let me actually see it"): each with its ayahs, words and
/// pages, in the mushaf's order, and a tap opens it in the reader.
struct QuranSurahListView: View {
    let set: QuranSurahSet
    let surahs: [QuranNumbers.SurahLine]
    let open: ((Int, Int?) -> Void)?

    var body: some View {
        List {
            Section {
                ForEach(surahs) { surah in
                    Button { open?(surah.id, nil) } label: { row(surah) }
                        .buttonStyle(.plain)
                        .disabled(open == nil)
                }
            } header: {
                SectionPillHeader(title: String(localized: "SURAHS"), count: surahs.count)
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(set.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ surah: QuranNumbers.SurahLine) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "\(surah.id.formatted()). \(surah.name)".interfaceParagraph)
                    .foregroundStyle(Color.primary)
                Text(verbatim: [String(localized: "\(surah.ayahs) ayahs"), String(localized: "\(surah.words) words"),
                                QuranInNumbersView.pages(surah.pages)].joined(separator: JoinSeparator.dot))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if open != nil {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
    }
}

struct QuranInNumbersView: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// Opens a surah (and an ayah in it) in the reader; nil where the page is not on the Quran tab's
    /// stack (About the Quran), and then nothing on it is a door.
    var open: ((Int, Int?) -> Void)? = nil

    @Environment(\.appearance) private var appearance
    /// What the session has counted already, so a swap from another Stats page lands on the charts.
    @State private var numbers: QuranNumbers?
    @State private var progressDoor: TabProgressDoor?
    /// The surahs behind a count, opened as a list (Abu, 2026-12-22: "let me actually see it").
    @State private var listed: QuranSurahSet?
    @State private var topic: QuranNumbersTopic

    private static let top = "top"

    init(open: ((Int, Int?) -> Void)? = nil) {
        self.open = open
        var topic = QuranNumbersTopic.mushaf
        #if DEBUG
        // `-quranNumbersTopic ayahs` (with `-openQuranNumbers`): the part it opens on. The Makki and Madani
        // rows the two older arguments ask for stand in Revelation. Headless verification only.
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-quranNumbersTopic"), arguments.indices.contains(index + 1),
           let named = QuranNumbersTopic(rawValue: arguments[index + 1]) {
            topic = named
        } else if arguments.contains("-scrollToQuranSplit") || arguments.contains("-openQuranSurahList") {
            topic = .revelation
        }
        #endif
        _topic = State(initialValue: topic)
        _numbers = State(initialValue: QuranNumbers.ifMade)
    }

    private let makkiName = String(localized: "Makki")
    private let madaniName = String(localized: "Madani")

    var body: some View {
        ScrollViewReader { proxy in
        List {
            ResourceHeroSection(ResourceHero(
                eyebrow: String(localized: "QURAN STATS"),
                systemImage: "chart.bar.xaxis",
                headline: String(localized: "114 surahs at a glance").localizedDigits,
                message: String(localized: "Every figure is counted from the text the reader uses. Slide a finger across any picture to read it.")
            ) {
                StatsTopicChips(topic: $topic)
            }.scene(topic.scene).folding(.message))
            .id(Self.top)

            // With the part the page opens on. Another part is asked for by name, and starts under the chips.
            if topic == .mushaf { TabProgressSections(tab: .quran, door: $progressDoor) }

            if let numbers, !numbers.surahs.isEmpty {
                switch topic {
                case .mushaf:
                    wheelSection(numbers)
                    divisionsSection(numbers)
                    manzilSection(numbers)
                    pagesSection(numbers)
                    middleSection(numbers)
                case .surahs:
                    lengthSection(numbers)
                    longestSection(numbers)
                    openingsSection(numbers)
                    basmalahSection(numbers)
                    lettersSection(numbers)
                case .ayahs:
                    ayahSection(numbers)
                    prostrationSection(numbers)
                    refrainSection(numbers)
                case .revelation:
                    orderSection(numbers)
                    revelationSection(numbers)
                    splitSection(numbers)
                    // The other book of pictures about the same text, where the parts end: how the ten recite
                    // it. Only while the Quran tab shows the qiraat (Show Riwayah / Qiraah), like its Qiraat
                    // door (Abu, 2026-12-20: "Put qiraat stats in qiraat explorer and im Quran if show qiraah
                    // is true").
                    if Settings.shared.showQiraahDetails {
                        Section { QiraatNumbersDoorRow() }
                    }
                }
                StatsNextSection(topic: $topic, proxy: proxy, topID: Self.top)
            }
        }
        .applyConditionalListStyle()
        .themedListRowBackground()
        .navigationTitle("Quran Stats")
        .navigationBarTitleDisplayMode(.inline)
        .tabProgressDoors($progressDoor)
        .pushDestination(item: $listed) { set in
            QuranSurahListView(set: set, surahs: (numbers?.surahs ?? []).filter { set.holds($0) }, open: open)
        }
        .task {
            if numbers == nil { numbers = await QuranNumbers.counted() }
            #if DEBUG
            // `-scrollToQuranSplit`: the Makki and Madani rows, far below the fold. `-openQuranSurahList makki`:
            // the list one of them opens. Headless verification only.
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-scrollToQuranSplit") {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                proxy.scrollTo(Self.splitRows, anchor: .bottom)
            }
            if let index = arguments.firstIndex(of: "-openQuranSurahList"), arguments.indices.contains(index + 1) {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                listed = arguments[index + 1] == "madani" ? .madani : .makki
            }
            #endif
        }
        }
    }

    private static let splitRows = "splitRows"

    /// Makki in the accent, Madani in grey, on every chart of the page (a paler step of the accent was
    /// lost on the dark ground).
    private var placeScale: (domain: [String], range: [Color]) {
        ([makkiName, madaniName], [appearance.accent, Color.primary.opacity(0.45)])
    }

    private func place(_ surah: QuranNumbers.SurahLine) -> String { surah.makki ? makkiName : madaniName }

    /// A surah under the finger: its number and name, then `value` beside its Makki or Madani colour.
    private func surahCallout(_ surah: QuranNumbers.SurahLine, scale: (domain: [String], range: [Color]),
                              value: String) -> DataCallout {
        DataCallout(String(localized: "Surah \(surah.id), \(surah.name)"),
                    value: value, color: surah.makki ? scale.range[0] : scale.range[1])
    }

    // MARK: The whole mushaf

    private func wheelSection(_ numbers: QuranNumbers) -> some View {
        let atlas = numbers.atlas
        let rings = String(localized: "The mushaf's \(Int(atlas.total.rounded())) pages as one turn, starting at the top. From the inside out: the \(atlas.manzils.count) manzils, for reading it all in a week; the \(atlas.juz.count) juz, for reading it in a month; and the \(atlas.surahs.count) surahs, each as wide as the pages it fills. The white dots are the \(atlas.sajdahs.count) places of prostration.")
        let finger = open == nil
            ? String(localized: "Slide a finger round the wheel to read each surah.")
            : String(localized: "Slide a finger round the wheel to read each surah, and tap one to open it.")
        return Section {
            DataChartBlock(title: String(localized: "The mushaf in one turn: manzils, juz and surahs"),
                           note: "\(rings) \(finger)") {
                MushafWheel(atlas: atlas, accent: appearance.accent, open: open)
            }
        } header: {
            Text("THE WHOLE MUSHAF")
        }
    }

    // MARK: Divisions (Abu, 2026-12-14: "Explain what manzil is")

    /// "Tap one to open it." where the page can open what it shows.
    private var tapToOpen: String {
        open == nil ? "" : " " + String(localized: "Tap one to open it.")
    }

    private func divisionsSection(_ numbers: QuranNumbers) -> some View {
        let atlas = numbers.atlas
        return Section {
            DataChartBlock(title: String(localized: "How the mushaf is divided"),
                           note: String(localized: "Each bar is the whole mushaf, cut a different way. A manzil, “a stopping place”, is a seventh of it, so whoever reads one a day finishes it in a week. A juz, “a part”, is a thirtieth, for a month, and each juz is two hizb, “portions”, of four quarters each. The \(atlas.rukus.count) ruku, marked in the margins of South Asian mushafs, cut it into passages by their meaning. Slide a finger along the bars to see where any ayah falls in each.") + tapToOpen) {
                MushafDivisions(atlas: atlas, accent: appearance.accent, open: open)
            }
        } header: {
            Text("DIVISIONS")
        }
    }

    private func manzilSection(_ numbers: QuranNumbers) -> some View {
        let nights = ManzilWeek.nights(numbers.atlas)
        let pages = nights.map { Int($0.pages.rounded()) }
        return Section {
            DataChartBlock(title: String(localized: "The seven manzils, a week's reading"),
                           note: String(localized: "Each column is a manzil, as tall as its pages and striped with its surahs, the first on the right. The Prophet ﷺ told ‘Abdullah ibn ‘Amr to read the whole Quran in seven days and no faster (Sahih al-Bukhari 5054; Sahih Muslim 1159), and the manzils cut it into those seven. Each starts at the head of a surah, so they run from \(pages.min() ?? 0) to \(pages.max() ?? 0) pages. Leaving al-Fatihah aside, the first six hold 3, 5, 7, 9, 11 and 13 surahs, and the last holds \(nights.last?.spans.count ?? 0), as the surahs grow shorter. Read from the right, their first letters spell the phrase under them: al-Fatihah, al-Ma’idah, Yunus, Bani Isra’il (al-Isra), ash-Shu‘ara, wa’s-Saffat and Qaf.") + tapToOpen) {
                ManzilWeek(atlas: numbers.atlas, accent: appearance.accent, open: open)
            }
        } header: {
            Text("THE SEVEN MANZILS")
        }
    }

    private func pagesSection(_ numbers: QuranNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Every page of the mushaf"),
                           note: String(localized: "Each square is one of the mushaf's \(numbers.atlas.sheets.count) pages, and each row a juz: most juz fill 20 pages. A page that surahs share is split between them by their words on it, as in the last juz, where the surahs are short. The white dots are the pages with a prostration, and a ring marks where you last read. Slide a finger over the pages to read each one.") + tapToOpen) {
                MushafPages(atlas: numbers.atlas, accent: appearance.accent, open: open)
            }
        } header: {
            Text("EVERY PAGE")
        }
    }

    private func middleSection(_ numbers: QuranNumbers) -> some View {
        let atlas = numbers.atlas
        let half = atlas.surahs.count / 2
        let before = atlas.surahs.prefix(half), after = atlas.surahs.dropFirst(half)
        let firstPages = Int(before.reduce(0) { $0 + $1.length }.rounded())
        let lastPages = Int(after.reduce(0) { $0 + $1.length }.rounded())
        let words = atlas.middleWord.flatMap { atlas.span($0.surah)?.name } ?? ""
        let ayahs = atlas.middleAyah.flatMap { atlas.span($0.surah)?.name } ?? ""
        return Section {
            DataChartBlock(title: String(localized: "Where the middle falls"),
                           note: String(localized: "Each bar is the whole mushaf with its first half in colour, cut where the half falls when it is counted by pages, by words, by ayahs or by surahs; the tick is the middle page. By pages and by words the middle falls in \(words); by ayahs, in \(ayahs); and by surahs, between \(before.last?.name ?? "") and \(after.first?.name ?? ""), as the first \(half) surahs fill \(firstPages) pages and the last \(after.count) only \(lastPages).") + (open == nil ? "" : " " + String(localized: "Tap a bar to open the ayah at its cut."))) {
                MushafMiddles(atlas: atlas, accent: appearance.accent, open: open)
            }
        } header: {
            Text("THE MIDDLE")
        }
    }

    // MARK: Ayah by ayah

    private func ayahSection(_ numbers: QuranNumbers) -> some View {
        let atlas = numbers.atlas
        let oneWord = atlas.flatWords.filter { $0 == 1 }.count
        // The single-word ayahs that are broken letters (الٓمٓ is one word; so is حمٓ, and ash-Shura's عٓسٓقٓ).
        let opening = Set(Muqattaat.openings.flatMap { opening in opening.ayahs.map { "\(opening.surah):\($0)" } })
        let lettersAlone = atlas.runs.enumerated().reduce(0) { count, entry in
            let (slot, run) = entry
            let surah = atlas.surahs[slot].id
            return count + run.ids.indices.filter { run.words[$0] == 1 && opening.contains("\(surah):\(run.ids[$0])") }.count
        }
        var note = String(localized: "Each hairline is an ayah, as tall as its words, from al-Fatihah on the left to an-Nas on the right; the line over them is each surah's average.")
        if let longest = atlas.longest {
            note += " " + (longest.surah == 2 && longest.ayah == 282
                ? String(localized: "The longest ayah is 2:282, the ayah of the debt, with \(atlas.longestWords) words.")
                : String(localized: "The longest ayah is \(longest.surah):\(longest.ayah), with \(atlas.longestWords) words."))
        }
        note += " " + String(localized: "\(oneWord) ayahs are a single word, \(lettersAlone) of them broken letters. The long Madani surahs stand near the front, and the ayahs grow shorter toward the end of the mushaf.")
        return Section {
            DataChartBlock(title: String(localized: "Every ayah's length in words"), note: note) {
                AyahWaveform(atlas: atlas, accent: appearance.accent)
            }
        } header: {
            Text("AYAH BY AYAH")
        }
    }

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
                           note: String(localized: "\(longest?.name ?? "") alone fills \(Int((longest?.pages ?? 0).rounded()).formatted()) pages. The surahs run roughly from the longest to the shortest: the first 18 fill \(Int(firstEighteen.rounded())) of the mushaf's \(Int(total.rounded())) pages, and the last \(shortRun) take a page or less each.")) {
                Chart(numbers.surahs) { surah in
                    BarMark(x: .value("Surah", surah.id), y: .value("Pages", surah.pages), width: .fixed(2))
                        .foregroundStyle(by: .value("Revealed", place(surah)))
                        .accessibilityLabel(String(localized: "Surah \(surah.id), \(surah.name)"))
                        .accessibilityValue([Self.pages(surah.pages), place(surah)].joined(separator: JoinSeparator.dot))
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
                .dataChartScrub(tap: openSurah) { proxy, location in
                    guard let near = proxy.dataNearest(numbers.surahs, toX: location.x, at: { Double($0.id) }) else { return nil }
                    let surah = near.item
                    return DataScrubPoint(id: surah.id, x: near.x, callout: surahCallout(surah, scale: scale,
                        value: [Self.pages(surah.pages), place(surah)].joined(separator: JoinSeparator.dot)))
                }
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
                .dataChartScrub(tap: openSurah) { proxy, location in
                    guard let near = proxy.dataNearest(placed, toX: location.x, at: { Double($0.id) }) else { return nil }
                    let surah = near.item
                    return DataScrubPoint(
                        id: surah.id, x: near.x,
                        dots: proxy.position(forY: Double(surah.revealed ?? 0)).map {
                            [DataScrubPoint.Dot(y: $0, color: surah.makki ? scale.range[0] : scale.range[1])]
                        } ?? [],
                        callout: surahCallout(surah, scale: scale,
                                              value: String(localized: "Revealed \(surah.revealed ?? 0) of 114, \(place(surah))"))
                    )
                }
                .frame(height: 260)
            }
        } header: {
            Text("ORDER")
        }
    }

    // MARK: As they came down

    private func revelationSection(_ numbers: QuranNumbers) -> some View {
        let placed = numbers.surahs.filter { $0.revealed != nil }.sorted { ($0.revealed ?? 0) < ($1.revealed ?? 0) }
        let first = placed.first
        return Section {
            DataChartBlock(title: String(localized: "The surahs as they came down"),
                           note: String(localized: "Each dot is a surah, set on a sunflower's spiral in the order of revelation: the first, \(first?.name ?? ""), at the heart, and each later one a little further out. The \(numbers.makki.count) Makki surahs fill the middle and the \(numbers.madani.count) Madani ones the outer ring, past the dashed line of the Hijrah. Each dot is as big as its surah's pages, and the first and the last revealed are ringed. The order is the list the standard Egyptian mushaf of 1924 printed, the scholars' reconstruction.") + tapToOpen) {
                RevelationSpiral(surahs: numbers.surahs, accent: appearance.accent, open: open)
            }
        } header: {
            Text("AS THEY CAME DOWN")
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
            surahSetRow(.makki, makki.count, scale.range[0])
            surahSetRow(.madani, madani.count, scale.range[1])
                .id(Self.splitRows)
        } header: {
            Text("MAKKI AND MADANI")
        }
    }

    /// A count that opens the surahs it counts: the side's name in its chart colour, how many, and the door.
    private func surahSetRow(_ set: QuranSurahSet, _ count: Int, _ color: Color) -> some View {
        Button { listed = set } label: {
            HStack(spacing: 10) {
                Circle().fill(color).frame(width: 10, height: 10).accessibilityHidden(true)
                Text(set.title).foregroundStyle(Color.primary)
                Spacer(minLength: 8)
                CountPill(count: count, countText: String(localized: "\(count) surahs"), inRow: true)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// A tap on a chart whose marks are surahs opens the one under the finger.
    private var openSurah: ((DataScrubPoint) -> Void)? {
        open.map { open in { point in
            if let surah = point.id.base as? Int { open(surah, nil) }
        } }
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
                }, emphasized: 1, select: open.map { open in { bar in
                    if let surah = Int(bar.id) { open(surah, nil) }
                } })
            }
        } header: {
            Text("MOST AYAHS")
        }
    }

    // MARK: How the surahs open

    @ViewBuilder
    private func openingsSection(_ numbers: QuranNumbers) -> some View {
        if numbers.openings.reduce(0, { $0 + $1.surahs.count }) == numbers.surahs.count {
            Section {
                DataChartBlock(title: String(localized: "How the 114 surahs open"),
                               note: String(localized: "As-Suyuti, in al-Itqan, passes on a count that sorts the opening words of every surah into ten kinds, from the praise of Allah to a single reason, “for the security of Quraysh”. He counts al-Qiyamah and al-Balad, which open “No, I swear”, among the statements. Tap a kind to light its surahs, or slide a finger over the numbers.")) {
                    SurahOpenings(kinds: numbers.openings, atlas: numbers.atlas, accent: appearance.accent, open: open)
                }
            } header: {
                Text("HOW THEY OPEN")
            }
        }
    }

    // MARK: The basmalah

    private func basmalahSection(_ numbers: QuranNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "The basmalah, written 114 times"),
                           note: String(localized: "Each star is a surah. In the count Hafs follows, the basmalah is al-Fatihah's first ayah; over the other surahs it is written but not numbered. At-Tawbah alone opens without it, and an-Naml holds it a second time, in the letter of Sulayman (27:30), so it is written 114 times.") + tapToOpen) {
                BasmalahStars(atlas: numbers.atlas, basmalah: numbers.basmalah, accent: appearance.accent, open: open)
            }
        } header: {
            Text("THE BASMALAH")
        }
    }

    // MARK: The broken letters

    private func lettersSection(_ numbers: QuranNumbers) -> some View {
        let forms = numbers.forms
        let openings = forms.reduce(0) { $0 + $1.surahs.count }
        let letters = Set(forms.flatMap(\.letters)).count
        return Section {
            DataChartBlock(title: String(localized: "The letters that open \(openings) surahs"),
                           note: String(localized: "\(openings) surahs open with letters read one by one, like Alif Lām Mīm. Between them they use \(letters) of the alphabet's 28 letters, in \(forms.count) different forms, and the number under each letter is how many surahs it opens. Allah knows best what they mean; most of the surahs they open go straight on to speak of the Quran itself. Tap a letter to see the forms that hold it.")
                               + " " + String(localized: "Ḥā Mīm opens seven surahs in a row; surah 42 goes on to ʿAyn Sīn Qāf, so it is counted as a form of its own.")) {
                BrokenLettersDiagram(forms: forms, atlas: numbers.atlas, accent: appearance.accent, open: open)
            }
        } header: {
            Text("THE BROKEN LETTERS")
        }
    }

    // MARK: Prostrations

    private func prostrationSection(_ numbers: QuranNumbers) -> some View {
        let atlas = numbers.atlas
        let marks = atlas.sajdahs.map { place in
            MushafRibbon.Mark(id: place.id, place: place,
                              title: String(localized: "\(place.surah):\(place.ayah), \(atlas.span(place.surah)?.name ?? "")"),
                              detail: MushafAtlas.placeText(place))
        }
        return Section {
            DataChartBlock(title: String(localized: "The \(marks.count) places of prostration"),
                           note: String(localized: "The mushaf marks \(marks.count) ayahs with the sign of prostration, where whoever recites or listens prostrates. The schools differ over a few of them: the Hanafis leave out the second in al-Hajj (22:77), the Shafi‘is and, in their best-known view, the Hanbalis hold the one in Sad (38:24) to be a prostration of thanks, and the Malikis, in their best-known view, count 11.")) {
                VStack(alignment: .leading, spacing: 12) {
                    MushafRibbon(marks: marks, atlas: atlas, accent: appearance.accent, open: open)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(String(localized: "Where they fall in the mushaf"))
                        .accessibilityValue(marks.map(\.title).joined(separator: "; "))
                    prostrationChips(atlas.sajdahs)
                }
            }
        } header: {
            Text("PROSTRATIONS")
        }
    }

    /// Each place as a capsule, a door to its ayah where the page can open one.
    private func prostrationChips(_ places: [MushafAtlas.Place]) -> some View {
        SummaryTileGrid(adaptiveMinimum: 66, spacing: 6) {
            ForEach(places) { place in
                let label = Text(verbatim: "\(place.surah):\(place.ayah)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(appearance.accent)
                    .frame(maxWidth: .infinity, minHeight: 30, maxHeight: .infinity)
                    .background(Capsule(style: .continuous).fill(appearance.accent.opacity(0.12)))
                if let open {
                    Button {
                        Settings.shared.hapticFeedback()
                        open(place.surah, place.ayah)
                    } label: {
                        label.contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Ayah \(place.surah):\(place.ayah)"))
                    .accessibilityHint(String(localized: "Opens the ayah"))
                } else {
                    label
                }
            }
        }
    }

    // MARK: Said again

    @ViewBuilder
    private func refrainSection(_ numbers: QuranNumbers) -> some View {
        let groups = numbers.refrains
        if let top = groups.first {
            let shuara = groups.contains { $0.id == 26 }
            let note = String(localized: "Whole ayahs said again in exactly the same words, each tick one time across the surah's ayahs. They come back like a refrain: \(top.most) times in \(top.name).")
                + (shuara ? " " + String(localized: "In ash-Shu‘ara the same pair of ayahs closes the story of each prophet.") : "")
            Section {
                DataChartBlock(title: String(localized: "Ayahs said again, word for word"), note: note) {
                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(groups) { group in
                            RefrainGroupView(group: group, accent: appearance.accent, open: open)
                            if group.id != groups.last?.id { Divider() }
                        }
                    }
                }
            } header: {
                Text("SAID AGAIN")
            }
        }
    }

    /// 48.25 -> "48¼ Pages", 1 -> "1 Page", from the twelfths the surah rows print, noun and all.
    static func pages(_ pages: Double) -> String {
        SurahPageLength.label(twelfths: Int((pages * 12).rounded()))
    }
}

#endif
