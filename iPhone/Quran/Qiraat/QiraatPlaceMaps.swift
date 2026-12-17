#if os(iOS)
import SwiftUI

// The Qiraat Explorer's ways to another place, drawn (Abu, 2026-12-15): the surah as a square for each
// ayah, the 114 surahs as a skyline, and the places sorted by what changes in the word. Each is also the
// way there: a tap goes. And, for Compare Two, how often the pair agrees among all 190 pairs of the twenty,
// and the Companions behind the two imams.
//
// The squares and the skyline count from the place index the bottom bar steps by, so they agree with it.
// What changes is the readings table's (`QiraatWordNumbers`), kept to the ayahs the index shows.

/// Something counted off the main thread, again whenever `key` changes. The last count stays up while the
/// next one is made, and nothing is drawn as nil before the first.
struct QiraatCounted<Value, Content: View>: View {
    let key: String
    let make: @Sendable () -> Value
    @ViewBuilder let content: (Value?) -> Content

    @State private var value: Value?
    @State private var made: String?

    var body: some View {
        OneRow { content(value) }
            .task(id: key) {
                guard made != key else { return }
                let counted = await Task.detached(priority: .userInitiated) { [make] in make() }.value
                guard !Task.isCancelled else { return }
                value = counted
                made = key
            }
    }
}

// MARK: - The surah, ayah by ayah

struct QiraatSurahMosaic: View {
    let surah: Int
    /// How many riwayat differ at each ayah, the first ayah first.
    let differing: [Int]
    /// How many are compared (1 in Compare Two, where an ayah either parts them or does not).
    let compared: Int
    /// What an ayah none of them parts at is called, as the tier counts it.
    let alike: String
    let current: Int
    let accent: Color
    let go: (Int) -> Void

    fileprivate struct Plot: Equatable {
        let width: CGFloat
        let columns: Int
        let rows: Int
        let cell: CGFloat

        init(_ count: Int, width: CGFloat) {
            self.width = width
            // As large as the surah lets them be: forty points at most, and never past 300 points of height.
            var columns = max(Int((width / 40).rounded(.up)), 1)
            while CGFloat((count + columns - 1) / columns) * (width / CGFloat(columns)) > 300 { columns += 1 }
            self.columns = columns
            rows = max((count + columns - 1) / columns, 1)
            cell = width / CGFloat(columns)
        }

        var height: CGFloat { CGFloat(rows) * cell }

        func rect(_ index: Int) -> CGRect {
            let column = AppLanguage.isRightToLeft ? columns - 1 - index % columns : index % columns
            return CGRect(x: CGFloat(column) * cell, y: CGFloat(index / columns) * cell, width: cell, height: cell)
                .insetBy(dx: min(cell * 0.06, 1.5), dy: min(cell * 0.06, 1.5))
        }

        func index(_ point: CGPoint, count: Int) -> Int? {
            let along = min(max(Int(point.x / cell), 0), columns - 1)
            let index = min(max(Int(point.y / cell), 0), rows - 1) * columns + (AppLanguage.isRightToLeft ? columns - 1 - along : along)
            return index < count ? index : nil
        }
    }

