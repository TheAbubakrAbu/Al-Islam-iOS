import SwiftUI

#if os(iOS)
// "Your Journal in Pictures" (Abu, 2026-12-16: "artwork graphics diagrams charts ... worship and
// remembrance"): the entries as books on a shelf, the year they were written in, what they are about and
// the surahs they carry. Drawn from the journal on this phone and nothing else.

extension JournalKind {
    /// The kind's own color in every picture.
    var color: Color { DataPalette.categorical(Self.allCases.firstIndex(of: self) ?? 0) }
}

extension JournalEntry {
    /// Words the reader wrote: a template's headings and bullets are not counted.
    var wordCount: Int {
        text.split(whereSeparator: \.isNewline)
            .filter { !$0.hasPrefix("## ") }
            .reduce(0) { $0 + $1.split(whereSeparator: { $0.isWhitespace }).filter { $0 != "-" }.count }
    }
}

// MARK: - The shelf

/// Every entry a book standing on a shelf, the oldest first: as thick as it is long and in its kind's
/// color, a ribbon on the favorites. A tap opens it.
private struct JournalShelf: View {
    let entries: [JournalEntry]
    let open: (String) -> Void
    @Environment(\.layoutDirection) private var direction

    private static let bookHeight: CGFloat = 58
    private static let shelf: CGFloat = 6
    private static let gap: CGFloat = 14

    private static func thickness(_ entry: JournalEntry) -> CGFloat { min(8 + CGFloat(Double(entry.wordCount).squareRoot()) * 1.5, 40) }

    private static func rows(_ entries: [JournalEntry], width: CGFloat) -> [[JournalEntry]] {
        var rows: [[JournalEntry]] = [[]], x: CGFloat = 0
        for entry in entries {
            let wide = thickness(entry) + 2
            if x + wide > width - 8, !(rows.last ?? []).isEmpty { rows.append([]); x = 0 }
            rows[rows.count - 1].append(entry)
            x += wide
        }
        return rows
    }

