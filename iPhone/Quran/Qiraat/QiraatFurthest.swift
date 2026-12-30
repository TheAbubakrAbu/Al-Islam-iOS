#if os(iOS)
import SwiftUI

// How often the readings differ in meaning and how often only in form, which riwayah stands furthest from
// which, and who reads most on his own (Abu, 2026-12-29: "Mention how many times the qiraat differ in sense
// and without sense ... which qiraah is the most different from hafs and when I'm looking at one qiraah Tell
// me which one is the most different. Tell me which one is the most unique. And don't just have it in pillars
// and beliefs but actually in wiraat explorer and whatnot and in stats").
//
// One measure throughout: the places where the ten part (`QiraatWordNumbers`), the only one that holds
// between any two of the twenty. Whether a place's meaning changes is the reference's own mark on it. The two
// counts taken from the printed texts (every word said otherwise, and the words of another form) are only
// against Hafs, and stand under their own names beside it.

// MARK: - The counting

/// How far one of the twenty stands from another over a set of places.
struct QiraatParting: Identifiable, Equatable {
    let voice: QiraatRoster.Voice
    /// The places where the two part, by what becomes of the meaning.
    let changes: Int
    let same: Int
    let unmarked: Int

    var id: String { voice.id }
    var total: Int { changes + same + unmarked }

    /// The other nineteen, the furthest first; two at one distance keep the order of the ten.
    static func from(_ index: Int, in places: [QiraatWordNumbers.Place]) -> [QiraatParting] {
        var counts = [[Int]](repeating: [0, 0, 0], count: QiraatRoster.voices.count)
        for place in places {
            for other in counts.indices where other != index && place.parts(index, other) {
                counts[other][place.sense.rawValue] += 1
            }
        }
        return QiraatRoster.voices.filter { $0.index != index }
            .map { voice in
                let count = counts[voice.index]
                return QiraatParting(voice: voice, changes: count[QiraatSense.changes.rawValue],
                                     same: count[QiraatSense.same.rawValue], unmarked: count[QiraatSense.unmarked.rawValue])
            }
            .sorted { ($0.total, $1.voice.index) > ($1.total, $0.voice.index) }
    }

    /// Everyone who shares the largest or the smallest of a figure: Hamzah's two narrators read the table alike.
    static func holders(_ partings: [QiraatParting], of figure: KeyPath<QiraatParting, Int>, most: Bool) -> (tags: [String], count: Int)? {
        let figures = partings.map { $0[keyPath: figure] }
        guard let end = most ? figures.max() : figures.min() else { return nil }
        return (partings.filter { $0[keyPath: figure] == end }.map(\.voice.tag), end)
    }
}

/// The readings one imam has to himself among the ten, his narrators together or one of them alone.
struct QiraatLoneReadings: Identifiable {
    let imam: QiraatRoster.Imam
    let changes: Int
    let others: Int

    var id: String { imam.id }
    var total: Int { changes + others }

    static func all(in places: [QiraatWordNumbers.Place]) -> [QiraatLoneReadings] {
        QiraatRoster.imams.map { imam in
            var changes = 0, others = 0
            for place in places {
                let alone = place.aloneReadings(imam: imam.index).count
                if place.sense == .changes { changes += alone } else { others += alone }
            }
            return QiraatLoneReadings(imam: imam, changes: changes, others: others)
        }
        .sorted { ($0.total, $1.imam.index) > ($1.total, $0.imam.index) }
    }
}

// MARK: - The pictures

/// Of a set of places, how many change the meaning and how many do not. A row opens the places it counts.
struct QiraatSenseBlock: View {
    @Environment(\.appearance) private var appearance

    let places: [QiraatWordNumbers.Place]
    var note: String? = nil
    var open: ((QiraatNumbersDoor) -> Void)? = nil
    /// The list a row opens; the whole Quran's by default.
    var list: (QiraatSense) -> QiraatPlaceSet = { .browse(ways: nil, kind: nil, sense: $0) }

    var body: some View {
        let counts = QiraatSense.allCases.map { sense in (sense: sense, count: places.filter { $0.sense == sense }.count) }.filter { $0.count > 0 }
        DataChartBlock(title: String(localized: "Does the meaning change?"), note: note) {
            VStack(alignment: .leading, spacing: 10) {
                DataSplitBar(parts: counts.map {
                    DataSplitBar.Part(id: $0.sense.title, value: Double($0.count), color: Self.color($0.sense, accent: appearance.accent),
                                      spoken: String(localized: "\($0.sense.title), \($0.count) places"))
                })
                VStack(spacing: 0) {
                    ForEach(counts, id: \.sense) { entry in
                        if let open {
                            Button {
                                Settings.shared.hapticFeedback()
                                open(.places(list(entry.sense)))
                            } label: {
                                row(entry.sense, entry.count, opens: true)
                            }
                            .buttonStyle(.plain)
                        } else {
                            row(entry.sense, entry.count, opens: false)
                        }
                    }
                }
            }
        }
    }