    var body: some View {
        HeightFromWidth(height: { Plot(differing.count, width: max($0, 1)).height }) {
            ScrubPicture(
                ink: { size in
                    QiraatSurahMosaicInk(differing: differing, compared: compared, accent: accent, plot: Plot(differing.count, width: max(size.width, 1))).equatable()
                },
                find: { point, size -> Int? in Plot(differing.count, width: max(size.width, 1)).index(point, count: differing.count) },
                mark: { spot, size in
                    let plot = Plot(differing.count, width: max(size.width, 1))
                    ZStack {
                        if differing.indices.contains(current - 1) { ring(current - 1, plot, width: 2.4) }
                        if let spot { ring(spot, plot, width: 1.4) }
                    }
                    .allowsHitTesting(false)
                },
                anchor: { spot, size in
                    let box = Plot(differing.count, width: max(size.width, 1)).rect(spot)
                    return CGPoint(x: box.midX, y: box.minY)
                },
                callout: { spot in
                    DataCallout("\(QiraatPrintNumbers.surahName(surah)) \("\(surah):\(spot + 1)".localizedDigits)",
                                value: differing[spot] > 0 ? String(localized: "Read differently") : alike)
                },
                tap: { spot in go(spot + 1) }
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityValue(String(localized: "Read differently") + ": "
                            + differing.indices.filter { differing[$0] > 0 }.map { "\($0 + 1)".localizedDigits }.joined(separator: ", "))
    }

    private func ring(_ index: Int, _ plot: Plot, width: CGFloat) -> some View {
        Path(roundedRect: plot.rect(index).insetBy(dx: -0.5, dy: -0.5), cornerRadius: min(plot.cell * 0.24, 8), style: .continuous)
            .stroke(Color.primary, lineWidth: width)
    }
}

private struct QiraatSurahMosaicInk: View, Equatable {
    let differing: [Int]
    let compared: Int
    let accent: Color
    let plot: QiraatSurahMosaic.Plot

    var body: some View {
        Canvas { context, _ in
            for (index, count) in differing.enumerated() {
                let box = plot.rect(index)
                let shape = Path(roundedRect: box, cornerRadius: min(plot.cell * 0.22, 7), style: .continuous)
                let share = Double(count) / Double(max(compared, 1))
                context.fill(shape, with: .color(count == 0 ? .primary.opacity(0.07) : accent.opacity(0.22 + 0.63 * share.squareRoot())))
                if plot.cell >= 24 {
                    context.inkLabel("\(index + 1)".localizedDigits, at: CGPoint(x: box.midX, y: box.midY), anchor: .center, size: min(plot.cell * 0.36, 13),
                                     weight: count == 0 ? .regular : .semibold, color: count == 0 ? .secondary : .primary)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The 114 surahs

struct QiraatSurahSkyline: View {
    /// Ayahs read differently in each surah.
    let counts: [Int]
    let current: Int
    let accent: Color
    let go: (Int) -> Void

    private static let foot: CGFloat = 16
    fileprivate static let height: CGFloat = 120

    static func share(_ counts: [Int], _ surah: Int) -> Double {
        Double(counts[surah]) / Double(max(ScriptureCitations.ayahCounts[surah], 1))
    }

    private static func x(_ surah: Int, _ width: CGFloat) -> CGFloat {
        let along = (CGFloat(surah) + 0.5) * width / 114
        return AppLanguage.isRightToLeft ? width - along : along
    }

    private static func top(_ share: Double) -> CGFloat { (height - foot) * CGFloat(1 - share * 0.94) }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatSurahSkylineInk(counts: counts, accent: accent, width: size.width, foot: Self.foot).equatable() },
            find: { point, size -> Int? in
                let along = AppLanguage.isRightToLeft ? size.width - point.x : point.x
                return min(max(Int(along / max(size.width, 1) * 114), 0), 113)
            },
            mark: { spot, size in
                ZStack {
                    tower(current - 1, size, width: max(size.width / 114 - 0.6, 2), color: .primary)
                    if let spot { tower(spot, size, width: max(size.width / 114, 3), color: accent) }
                }
                .allowsHitTesting(false)
            },
            anchor: { spot, size in CGPoint(x: Self.x(spot, size.width), y: Self.top(Self.share(counts, spot))) },
            callout: { spot in
                DataCallout("\((spot + 1).formatted()). \(QiraatPrintNumbers.surahName(spot + 1))", value: counts[spot] == 0
                            ? String(localized: "qiraat.sameThroughout", defaultValue: "Read the same throughout") : String(localized: "\(counts[spot]) of \(ScriptureCitations.ayahCounts[spot]) ayahs"))
            },
            tap: { spot in go(spot + 1) }
        )
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(counts.indices.map { "\(QiraatPrintNumbers.surahName($0 + 1)): \(counts[$0])" }.joined(separator: ", "))
    }

    private func tower(_ surah: Int, _ size: CGSize, width: CGFloat, color: Color) -> some View {
        let top = Self.top(Self.share(counts, surah)), floor = Self.height - Self.foot
        return RoundedRectangle(cornerRadius: 1)
            .fill(color)
            .frame(width: width, height: max(floor - top, 2))
            .position(x: Self.x(surah, size.width), y: (top + floor) / 2)
    }
}

private struct QiraatSurahSkylineInk: View, Equatable {
    let counts: [Int]
    let accent: Color
    let width: CGFloat
    let foot: CGFloat

    var body: some View {
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            let floor = size.height - foot, step = size.width / 114
            for surah in 0..<114 {
                let share = QiraatSurahSkyline.share(counts, surah)
                let high = max(floor * CGFloat(share) * 0.94, share > 0 ? 2 : 0.8)
                let x = rightToLeft ? size.width - CGFloat(surah + 1) * step : CGFloat(surah) * step
                context.fill(Path(roundedRect: CGRect(x: x + 0.3, y: floor - high, width: max(step - 0.6, 0.8), height: high), cornerRadius: 1),
                             with: .color(share > 0 ? accent.opacity(0.6) : .primary.opacity(0.2)))
            }
            for surah in [1, 20, 40, 60, 80, 100, 114] {
                let along = (CGFloat(surah) - 0.5) * step
                let x = rightToLeft ? size.width - along : along
                let edge: UnitPoint = surah == 1 ? (rightToLeft ? .trailing : .leading) : surah == 114 ? (rightToLeft ? .leading : .trailing) : .center
                context.inkLabel("\(surah)".localizedDigits, at: CGPoint(x: edge == .leading ? 0 : edge == .trailing ? size.width : x, y: size.height - 5),
                                 anchor: edge, size: 9)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Ayahs read differently in each of the 114 surahs, counted off the main thread from the bundled index.
enum QiraatSurahCounts {
    static func make(tags: [String], everyDifference: Bool) -> [Int] {
        let store = QiraatPlacesStore.shared
        return (1...114).map { surah in
            var ayahs = Set<Int>()
            for tag in tags {
                for (ayah, words) in store.placesOffMain(surah: surah, tag: tag) where QiraatPlacesStore.counts(words, everyDifference: everyDifference) {
                    ayahs.insert(ayah)
                }
            }
            return ayahs.count
        }
    }
}

// MARK: - By what changes

/// The ayahs where the riwayat on the screen part, by what changes in the word.
struct QiraatKindPlaces {
    /// Ayahs numbered through the whole Quran (`QiraatPrintNumbers.place`), ascending.
    let ayahs: [QiraatChangeKind: [Int]]

    /// The first of them after an ayah, or the first of all once the last is behind.
    func next(_ kind: QiraatChangeKind, after ayah: Int) -> Int? {
        let ayahs = ayahs[kind] ?? []
        return ayahs.first { $0 > ayah } ?? ayahs.first
    }

    /// `tags`: every riwayah shown, Hafs included. `pair`: kept to where the two read a word differently.
    static func make(tags: [String], pair: Bool, everyDifference: Bool) -> QiraatKindPlaces {
        let numbers = QiraatWordNumbers.make()
        let voices = tags.compactMap { QiraatRoster.voice($0)?.index }
        // Kept to what the page itself shows as read differently, so a tap never lands on "read alike":
        // two riwayat neither of which is Hafs have no index of their own, and are the table's alone.
        var shown: Set<Int>?
        if !pair || tags.contains("") {
            var ayahs = Set<Int>()
            for tag in tags where !tag.isEmpty {
                for surah in 1...114 {
                    let start = QiraatPrintNumbers.surahStarts[surah - 1]
                    for (ayah, words) in QiraatPlacesStore.shared.placesOffMain(surah: surah, tag: tag)
                    where QiraatPlacesStore.counts(words, everyDifference: everyDifference) { ayahs.insert(start + ayah - 1) }
                }
            }
            shown = ayahs
        }
        var found: [QiraatChangeKind: Set<Int>] = [:]
        for place in numbers.places {
            let ayah = QiraatPrintNumbers.surahStarts[place.surah - 1] + place.ayah - 1
            if let shown, !shown.contains(ayah) { continue }
            let masks = voices.map { place.masks[$0] }.filter { $0 != 0 }
            if pair { guard masks.count == 2, masks[0] & masks[1] == 0 else { continue } }
            let read = masks.reduce(0, |)
            let texts = place.readings.indices.filter { read & (1 << UInt16($0)) != 0 }.map { place.readings[$0] }
            guard texts.count > 1 else { continue }
            found[texts.count == place.readings.count ? place.kind : .between(texts), default: []].insert(ayah)
        }
        return QiraatKindPlaces(ayahs: found.mapValues { $0.sorted() })
    }
}

/// A door for each thing that can change in a word: how many ayahs it changes in, and the next of them.
struct QiraatKindDoors: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let places: QiraatKindPlaces?
    /// The ayah on the screen, numbered through the whole Quran.
    let current: Int
    let accent: Color
    let go: (Int) -> Void

    /// Two letters that show the change, the second in the accent.
    private static func sample(_ kind: QiraatChangeKind) -> (String, String) {
        switch kind {
        case .vowel: return ("بَ", "بِ")
        case .dots: return ("يَـ", "تَـ")
        case .doubling: return ("بَ", "بَّ")
        case .alef: return ("مَ", "مَا")
        case .letter: return ("و", "ف")
        case .hamzah: return ("مُو", "مُؤ")
        }
    }

    var body: some View {
        SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 2, spacing: 8, alignment: .top) {
            ForEach(QiraatChangeKind.allCases) { kind in
                tile(kind)
            }
        }
    }

    private func tile(_ kind: QiraatChangeKind) -> some View {
        let count = places?.ayahs[kind]?.count
        let next = places?.next(kind, after: current).map(QiraatPrintNumbers.place)
        let sample = Self.sample(kind)
        return Button {
            guard let next = places?.next(kind, after: current) else { return }
            Settings.shared.hapticFeedback()
            go(next)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(kind.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    HStack(spacing: 8) {
                        Text(verbatim: sample.0).foregroundColor(.secondary)
                        Text(verbatim: sample.1).foregroundColor(accent)
                    }
                    .font(.custom(Settings.hafsUthmaniFontName, size: 19, relativeTo: .subheadline))
                    .arabicFontDesign(custom: true)
                    .environment(\.layoutDirection, .rightToLeft)
                    .accessibilityHidden(true)
                }
                Text(count.map { String(localized: "\($0) ayahs") } ?? " ")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Text(next.map { String(localized: "Next: \("\($0.surah):\($0.ayah)".localizedDigits)") } ?? " ")
                    if next != nil {
                        Image(systemName: "arrow.forward").font(.caption2.weight(.bold)).accessibilityHidden(true)
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundColor(accent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(11)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.06)))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(next == nil)
        .opacity(places != nil && next == nil ? 0.5 : 1)
    }
}

// MARK: - Two among the 190 pairs

/// Every pair of the twenty as a dot, further along the more of the places the two read alike, with this
/// pair marked. Two narrators of one imam wear his city's colour.
struct QiraatPairDots: View {
    let numbers: QiraatWordNumbers
    let a: Int
    let b: Int
    let accent: Color
    let go: (Int, Int) -> Void

    struct Pair: Hashable {
        let a: Int
        let b: Int
    }

    struct Dot: Equatable {
        let pair: Pair
        let share: Double
        /// Its place in its column, from the floor up.
        let level: Int
        let column: Int
    }

    static let columns = 46
    private static let foot: CGFloat = 18
    private static let head: CGFloat = 22

    /// The dots in columns by share, the closest pairs last.
    static func dots(_ numbers: QiraatWordNumbers) -> (dots: [Dot], least: Double) {
        var pairs: [(pair: Pair, share: Double)] = []
        for a in QiraatRoster.voices.indices {
            for b in QiraatRoster.voices.indices where b > a { pairs.append((Pair(a: a, b: b), numbers.share(a, b))) }
        }
        pairs.sort { $0.share < $1.share }
        let least = ((pairs.first?.share ?? 0) * 20).rounded(.down) / 20
        var levels: [Int: Int] = [:]
        let dots = pairs.map { entry -> Dot in
            let column = min(Int((entry.share - least) / max(1 - least, 0.01) * Double(columns)), columns - 1)
            defer { levels[column, default: 0] += 1 }
            return Dot(pair: entry.pair, share: entry.share, level: levels[column, default: 0], column: column)
        }
        return (dots, least)
    }

    private static func center(_ dot: Dot, _ size: CGSize, most: Int) -> CGPoint {
        let step = size.width / CGFloat(columns)
        let along = (CGFloat(dot.column) + 0.5) * step
        let rise = min(step, (size.height - foot - head) / CGFloat(max(most, 1)))
        return CGPoint(x: AppLanguage.isRightToLeft ? size.width - along : along, y: size.height - foot - (CGFloat(dot.level) + 0.5) * rise)
    }

    var body: some View {
        let laid = Self.dots(numbers)
        let most = (laid.dots.map(\.level).max() ?? 0) + 1
        let mine = laid.dots.firstIndex { $0.pair == Pair(a: min(a, b), b: max(a, b)) }
        ScrubPicture(
            ink: { size in
                QiraatPairDotsInk(dots: laid.dots, least: laid.least, centers: laid.dots.map { Self.center($0, size, most: most) },
                                  radius: min(size.width / CGFloat(Self.columns), 9) * 0.42, mine: mine, foot: Self.foot, accent: accent).equatable()
            },
            find: { point, size -> Int? in
                laid.dots.indices.min { near(laid.dots[$0], point, size, most) < near(laid.dots[$1], point, size, most) }
            },
            mark: { spot, size in
                if let spot {
                    Circle().stroke(Color.primary, lineWidth: 2).frame(width: 13, height: 13)
                        .position(Self.center(laid.dots[spot], size, most: most))
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let at = Self.center(laid.dots[spot], size, most: most)
                return CGPoint(x: at.x, y: at.y - 6)
            },
            callout: { spot in
                let dot = laid.dots[spot]
                return DataCallout(QiraatRoster.readers([dot.pair.a, dot.pair.b].map { QiraatRoster.voices[$0].tag }), lines: [
                    DataCallout.Line(label: String(localized: "Read alike"), value: dot.share.formatted(.percent.precision(.fractionLength(0)))),
                ])
            },
            tap: { spot in go(laid.dots[spot].pair.a, laid.dots[spot].pair.b) }
        )
        .frame(height: 150)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(mine.map { laid.dots[$0].share.formatted(.percent.precision(.fractionLength(0))) } ?? "")
    }

    private func near(_ dot: Dot, _ point: CGPoint, _ size: CGSize, _ most: Int) -> CGFloat {
        let at = Self.center(dot, size, most: most)
        return (at.x - point.x) * (at.x - point.x) + (at.y - point.y) * (at.y - point.y)
    }
}

private struct QiraatPairDotsInk: View, Equatable {
    let dots: [QiraatPairDots.Dot]
    let least: Double
    let centers: [CGPoint]
    let radius: CGFloat
    let mine: Int?
    let foot: CGFloat
    let accent: Color

    var body: some View {
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            let floor = size.height - foot + 2
            var line = Path()
            line.move(to: CGPoint(x: 0, y: floor))
            line.addLine(to: CGPoint(x: size.width, y: floor))
            context.stroke(line, with: .color(.primary.opacity(0.18)), lineWidth: 0.5)
            for step in 0...2 {
                let share = least + (1 - least) * Double(step) / 2
                let x = size.width * CGFloat(step) / 2
                let at = rightToLeft ? size.width - x : x
                context.inkLabel(share.formatted(.percent.precision(.fractionLength(0))), at: CGPoint(x: at, y: size.height - 6),
                                 anchor: step == 1 ? .center : (step == 0) != rightToLeft ? .leading : .trailing, size: 9)
            }
            for (index, dot) in dots.enumerated() {
                let first = QiraatRoster.voices[dot.pair.a], second = QiraatRoster.voices[dot.pair.b]
                let box = CGRect(x: centers[index].x - radius, y: centers[index].y - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: box), with: .color(first.imam == second.imam ? first.color : .primary.opacity(0.22)))
            }
            guard let mine else { return }
            // This pair: a ring of the accent round its dot and a stem up to its figure.
            let at = centers[mine]
            var stem = Path()
            stem.move(to: CGPoint(x: at.x, y: at.y - radius - 3))
            stem.addLine(to: CGPoint(x: at.x, y: 16))
            context.stroke(stem, with: .color(accent), lineWidth: 1.5)
            context.fill(Path(ellipseIn: CGRect(x: at.x - radius - 2.5, y: at.y - radius - 2.5, width: radius * 2 + 5, height: radius * 2 + 5)), with: .color(accent))
            let figure = dots[mine].share.formatted(.percent.precision(.fractionLength(0)))
            let anchor: UnitPoint = at.x < 22 ? .leading : at.x > size.width - 22 ? .trailing : .center
            context.inkLabel(figure, at: CGPoint(x: anchor == .leading ? 0 : anchor == .trailing ? size.width : at.x, y: 7), anchor: anchor, size: 12,
                             weight: .bold, color: .primary)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Where two chains meet

/// The Companions behind two imams, the ones behind both in the middle of the column.
struct QiraatPairChains: View {
    let first: QiraatRoster.Imam
    let second: QiraatRoster.Imam

    struct Link: Equatable {
        let name: String
        let first: Bool
        let second: Bool
    }

    static func links(_ first: QiraatRoster.Imam, _ second: QiraatRoster.Imam) -> [Link] {
        let one = QiraatIsnad.imamChains[first.id]?.companions ?? [], two = QiraatIsnad.imamChains[second.id]?.companions ?? []
        let links = QiraatCompanionRibbons.companions.compactMap { companion -> Link? in
            let link = Link(name: QiraatCompanionRibbons.name(companion), first: one.contains(companion), second: two.contains(companion))
            return link.first || link.second ? link : nil
        }
        return links.filter { !$0.second } + links.filter { $0.first && $0.second } + links.filter { !$0.first }
    }

    @ScaledMetric(relativeTo: .footnote) private var scaled: CGFloat = 1
    private var scale: CGFloat { min(max(scaled, 1), 1.4) }

    var body: some View {
        let links = Self.links(first, second)
        QiraatPairChainsInk(first: first, second: second, links: links, scale: scale)
            .equatable()
            .frame(height: CGFloat(links.count) * 24 * scale + 8)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityValue(links.filter { $0.first && $0.second }.map(\.name).formatted(.list(type: .and)))
    }
}

private struct QiraatPairChainsInk: View, Equatable {
    let first: QiraatRoster.Imam
    let second: QiraatRoster.Imam
    let links: [QiraatPairChains.Link]
    let scale: CGFloat

    var body: some View {
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            let middle = size.width / 2, line = 24 * scale
            let names = links.map { link in
                context.fitted(link.name, size: 11.5 * scale, weight: link.first && link.second ? .semibold : .regular,
                               color: link.first && link.second ? .primary : .secondary, width: size.width * 0.34)
            }
            let half = (names.map(\.size.width).max() ?? 0) / 2 + 10
            for (imam, starts) in [(first, true), (second, false)] {
                let left = starts != rightToLeft
                let from = CGPoint(x: left ? 10 : size.width - 10, y: size.height / 2)
                for (index, link) in links.enumerated() where starts ? link.first : link.second {
                    let to = CGPoint(x: left ? middle - half : middle + half, y: 4 + (CGFloat(index) + 0.5) * line)
                    let bend = (from.x + to.x) / 2
                    var path = Path()
                    path.move(to: from)
                    path.addCurve(to: to, control1: CGPoint(x: bend, y: from.y), control2: CGPoint(x: bend, y: to.y))
                    let both = link.first && link.second
                    context.stroke(path, with: .color(imam.color.opacity(both ? 1 : 0.4)), style: StrokeStyle(lineWidth: both ? 2.6 : 1.4, lineCap: .round))
                    if both { context.fill(Path(ellipseIn: CGRect(x: to.x - 3.5, y: to.y - 3.5, width: 7, height: 7)), with: .color(imam.color)) }
                }
                context.fill(Path(ellipseIn: CGRect(x: from.x - 7, y: from.y - 7, width: 14, height: 14)), with: .color(imam.color))
                let name = context.fitted(imam.name, size: 12 * scale, weight: .semibold, color: .primary, width: size.width * 0.28)
                context.draw(name.text, at: CGPoint(x: left ? 0 : size.width, y: from.y - 11 - name.size.height / 2), anchor: left ? .leading : .trailing)
            }
            for (index, name) in names.enumerated() {
                context.draw(name.text, at: CGPoint(x: middle, y: 4 + (CGFloat(index) + 0.5) * line), anchor: .center)
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