    var body: some View {
        let byID = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        HeightFromWidth(height: { CGFloat(Self.rows(entries, width: $0).count) * (Self.bookHeight + Self.shelf + Self.gap) - Self.gap }) {
            GeometryReader { geometry in
                let width = geometry.size.width, mirrored = direction == .rightToLeft
                let rows = Self.rows(entries, width: width)
                let spots: [PictureSpot<String>] = rows.enumerated().flatMap { row, books -> [PictureSpot<String>] in
                    var x: CGFloat = 4
                    return books.map { entry in
                        let wide = Self.thickness(entry)
                        defer { x += wide + 2 }
                        return PictureSpot(id: entry.id, frame: CGRect(x: mirrored ? width - x - wide : x, y: CGFloat(row) * (Self.bookHeight + Self.shelf + Self.gap), width: wide, height: Self.bookHeight), corner: 3)
                    }
                }
                ZStack(alignment: .topLeading) {
                    ForEach(rows.indices, id: \.self) { row in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(.systemBrown).opacity(0.55))
                            .frame(width: width, height: Self.shelf)
                            .offset(y: CGFloat(row) * (Self.bookHeight + Self.shelf + Self.gap) + Self.bookHeight)
                    }
                    Canvas { context, _ in
                        for spot in spots {
                            guard let entry = byID[spot.id] else { continue }
                            let spine = Path(roundedRect: spot.frame, cornerRadius: 3)
                            context.fill(spine, with: .color(entry.kind.color))
                            // The two bands of a bound book.
                            for y in [0.14, 0.82] {
                                context.fill(Path(CGRect(x: spot.frame.minX, y: spot.frame.minY + spot.frame.height * CGFloat(y), width: spot.frame.width, height: 2)), with: .color(.white.opacity(0.45)))
                            }
                            if entry.pinned {
                                let ribbon = CGRect(x: spot.frame.midX - 2.5, y: spot.frame.maxY - 4, width: 5, height: 13)
                                var path = Path()
                                path.move(to: ribbon.origin)
                                path.addLine(to: CGPoint(x: ribbon.maxX, y: ribbon.minY))
                                path.addLine(to: CGPoint(x: ribbon.maxX, y: ribbon.maxY))
                                path.addLine(to: CGPoint(x: ribbon.midX, y: ribbon.maxY - 3))
                                path.addLine(to: CGPoint(x: ribbon.minX, y: ribbon.maxY))
                                path.closeSubpath()
                                context.fill(path, with: .color(Color(.systemRed)))
                            }
                        }
                    }
                    .allowsHitTesting(false)
                    PictureScrub<String>(find: { nearestSpot(spots, to: $0, reach: 26) }, callout: { id in
                        byID[id].map { DataCallout($0.headline, value: "\($0.kind.title), \($0.createdAt.formatted(date: .abbreviated, time: .omitted))", color: $0.kind.color) }
                    }, tap: open)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Your entries as books on a shelf"))
        .accessibilityValue(entries.count.formatted())
    }
}

// MARK: - The page

struct JournalPicturesView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var store = JournalStore.shared
    @State private var opened: String?
    /// Places in the Quran the reader left a note on, beside the ones their entries carry.
    let notedSurahs: [Int]
    private let today = Settings.dayKey()

    private var entries: [JournalEntry] {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-journalYear") { return JournalYearSeed.entries }
        #endif
        return store.entries
    }

    var body: some View {
        let entries = entries.sorted { $0.createdAt < $1.createdAt }
        List {
            Group {
                SceneSection(scene: "journalSill")
                if entries.isEmpty {
                    Section {
                        EmptyStateView(message: Text("Every entry becomes a book on your shelf here, with your year of writing beside it."), symbol: "books.vertical", title: Text("Nothing written yet"))
                    }
                } else {
                    sections(entries)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar()
        .navigationTitle(String(localized: "Your Journal in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $opened) { JournalEntryView(entryID: $0) }
    }

    @ViewBuilder
    private func sections(_ entries: [JournalEntry]) -> some View {
        // The words of the squares under them, which are the last year's.
        let year = Set(months(entries).flatMap(\.days).map(\.key))
        let words = entries.reduce(0) { $0 + (year.contains(Settings.dayKey($1.createdAt)) ? $1.wordCount : 0) }
        let kinds = JournalKind.allCases.compactMap { kind -> (String, Color, Int)? in
            let count = entries.filter { $0.kind == kind }.count
            return count > 0 ? (kind.title, kind.color, count) : nil
        }
        Section {
            DataChartBlock(title: String(localized: "Each book as thick as its entry is long"), note: nil) {
                VStack(alignment: .leading, spacing: 14) {
                    JournalShelf(entries: entries) { opened = $0 }
                    FlowLegend(items: kinds)
                }
            }
        } header: {
            ResourceSectionHeader(String(localized: "YOUR SHELF"), icon: "books.vertical")
        }

        Section {
            DataChartBlock(title: String(localized: "\(words.formatted()) words, day by day"), note: nil) {
                YearSquares(months: months(entries), color: appearance.accent, text: { String(localized: "\($0) words") }, today: today) { key in
                    opened = entries.last { Settings.dayKey($0.createdAt) == key }?.id
                }
            }
            DataChartBlock(title: String(localized: "The hours you write in"), note: nil) {
                DayRose(hours: [hours(entries)], parts: [YouPart(name: String(localized: "Entries"), color: appearance.accent)],
                        prayers: WorshipDay.today().prayers.map { DayRose.Prayer(name: $0.name, at: Self.hour($0.time)) }, text: { $0.formatted() })
            }
        } header: {
            ResourceSectionHeader(String(localized: "YOUR YEAR"), icon: "calendar")
        }

        let tags = tally(entries.flatMap(\.tags)), speakers = tally(entries.map(\.speaker).filter { !$0.isEmpty })
        if !tags.isEmpty || !speakers.isEmpty {
            Section {
                if !tags.isEmpty {
                    DataChartBlock(title: String(localized: "Your tags"), note: nil) {
                        DataRowChart(bars: tags.prefix(8).map { DataBar(label: "#" + $0.name, value: Double($0.count), spoken: $0.count.formatted()) }, tint: appearance.accent)
                    }
                }
                if !speakers.isEmpty {
                    DataChartBlock(title: String(localized: "Who you listened to"), note: nil) {
                        DataRowChart(bars: speakers.prefix(8).map { DataBar(label: $0.name, value: Double($0.count), spoken: $0.count.formatted()) }, tint: DataPalette.categorical(2))
                    }
                }
            } header: {
                ResourceSectionHeader(String(localized: "WHAT YOU WRITE ABOUT"), icon: "tag")
            }
        }

        #if HAS_QURAN
        let surahs = bySurah(entries)
        if surahs.contains(where: { $0 > 0 }) {
            Section {
                DataChartBlock(title: String(localized: "The surahs your writing carries"), note: nil) {
                    SurahColumns(values: surahs, color: DataPalette.categorical(3), height: 90, label: String(localized: "The surahs your writing carries")) { index in
                        DataCallout(QuranData.shared.surah(index + 1)?.nameTransliteration ?? "", value: Int(surahs[index]).formatted())
                    }
                }
            } header: {
                ResourceSectionHeader(String(localized: "FROM THE QURAN"), icon: "book.closed")
            }
        }
        #endif
    }

    private static func hour(_ date: Date) -> Double {
        Double(Calendar.current.component(.hour, from: date)) + Double(Calendar.current.component(.minute, from: date)) / 60
    }

    private func hours(_ entries: [JournalEntry]) -> [Int] {
        entries.reduce(into: Array(repeating: 0, count: 24)) { $0[Int(Self.hour($1.createdAt))] += 1 }
    }

    private func tally(_ names: [String]) -> [(name: String, count: Int)] {
        Dictionary(names.map { ($0, 1) }, uniquingKeysWith: +).sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }
    }

    private func bySurah(_ entries: [JournalEntry]) -> [Double] {
        var sums = Array(repeating: 0.0, count: 114)
        let carried = entries.flatMap(\.attachments).filter { $0.kind == .ayah }.compactMap { Int($0.refID.prefix { $0 != ":" }) }
        for surah in carried + notedSurahs where (1 ... 114).contains(surah) { sums[surah - 1] += 1 }
        return sums
    }

    private func months(_ entries: [JournalEntry]) -> [YearSquares.Month] {
        var days: [String: Int] = [:]
        // An entry that is only an ayah kept still marks its day.
        for entry in entries { days[Settings.dayKey(entry.createdAt), default: 0] += max(entry.wordCount, 1) }
        return YearSquares.lastYear(days, today: today)
    }
}

/// Books on a shelf in miniature, for the door on the Journal page.
struct JournalShelfPlate: View {
    private static let books: [(width: CGFloat, color: Int)] = [(7, 0), (5, 2), (10, 1), (6, 4), (8, 2), (5, 5), (11, 3), (7, 0), (6, 6)]

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 1.2) {
                ForEach(Self.books.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1.5).fill(DataPalette.categorical(Self.books[index].color)).frame(width: Self.books[index].width, height: 28)
                }
            }
            RoundedRectangle(cornerRadius: 1).fill(Color(.systemBrown)).frame(height: 3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#if DEBUG
/// `-journalYear`: a year of made-up entries for the pictures alone, never saved.
private enum JournalYearSeed {
    static let entries: [JournalEntry] = {
        var state: UInt64 = 0xA5A5_1234_9E37_79B9
        func roll(_ range: ClosedRange<Int>) -> Int {
            state ^= state << 13; state ^= state >> 7; state ^= state << 17
            return range.lowerBound + Int(state % UInt64(range.upperBound - range.lowerBound + 1))
        }
        let kinds: [JournalKind] = [.khutbah, .khutbah, .study, .study, .reflection, .note, .note, .lecture, .classNotes, .dua]
        let tags = ["tafsir", "gratitude", "patience", "fiqh", "seerah", "arabic"], speakers = ["Sh. Yāsir", "Sh. Yāsir", "Ust. Aḥmad", "Sh. Omar"]
        return (0 ..< 64).map { index in
            let kind = kinds[roll(0 ... 9)]
            var entry = JournalEntry(kind: kind, title: "Entry \(index + 1)")
            entry.text = Array(repeating: "word", count: roll(6 ... 260)).joined(separator: " ")
            entry.tags = roll(0 ... 2) == 0 ? [] : [tags[roll(0 ... 5)]]
            if kind == .khutbah || kind == .lecture { entry.speaker = speakers[roll(0 ... 3)] }
            if roll(0 ... 2) > 0 { entry.attachments = [JournalAttachment(kind: .ayah, refID: "\([2, 2, 3, 14, 18, 18, 36, 55, 67, 94, 112][roll(0 ... 10)]):1", title: "")] }
            entry.pinned = roll(0 ... 11) == 0
            entry.createdAt = Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(-roll(0 ... 330) * 86_400 + [6, 13, 14, 20, 21, 22][roll(0 ... 5)] * 3600))
            return entry
        }
    }()
}
#endif
#endif
