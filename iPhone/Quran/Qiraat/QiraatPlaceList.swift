#if os(iOS)
import SwiftUI

// The places behind a figure of Qiraat Stats, as a list to read (Abu, 2026-12-22: "there's so many cool
// things but it's all just viewable from far away like x amount of ayahs have 5 different readings ... but
// let me actually see it like for Hadith we have narrators and I can still see all of that stuff").
//
// Hadith Stats opens the hadiths a bar counts (`HadithGradeListView`, `HadithClassView`); this is the same
// for the readings. A picture's count opens the places it counted (`QiraatPlaceSet`), surah by surah, each
// with every way it is read and who reads it so, and a place opens in the Qiraat Explorer. Opened whole,
// from the door under the first picture of Words, the list has two filters of its own: how many ways, and
// what changes.
//
// The Explorer has a door to it too (Abu, 2026-12-23: "Have every place in a list be openable in qiraat
// explorer"). There a tapped place goes back to that Explorer, now at the place, rather than pushing a
// second one, and the list opens again where it was left (`QiraatPlaceListSpot`).
//
// The surahs are the sections (114 at most): a section for every place would be 1,636 of them, and a List
// lays its sections out at the square of their number.

/// Where the Explorer's list was left: its filters and the place taken from it.
struct QiraatPlaceListSpot: Equatable {
    let set: QiraatPlaceSet
    let place: Int
}