    static func color(_ sense: QiraatSense, accent: Color) -> Color {
        switch sense {
        case .changes: return accent
        case .same: return accent.opacity(0.35)
        case .unmarked: return Color.secondary.opacity(0.35)
        }
    }

    private func row(_ sense: QiraatSense, _ count: Int, opens: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(Self.color(sense, accent: appearance.accent)).frame(width: 9, height: 9)
                .accessibilityHidden(true)
            Text(sense.title)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(count.formatted())
                .font(.subheadline.weight(.semibold).monospacedDigit())
            Text((Double(count) / Double(max(places.count, 1))).formatted(.percent.precision(.fractionLength(0))))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 34, alignment: .trailing)
            if opens {
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Who stands furthest from one riwayah and who nearest, then all nineteen in order.
struct QiraatFurthestBlock: View {
    let tag: String
    let places: [QiraatWordNumbers.Place]
    /// The three answers alone, for a page with a door to the rest.
    var brief = false
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    var body: some View {
        if let voice = QiraatRoster.voice(tag) {
            let partings = QiraatParting.from(voice.index, in: places)
            VStack(alignment: .leading, spacing: 12) {
                answers(voice, partings)
                if !brief {
                    DataStackedRowChart(
                        rows: partings.map { parting in
                            DataStackRow(id: parting.voice.tag, label: parting.voice.fullName,
                                         parts: [Double(parting.same + parting.unmarked), Double(parting.changes)],
                                         spoken: String(localized: "\(parting.total) places, \(parting.changes) of them with another meaning"))
                        },
                        partNames: [QiraatSense.same.title, QiraatSense.changes.title], rowHeight: 26,
                        figure: { Int($0.parts.reduce(0, +)).formatted() },
                        select: open.map { open in
                            { row in
                                guard let other = QiraatRoster.voice(row.id) else { return }
                                open(.places(.part(voice.index, other.index)))
                            }
                        })
                }
            }
        }
    }

    @ViewBuilder
    private func answers(_ voice: QiraatRoster.Voice, _ partings: [QiraatParting]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let far = QiraatParting.holders(partings, of: \.total, most: true), far.count > 0 {
                answer(String(localized: "Most different"), far.tags, String(localized: "\(far.count) places"))
            }
            if let far = QiraatParting.holders(partings, of: \.changes, most: true), far.count > 0 {
                answer(String(localized: "Most different in meaning"), far.tags, String(localized: "\(far.count) places"))
            }
            if let near = QiraatParting.holders(partings, of: \.total, most: false) {
                answer(String(localized: "Closest"), near.tags, String(localized: "\(near.count) places"))
            }
        }
    }

    private func answer(_ title: String, _ tags: [String], _ count: String) -> some View {
        QiraatAnswerRow(title: title, tags: tags, count: count)
    }
}

/// A question's answer in a line: what is asked, who it is, by his pill, and the figure.
struct QiraatAnswerRow: View {
    let title: String
    let tags: [String]
    let count: String
    @Environment(\.appearance) private var appearance

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                // Six who tie are a count, not a list.
                if tags.count > 4 {
                    Text(verbatim: QiraatReaderNames.count(tags))
                        .font(.subheadline.weight(.semibold))
                } else {
                    QiraatReadersFlow(tags: tags, accent: appearance.accent, compact: true, showsBeta: false)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            CountPill(count: 1, countText: count)
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .contain)
    }
}

/// The ten by how many readings each has that no other of them shares.
struct QiraatLoneBlock: View {
    let places: [QiraatWordNumbers.Place]
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    var body: some View {
        let lone = QiraatLoneReadings.all(in: places)
        DataChartBlock(title: String(localized: "Readings no other of the ten shares"), note: note(lone)) {
            DataStackedRowChart(
                rows: lone.map { entry in
                    DataStackRow(id: entry.id, label: entry.imam.name, parts: [Double(entry.others), Double(entry.changes)],
                                 spoken: String(localized: "\(entry.total) places, \(entry.changes) of them with another meaning"))
                },
                partNames: [QiraatSense.same.title, QiraatSense.changes.title], rowHeight: 28,
                figure: { Int($0.parts.reduce(0, +)).formatted() },
                select: open.map { open in
                    { row in
                        guard let imam = QiraatRoster.imams.first(where: { $0.id == row.id }) else { return }
                        open(.places(.aloneImam(imam.index)))
                    }
                })
        }
    }