struct QiraatPlaceListView: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.pageOpening) private var pageOpening

    private let start: QiraatPlaceSet
    /// The Explorer's own way to a place; nil pushes an Explorer.
    private var pick: ((QiraatWordNumbers.Place, QiraatPlaceListSpot) -> Void)?
    /// The row it opens on.
    private var spot: Int?

    @Environment(\.appearance) private var appearance
    /// Handed on to the Explorer, whose Stats door is greyed while Qiraat Stats is open behind.
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances
    private let settings = Settings.shared

    @State private var numbers = QiraatWordNumbers.ifMade
    @State private var ways: Int?
    @State private var kind: QiraatChangeKind?
    @State private var sense: QiraatSense?
    @State private var door: QiraatNumbersDoor?

    init(_ set: QiraatPlaceSet, at spot: Int? = nil, pick: ((QiraatWordNumbers.Place, QiraatPlaceListSpot) -> Void)? = nil) {
        start = set
        self.spot = spot
        self.pick = pick
        if case let .browse(ways, kind, sense) = set {
            _ways = State(initialValue: ways)
            _kind = State(initialValue: kind)
            _sense = State(initialValue: sense)
        }
    }

    /// The set shown: the one asked for, or the whole list held to its three filters.
    private var set: QiraatPlaceSet {
        if case .browse = start { return .browse(ways: ways, kind: kind, sense: sense) }
        return start
    }

    private var browses: Bool {
        if case .browse = start { return true }
        return false
    }

    /// A surah's places, in the mushaf's order.
    private struct SurahPlaces: Identifiable {
        let id: Int
        var places: [QiraatWordNumbers.Place]
    }

    private static func groups(_ places: [QiraatWordNumbers.Place]) -> [SurahPlaces] {
        var groups: [SurahPlaces] = []
        for place in places {
            if groups.last?.id == place.surah {
                groups[groups.count - 1].places.append(place)
            } else {
                groups.append(SurahPlaces(id: place.surah, places: [place]))
            }
        }
        return groups
    }

    private static func rowID(_ place: Int) -> String { "place-\(place)" }

    var body: some View {
        ScrollViewReader { proxy in
        List {
            if let numbers {
                let set = set
                let places = set.places(in: numbers)
                Group {
                    summary(numbers, places)
                    ForEach(Self.groups(places)) { group in
                        Section {
                            ForEach(group.places) { place in
                                Button {
                                    open(place)
                                } label: {
                                    QiraatPlaceRow(place: place, marked: set.marked(in: place), accent: appearance.accent,
                                                   fontName: settings.quranArabicFontName(for: nil))
                                        .equatable()
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .id(Self.rowID(place.id))
                            }
                        } header: {
                            SectionPillHeader(title: QiraatPrintNumbers.surahName(group.id).localizedUppercase, count: group.places.count)
                        }
                    }
                }
                .themedListRowBackground()
            }
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "qiraatExplorer")
        .navigationTitle(start.title)
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $door) {
            QiraatNumbersDestination(door: $0)
                .carryingOpenScreens(openScreens, openScreenInstances)
        }
        .task {
            if numbers == nil {
                numbers = await Task.detached(priority: .userInitiated) { QiraatWordNumbers.make() }.value
                // The rows are in the List before it is asked to scroll among them.
                if spot != nil { try? await Task.sleep(nanoseconds: 80_000_000) }
            }
            if let spot { pageOpening.whenBuilt { proxy.scrollTo(Self.rowID(spot), anchor: .center) } }
        }
        }
    }

    private func open(_ place: QiraatWordNumbers.Place) {
        settings.hapticFeedback()
        if let pick {
            pick(place, QiraatPlaceListSpot(set: set, place: place.id))
        } else if case let .part(a, b) = start {
            door = .pair(QiraatRoster.voices[a].tag, QiraatRoster.voices[b].tag, surah: place.surah, ayah: place.ayah)
        } else {
            door = .place(surah: place.surah, ayah: place.ayah)
        }
    }

    // MARK: What the list is

    /// What the list holds and how much of it, and the whole list's three filters.
    @ViewBuilder
    private func summary(_ numbers: QiraatWordNumbers, _ places: [QiraatWordNumbers.Place]) -> some View {
        Section {
            Text(start.note(numbers).localizedDigits)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if browses {
                filter(String(localized: "Does the meaning change?"),
                       choices: QiraatSense.allCases.map { (Optional($0), $0.title) },
                       chosen: sense) { sense = $0 }
                filter(String(localized: "How many ways a word is read"),
                       choices: numbers.ways.keys.sorted().map { (Optional($0), String(localized: "\($0) ways")) },
                       chosen: ways) { ways = $0 }
                filter(String(localized: "What changes, place by place"),
                       choices: QiraatChangeKind.allCases.map { (Optional($0), $0.title) },
                       chosen: kind) { kind = $0 }
            }
            if places.isEmpty {
                Text("No place is read this way.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } header: {
            SectionPillHeader(title: String(localized: "qiraat.places", defaultValue: "PLACES"), count: places.count,
                              countText: counted(places))
        }
    }

    /// "1,636 places", and the ayahs they stand in where those are fewer.
    private func counted(_ places: [QiraatWordNumbers.Place]) -> String {
        let ayahs = Set(places.map { $0.surah * 1_000 + $0.ayah }).count
        let count = String(localized: "\(places.count.formatted()) places")
        return ayahs == places.count ? count : count + JoinSeparator.dot + String(localized: "\(ayahs) ayahs")
    }

    /// One filter: what it asks over a row of chips, All first.
    private func filter<Value: Hashable>(_ title: String, choices: [(value: Value?, name: String)], chosen: Value?,
                                         choose: @escaping (Value?) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            FlowLayout(spacing: 6) {
                ForEach(Array(([(value: Value?.none, name: String(localized: "All"))] + choices).enumerated()), id: \.offset) { _, choice in
                    Button {
                        settings.hapticFeedback()
                        choose(choice.value)
                    } label: {
                        Text(choice.name.localizedDigits)
                    }
                    .buttonStyle(.accentChip(filled: chosen == choice.value))
                    .accessibilityAddTraits(chosen == choice.value ? .isSelected : [])
                }
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - One place

/// A place in the list: its ayah and what changes there, then every way it is read, who reads it so as the
/// Explorer's qiraah pills and the twenty beads, and the word across from them. The row is the door, so the
/// pills are only read here; the Explorer, one tap on, opens them.
private struct QiraatPlaceRow: View, Equatable {
    let place: QiraatWordNumbers.Place
    /// The readings set in the accent; nil sets every reading that is not Hafs's.
    let marked: [Int]?
    let accent: Color
    let fontName: String

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.place.id == rhs.place.id && lhs.marked == rhs.marked && lhs.accent == rhs.accent && lhs.fontName == rhs.fontName
    }

    /// Hafs's reading here, where the table names him.
    private var hafs: Int? {
        guard let voice = QiraatRoster.voice(Settings.Riwayah.hafsTag) else { return nil }
        return place.readings.indices.first { place.masks[voice.index] & (1 << UInt16($0)) != 0 }
    }

    var body: some View {
        let hafs = hafs
        let oneMeaning = place.oneMeaning
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: place.reference)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                Text(place.sense == .unmarked ? place.kind.title : place.kind.title + JoinSeparator.dot + place.sense.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            ForEach(place.readings.indices, id: \.self) { index in
                let tags = place.tags(index)
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 5) {
                        QiraatReaderPills(tags: tags, accent: accent)
                        FlowLayout(spacing: 8) {
                            CountPill(count: tags.count, countText: QiraatReaderNames.count(tags))
                            QiraatReaderBeads(tags: tags).equatable()
                        }
                        if oneMeaning == nil, !place.english[index].isEmpty {
                            QiraatMeaningText(place.english[index])
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(verbatim: place.readings[index])
                        .font(.custom(fontName, size: 23))
                        .arabicFontDesign(custom: true)
                        .foregroundColor((marked?.contains(index) ?? (hafs.map { $0 != index } ?? false)) ? accent : .primary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 150, alignment: .trailing)
                        // Wrapped lines keep the right edge (`.trailing` is the left in Arabic).
                        .environment(\.layoutDirection, .leftToRight)
                }
            }
            if let oneMeaning { QiraatMeaningText(QiraatVariantsStore.oneMeaningLine(oneMeaning)) }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Who reads a reading, as the Explorer's qiraah pills (`QiraatReadersFlow`), to be read and not tapped: a
/// qiraah whose riwayat all read it is its imam's name, filled; a riwayah that reads it without its twin
/// keeps its own name, outlined.
struct QiraatReaderPills: View {
    let tags: [String]
    let accent: Color

    var body: some View {
        LeadingChipFlow(spacing: 6) {
            ForEach(QiraatReaderNames.qiraat(tags)) { qiraah in
                Text(qiraah.name)
                    .font(.caption.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(ChipShape(.caption).fill(accent.opacity(qiraah.whole ? 0.12 : 0)))
                    .overlay(ChipShape(.caption).strokeBorder(accent.opacity(qiraah.whole ? 0 : 0.45), lineWidth: 1))
            }
        }
    }
}

/// The door to the whole list, under the first picture of Words.
struct QiraatPlaceListDoorRow: View {
    let count: Int
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            SettingsRowLabel(title: String(localized: "Every Place in a List"), systemImage: "list.bullet.rectangle",
                             subtitle: String(localized: "All \(count.formatted()), surah by surah, with who reads each way"),
                             showsChevron: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Surah by surah

/// How each text counts a surah's ayahs, for the surahs they count differently: what SURAH BY SURAH's
/// tiles show from far away, to read. A row names a count and those who count so, the Kufan count Hafs is
/// printed by first.
struct QiraatSurahCountsView: View {
    /// The surah a tapped tile stood for: the list opens on it.
    var focus: Int? = nil

    @Environment(\.appearance) private var appearance
    @State private var counts: QiraatCountNumbers?

    private struct Row: Identifiable {
        let id: Int
        /// Each count of the surah and who counts so, the most ayahs first.
        let counts: [(ayahs: Int, tags: [String])]
    }

    private static func rows(_ counts: QiraatCountNumbers) -> [Row] {
        counts.range.indices.compactMap { surah -> Row? in
            guard counts.range[surah].lowerBound != counts.range[surah].upperBound else { return nil }
            var groups: [Int: [QiraatCountNumbers.Line]] = [:]
            for line in counts.lines { groups[line.perSurah[surah], default: []].append(line) }
            let listed = groups.keys.sorted(by: >).map { ayahs -> (ayahs: Int, tags: [String]) in
                (ayahs, (groups[ayahs] ?? []).flatMap { $0.voices.map { QiraatRoster.voices[$0].tag } })
            }
            return Row(id: surah + 1, counts: listed)
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                if let counts {
                    let rows = Self.rows(counts)
                    Group {
                        Section {
                            Text(String(localized: "The same words, with the ayahs ended at different places. \(counts.surahsAlike) of the 114 surahs have the same number of ayahs in every text; these are the others.").localizedDigits)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } header: {
                            SectionPillHeader(title: String(localized: "SURAHS"), count: rows.count)
                        }
                        Section {
                            ForEach(rows) { row in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(verbatim: "\(row.id.formatted()). \(QiraatPrintNumbers.surahName(row.id))".interfaceParagraph)
                                        .font(.subheadline.weight(.semibold))
                                    ForEach(row.counts, id: \.ayahs) { count in
                                        QiraatLabelledReaders(Text(verbatim: count.ayahs.formatted()).fontWeight(.semibold), tags: count.tags,
                                                              accent: appearance.accent, font: .subheadline.monospacedDigit(), column: 34)
                                    }
                                }
                                .padding(.vertical, 3)
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                    .themedListRowBackground()
                }
            }
            .applyConditionalListStyle()
            .task {
                guard counts == nil else { return }
                let made = await Task.detached(priority: .userInitiated) { QiraatCountNumbers.make() }.value
                counts = made
                // The rows are in the List before it is asked to scroll among them. The row's id is the
                // ForEach's own (the surah's number), which is what a List scrolls by.
                guard let focus, made.range.indices.contains(focus - 1),
                      made.range[focus - 1].lowerBound != made.range[focus - 1].upperBound else { return }
                try? await Task.sleep(nanoseconds: 80_000_000)
                proxy.scrollTo(focus, anchor: .center)
            }
        }
        .islamPageBar(resource: "qiraatExplorer")
        .navigationTitle(String(localized: "Surah by Surah"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