    private func note(_ lone: [QiraatLoneReadings]) -> String {
        guard let first = lone.first, let last = lone.last else { return "" }
        return String(localized: "\(first.imam.name) is the most on his own, with \(first.total) readings that both his narrators transmit and none of the other nine reads. \(last.imam.name) has \(last.total). To read alone is no weakness: each is mass-transmitted and recited as the Quran.")
    }
}

// MARK: - The page

struct QiraatFurthestView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances
    private let settings = Settings.shared

    @State private var tag: String
    @State private var places = QiraatWordNumbers.ifMade?.places
    @State private var words: QiraatWordCounts?
    @State private var door: QiraatNumbersDoor?

    /// Opens on the riwayah asked for, or the reader's own.
    init(tag: String? = nil) {
        _tag = State(initialValue: Settings.Riwayah.canonicalTag(tag ?? Settings.shared.displayQiraahForArabic ?? ""))
    }

    private var name: String { QiraatRoster.voice(tag)?.fullName ?? "" }

    var body: some View {
        List {
            Group {
                Section {
                    QiraahChoiceRow(title: String(localized: "Beside"), tag: $tag)
                    if let places {
                        DataChartBlock(title: String(localized: "How far each stands from \(name)"),
                                       note: String(localized: "Out of the \(places.count.formatted()) places where the ten part. Tap a name for the places where the two do.")) {
                            QiraatFurthestBlock(tag: tag, places: places) { door = $0 }
                        }
                    }
                } header: {
                    Text("MOST DIFFERENT")
                }

                if let places {
                    Section {
                        QiraatSenseBlock(places: places, note: String(localized: "Every way of a word is the Quran, and where the meanings differ they stand together: neither cancels the other.")) { door = $0 }
                    } header: {
                        Text("THE MEANING")
                    }

                    Section {
                        QiraatLoneBlock(places: places) { door = $0 }
                    } header: {
                        Text("MOST UNIQUE")
                    }
                }

                if let words { textsSection(words) }

                Section {
                    Text("The places, who reads each one how, and whether its meaning changes are from the Quran.com qiraat reference (Quran Foundation). It lists the words the ten read in more than one way. Two it leaves out, at 26:137 and 41:44, are added from Ibn al-Jazari's an-Nashr. A rule that runs through a whole reading, such as a leaned vowel, is not a place of its own there: it is counted from the printed texts above.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("HOW THIS IS MEASURED")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "qiraatExplorer")
        .navigationTitle("Who Differs Most")
        .navigationBarTitleDisplayMode(.inline)
        .openScreen(.qiraatFurthest)
        .pushDestination(item: $door) {
            QiraatNumbersDestination(door: $0)
                .carryingOpenScreens(openScreens.union([.qiraatFurthest]), openScreenInstances)
        }
        .task {
            if places == nil {
                places = await Task.detached(priority: .userInitiated) { QiraatWordNumbers.make().places }.value
            }
            if words == nil {
                words = await Task.detached(priority: .userInitiated) { QiraatWordCounts.shared }.value
            }
        }
    }

    /// The other true count: every word of the printed texts said otherwise than Hafs says it.
    private func textsSection(_ words: QiraatWordCounts) -> some View {
        let said = words.riwayat.sorted { $0.total.said > $1.total.said }
        let form = words.riwayat.max { $0.total.word < $1.total.word }
        return Section {
            DataChartBlock(title: String(localized: "Every word said differently from Hafs"),
                           note: form.map { form in
                               String(localized: "Out of \(words.hafsWords.formatted()) words in the printed texts, with each reader's own rules: a meem joined, a madd held shorter, a hamzah eased. Without the rules, the most words of another form are in \(fullName(form.tag)): \(form.total.word.formatted()).")
                           }) {
                DataRowChart(bars: said.prefix(6).map { riwayah in
                    DataBar(id: riwayah.tag, label: fullName(riwayah.tag), value: Double(riwayah.total.said),
                            spoken: String(localized: "\(riwayah.total.said) words"))
                }, rowHeight: 28)
            }
            NavigationLink {
                LazyDestination { QiraatTextAnalysisView() }
            } label: {
                SettingsRowLabel(title: String(localized: "Riwaayah Statistics"), systemImage: "chart.bar.doc.horizontal",
                                 subtitle: String(localized: "All nineteen beside Hafs, word by word"))
            }
        } header: {
            Text("BY EAR, FROM HAFS")
        }
    }

    private func fullName(_ tag: String) -> String { QiraatRoster.voice(tag)?.fullName ?? tag }
}

/// Riwayah Statistics' own section: who differs most from Hafs by each way of counting, each named, and how
/// many places change the meaning.
struct QiraatFurthestStatsSection: View {
    @State private var places = QiraatWordNumbers.ifMade?.places

    var body: some View {
        Section {
            if let places {
                let partings = QiraatParting.from(QiraatRoster.voice(Settings.Riwayah.hafsTag)?.index ?? 0, in: places)
                let words = zip(QiraatCountNumbers.rowTags, QiraatTextAnalysis.rows).map { (tag: $0, said: $1.byRule + $1.otherForm, form: $1.otherForm) }
                let said = words.max { $0.said < $1.said }
                let form = words.max { $0.form < $1.form }
                VStack(alignment: .leading, spacing: 0) {
                    if let said {
                        answer(String(localized: "Most words said differently"), [said.tag], said.said, String(localized: "words"))
                    }
                    if let form {
                        answer(String(localized: "Most words of another form"), [form.tag], form.form, String(localized: "words"))
                    }
                    if let far = QiraatParting.holders(partings, of: \.total, most: true) {
                        answer(String(localized: "Most places in the readings table"), far.tags, far.count, String(localized: "places"))
                    }
                    if let far = QiraatParting.holders(partings, of: \.changes, most: true) {
                        answer(String(localized: "Most places with another meaning"), far.tags, far.count, String(localized: "places"))
                    }
                }
                Text("The first two count the printed texts word by word, each reader's rules included in the first. The last two count the places the Quran.com reference lists, where a word itself is read another way.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                QiraatSenseBlock(places: places)
            } else {
                Color.clear.frame(height: 220)
            }
            QiraatFurthestDoorRow(tag: Settings.Riwayah.hafsTag)
        } header: {
            Text("WHO DIFFERS MOST FROM HAFS")
        }
        .task {
            guard places == nil else { return }
            places = await Task.detached(priority: .userInitiated) { QiraatWordNumbers.make().places }.value
        }
    }

    private func answer(_ title: String, _ tags: [String], _ count: Int, _ unit: String) -> some View {
        QiraatAnswerRow(title: title, tags: tags, count: "\(count.formatted()) \(unit)")
    }
}

/// Who counts the ayahs by one of the counting traditions, on Riwayah Statistics: their pills, and the
/// total of each where two of them print it differently.
struct QiraatCountersRow: View {
    /// The tradition's own total (`QiraatTextAnalysis.countingTraditions`).
    let count: Int
    let accent: Color

    /// The readers of each tradition by the total their prints come to. Abu Jafar counts by the earlier Madinan
    /// less three ayahs, and Rawh by the Basran with two more (the notes at `countingTraditions`).
    static func groups(_ count: Int) -> [(total: Int, tags: [String])] {
        let R = Settings.Riwayah.self
        switch count {
        case 6217: return [(6217, [R.duri, R.susi]), (6214, [R.ibnWardan, R.ibnJammaz])]
        case 6214: return [(6214, [R.qaloon, R.warsh])]
        case 6204: return [(6204, [R.ruways]), (6206, [R.rawh])]
        default:
            return [(count, zip(QiraatCountNumbers.rowTags, QiraatTextAnalysis.rows).filter { $0.1.ayahs == count }.map(\.0))]
        }
    }

    var body: some View {
        let groups = Self.groups(count)
        VStack(alignment: .leading, spacing: 6) {
            ForEach(groups, id: \.total) { group in
                if groups.count == 1 {
                    QiraatReadersFlow(tags: group.tags, accent: accent, compact: true, showsBeta: false)
                } else {
                    QiraatLabelledReaders(Text(verbatim: group.total.formatted()).foregroundColor(.secondary), tags: group.tags, accent: accent, column: 46)
                }
            }
        }
    }
}

/// The door to the page, with the answer on it: who is furthest from the riwayah in hand.
struct QiraatFurthestDoorRow: View {
    var tag: String? = nil

    @State private var places = QiraatWordNumbers.ifMade?.places

    private var shown: String { Settings.Riwayah.canonicalTag(tag ?? Settings.shared.displayQiraahForArabic ?? "") }

    private var caption: String {
        guard let places, let voice = QiraatRoster.voice(shown),
              let far = QiraatParting.holders(QiraatParting.from(voice.index, in: places), of: \.total, most: true), far.count > 0
        else { return String(localized: "How far each riwayah stands from another, and in how many meanings") }
        return String(localized: "Most different from \(voice.fullName): \(QiraatRoster.readers(far.tags))")
    }

    var body: some View {
        OpenScreenLink(screen: .qiraatFurthest) {
            QiraatFurthestView(tag: shown)
        } label: {
            QiraatDoorRow(systemImage: "arrow.left.and.right", title: String(localized: "Who Differs Most"), subtitle: caption)
        }
        .task {
            guard places == nil else { return }
            places = await Task.detached(priority: .utility) { QiraatWordNumbers.make().places }.value
        }
    }
}
#endif
