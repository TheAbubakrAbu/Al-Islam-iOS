#if os(iOS)
import SwiftUI

// The words of Qiraat Stats, drawn: the twenty as a night sky where those who read alike stand
// together, every pair of them as a quilt, the 1,636 places as a field of dots by what changes, how many
// ways a word is read, how the twenty divide, who reads alone, and the Quran end to end for each text.
// All of it is `QiraatWordNumbers` and `QiraatPrintNumbers`; a tap opens the place itself.

private func percent(_ share: Double) -> String {
    share.formatted(.percent.precision(.fractionLength(0)))
}

// MARK: - The sky

/// The twenty as stars, placed so that the closer two read, the closer they stand, with a line between
/// those who read alike most. Holding one draws how near every other stands to it.
struct QiraatSky: View {
    let numbers: QiraatWordNumbers
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    /// Two stars are joined where they read alike in at least this share of the places.
    static let joined = 0.76

    static func points(_ sky: [CGPoint], size: CGSize) -> [CGPoint] {
        guard let first = sky.first else { return [] }
        var box = CGRect(origin: first, size: .zero)
        for point in sky { box = box.union(CGRect(origin: point, size: .zero)) }
        let side: CGFloat = 40, top: CGFloat = 26
        let scale = min((size.width - side * 2) / max(box.width, 0.01), (size.height - top * 2) / max(box.height, 0.01))
        let middle = CGPoint(x: box.midX, y: box.midY)
        return sky.map { CGPoint(x: size.width / 2 + ($0.x - middle.x) * scale, y: size.height / 2 + ($0.y - middle.y) * scale) }
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatSkyInk(sky: numbers.sky, pairs: pairs, size: size).equatable() },
            find: { point, size -> Int? in
                let stars = Self.points(numbers.sky, size: size)
                return stars.indices.min { hypot(stars[$0].x - point.x, stars[$0].y - point.y) < hypot(stars[$1].x - point.x, stars[$1].y - point.y) }
            },
            mark: { spot, size in
                if let spot { rays(spot, size: size).allowsHitTesting(false) }
            },
            anchor: { spot, size in
                let stars = Self.points(numbers.sky, size: size)
                return stars.indices.contains(spot) ? CGPoint(x: stars[spot].x, y: stars[spot].y - 14) : .zero
            },
            callout: { spot in callout(spot) },
            tap: open.map { open in { open(.narrator(QiraatRoster.voices[$0].tag)) } }
        )
        .aspectRatio(1.02, contentMode: .fit)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(QiraatRoster.voices.map { voice in
            "\(voice.fullName): \(nearest(voice.index).prefix(1).map { "\(QiraatRoster.voices[$0].fullName) \(percent(numbers.share(voice.index, $0)))" }.joined())"
        }.joined(separator: "; "))
    }

    private var pairs: [QiraatSkyInk.Pair] {
        QiraatRoster.voices.flatMap { a in
            QiraatRoster.voices.compactMap { b in
                guard b.index > a.index else { return nil }
                let share = numbers.share(a.index, b.index)
                return share >= Self.joined ? QiraatSkyInk.Pair(a: a.index, b: b.index, share: share) : nil
            }
        }
    }

    /// The others, the nearest first, outside his own imam's.
    private func nearest(_ index: Int) -> [Int] {
        let imam = QiraatRoster.voices[index].imam
        return QiraatRoster.voices.indices.filter { QiraatRoster.voices[$0].imam != imam }
            .sorted { numbers.share(index, $0) > numbers.share(index, $1) }
    }

    private func rays(_ spot: Int, size: CGSize) -> some View {
        let stars = Self.points(numbers.sky, size: size)
        return Canvas { context, _ in
            guard stars.indices.contains(spot) else { return }
            for other in stars.indices where other != spot {
                let share = numbers.share(spot, other)
                var line = Path()
                line.move(to: stars[spot])
                line.addLine(to: stars[other])
                let weight = max((share - 0.45) / 0.55, 0.03)
                context.stroke(line, with: .color(QiraatRoster.voices[other].color.opacity(0.35 + 0.6 * weight)), lineWidth: 0.5 + 4.5 * weight)
            }
            for (index, star) in stars.enumerated() {
                let reach: CGFloat = index == spot ? 7 : 4
                context.fill(Path(ellipseIn: CGRect(x: star.x - reach, y: star.y - reach, width: reach * 2, height: reach * 2)),
                             with: .color(QiraatRoster.voices[index].color))
            }
            context.stroke(Path(ellipseIn: CGRect(x: stars[spot].x - 9.5, y: stars[spot].y - 9.5, width: 19, height: 19)), with: .color(.primary), lineWidth: 1.5)
        }
    }

    private func callout(_ spot: Int) -> DataCallout {
        let order = nearest(spot)
        var lines = order.prefix(3).map { other in
            DataCallout.Line(label: QiraatRoster.voices[other].fullName, value: percent(numbers.share(spot, other)), color: QiraatRoster.voices[other].color)
        }
        if let last = order.last {
            lines.append(DataCallout.Line(label: String(localized: "Furthest: \(QiraatRoster.voices[last].fullName)"), value: percent(numbers.share(spot, last)),
                                          color: QiraatRoster.voices[last].color))
        }
        return DataCallout(QiraatRoster.voices[spot].fullName, lines: lines)
    }
}

private struct QiraatSkyInk: View, Equatable {
    struct Pair: Equatable {
        let a: Int
        let b: Int
        let share: Double
    }

    let sky: [CGPoint]
    let pairs: [Pair]
    let size: CGSize

    var body: some View {
        Canvas { context, _ in
            let stars = QiraatSky.points(sky, size: size)
            guard !stars.isEmpty else { return }
            // A glow under each, so a family of readings is one light.
            for (index, star) in stars.enumerated() {
                let color = QiraatRoster.voices[index].color
                context.fill(Path(ellipseIn: CGRect(x: star.x - 34, y: star.y - 34, width: 68, height: 68)),
                             with: .radialGradient(Gradient(colors: [color.opacity(0.3), color.opacity(0)]), center: star, startRadius: 0, endRadius: 34))
            }
            for pair in pairs {
                var line = Path()
                line.move(to: stars[pair.a])
                line.addLine(to: stars[pair.b])
                let weight = (pair.share - QiraatSky.joined) / (1 - QiraatSky.joined)
                context.stroke(line, with: .color(.primary.opacity(0.14 + 0.36 * weight)), lineWidth: 0.6 + 1.4 * weight)
            }
            for (index, star) in stars.enumerated() {
                context.fill(Self.star(star, 7), with: .color(QiraatRoster.voices[index].color))
            }
            var taken = stars.map { CGRect(x: $0.x - 6, y: $0.y - 6, width: 12, height: 12) }
            context.place(QiraatRoster.voices.map { ($0.name, stars[$0.index], 8, .semibold) }, avoiding: &taken, in: size, size: 10)
        }
        .accessibilityHidden(true)
    }

    /// Two squares turned on one another: the eight-pointed star the app's ornaments use.
    private static func star(_ center: CGPoint, _ reach: CGFloat) -> Path {
        var path = Path()
        for point in 0..<16 {
            let at = YouRound.point(center, point.isMultiple(of: 2) ? reach : reach * 0.62, Double(point) * 22.5)
            if point == 0 { path.move(to: at) } else { path.addLine(to: at) }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Two by two

/// Every pair of the twenty in one square each, stronger the more of the places they read alike.
struct QiraatQuilt: View {
    let numbers: QiraatWordNumbers
    let accent: Color
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    struct Spot: Hashable {
        let row: Int
        let column: Int
    }

    /// Measured once (2026-12-26): every step of a finger here and on the strips measured all the names again.
    /// The names are the roster's, fixed for the run, and the size does not follow the text size.
    fileprivate static let nameWidth = DataTextWidth.widest(QiraatRoster.voices.map(\.name), size: 9.5, weight: .medium)

    fileprivate struct Plot: Equatable {
        let names: CGFloat
        let cell: CGFloat
        let width: CGFloat

        init(_ width: CGFloat) {
            self.width = width
            names = min(QiraatQuilt.nameWidth + 8, width * 0.3)
            cell = (width - names - 9 * 2) / 20
        }

        /// Where a riwayah's row or column starts, the imams a hair apart.
        func start(_ index: Int) -> CGFloat { CGFloat(index) * cell + CGFloat(index / 2) * 2 }
        func x(_ column: Int) -> CGFloat {
            AppLanguage.isRightToLeft ? width - names - start(column) - cell : names + start(column)
        }
        func index(_ along: CGFloat) -> Int? {
            (0..<20).min { abs(start($0) + cell / 2 - along) < abs(start($1) + cell / 2 - along) }
        }
        func rect(_ spot: Spot) -> CGRect { CGRect(x: x(spot.column), y: start(spot.row), width: cell, height: cell) }
        var height: CGFloat { start(19) + cell + 8 }
    }

    private static func strength(_ share: Double) -> Double { min(max((share - 0.45) / 0.55, 0), 1) }

    var body: some View {
        HeightFromWidth(height: { Plot($0).height }) {
            ScrubPicture(
                ink: { size in QiraatQuiltInk(shares: shares, accent: accent, plot: Plot(size.width)).equatable() },
                find: { point, size -> Spot? in
                    let plot = Plot(size.width)
                    let along = AppLanguage.isRightToLeft ? size.width - plot.names - point.x : point.x - plot.names
                    guard let row = plot.index(point.y), let column = plot.index(along) else { return nil }
                    return Spot(row: row, column: column)
                },
                mark: { spot, size in
                    if let spot {
                        let plot = Plot(size.width)
                        let cell = plot.rect(spot), twin = plot.rect(Spot(row: spot.column, column: spot.row))
                        Path(roundedRect: cell.insetBy(dx: -1, dy: -1), cornerRadius: 2.5).stroke(Color.primary, lineWidth: 1.8)
                            .allowsHitTesting(false)
                        Path(roundedRect: twin.insetBy(dx: -1, dy: -1), cornerRadius: 2.5).stroke(Color.primary.opacity(0.5), lineWidth: 1)
                            .allowsHitTesting(false)
                    }
                },
                anchor: { spot, size in
                    let cell = Plot(size.width).rect(spot)
                    return CGPoint(x: cell.midX, y: cell.minY)
                },
                callout: { spot in callout(spot) },
                tap: open.map { open in { spot in
                    if spot.row == spot.column {
                        open(.narrator(QiraatRoster.voices[spot.row].tag))
                    } else if numbers.named[spot.row][spot.column] > numbers.alike[spot.row][spot.column] {
                        // The places where the two part, as a list; each opens the two side by side.
                        open(.places(.part(spot.row, spot.column)))
                    }
                } }
            )
        }
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(QiraatRoster.voices.map { voice in
            let others = QiraatRoster.voices.filter { $0.index != voice.index }.sorted { numbers.share(voice.index, $0.index) > numbers.share(voice.index, $1.index) }
            return "\(voice.fullName): " + others.prefix(3).map { "\($0.fullName) \(percent(numbers.share(voice.index, $0.index)))" }.joined(separator: ", ")
        }.joined(separator: "; "))
    }

    private var shares: [[Double]] {
        QiraatRoster.voices.map { row in QiraatRoster.voices.map { Self.strength(numbers.share(row.index, $0.index)) } }
    }

    private func callout(_ spot: Spot) -> DataCallout {
        let a = QiraatRoster.voices[spot.row], b = QiraatRoster.voices[spot.column]
        guard spot.row != spot.column else { return DataCallout(nil, value: a.fullName, color: a.color) }
        let alike = numbers.alike[spot.row][spot.column], named = numbers.named[spot.row][spot.column]
        return DataCallout(String(localized: "\(a.fullName) and \(b.fullName)"), lines: [
            DataCallout.Line(label: String(localized: "Read alike"), value: "\(percent(numbers.share(spot.row, spot.column))) · \(alike.formatted())", color: accent),
            DataCallout.Line(label: String(localized: "qiraat.part", defaultValue: "Part"), value: (named - alike).formatted()),
        ])
    }
}

private struct QiraatQuiltInk: View, Equatable {
    let shares: [[Double]]
    let accent: Color
    let plot: QiraatQuilt.Plot

    var body: some View {
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            for voice in QiraatRoster.voices {
                let name = context.fitted(voice.name, size: 9.5, weight: .medium, color: .primary, width: plot.names - 6)
                let y = plot.start(voice.index) + plot.cell / 2
                context.draw(name.text, at: CGPoint(x: rightToLeft ? size.width : 0, y: y), anchor: rightToLeft ? .trailing : .leading)
                for column in 0..<20 {
                    let cell = plot.rect(QiraatQuilt.Spot(row: voice.index, column: column)).insetBy(dx: 0.6, dy: 0.6)
                    let shape = Path(roundedRect: cell, cornerRadius: 2)
                    if column == voice.index {
                        context.fill(shape, with: .color(voice.color))
                    } else {
                        context.fill(shape, with: .color(accent.opacity(0.05 + 0.95 * pow(shares[voice.index][column], 1.35))))
                    }
                }
                // The columns' own dots, in the colours of the rows.
                let foot = plot.rect(QiraatQuilt.Spot(row: 19, column: voice.index))
                context.fill(Path(ellipseIn: CGRect(x: foot.midX - 2, y: foot.maxY + 3, width: 4, height: 4)), with: .color(voice.color))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Every place

/// A dot for each of the 1,636 places, gathered by what changes, in the order of the mushaf.
struct QiraatPlacesField: View {
    let numbers: QiraatWordNumbers
    let accent: Color
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    fileprivate static let step: CGFloat = 6.2
    fileprivate static let head: CGFloat = 21
    fileprivate static let gap: CGFloat = 9

    struct Block: Equatable {
        let kind: QiraatChangeKind
        /// Indices into the numbers' `places`.
        let places: [Int]
        let example: String
    }

    static func blocks(_ numbers: QiraatWordNumbers) -> [Block] {
        QiraatChangeKind.allCases.map { kind in
            let places = numbers.places.filter { $0.kind == kind }
            // A short word everyone knows the sound of reads best beside the name.
            let example = places.first { $0.readings.count == 2 && $0.readings.allSatisfy { $0.count < 9 && !$0.contains(" ") } } ?? places.first
            return Block(kind: kind, places: places.map(\.id), example: example?.readings.prefix(2).joined(separator: " · ") ?? "")
        }
    }

    fileprivate struct Plot: Equatable {
        let columns: Int
        let tops: [CGFloat]
        let height: CGFloat
        let width: CGFloat

        init(_ width: CGFloat, counts: [Int]) {
            self.width = width
            columns = max(Int(width / QiraatPlacesField.step), 1)
            var at: CGFloat = 0
            var tops: [CGFloat] = []
            for count in counts {
                tops.append(at)
                at += QiraatPlacesField.head + CGFloat((count + columns - 1) / columns) * QiraatPlacesField.step + QiraatPlacesField.gap
            }
            self.tops = tops
            height = max(at - QiraatPlacesField.gap, 1)
        }

        func center(block: Int, dot: Int) -> CGPoint {
            let x = (CGFloat(dot % columns) + 0.5) * QiraatPlacesField.step
            return CGPoint(x: AppLanguage.isRightToLeft ? width - x : x,
                           y: tops[block] + QiraatPlacesField.head + (CGFloat(dot / columns) + 0.5) * QiraatPlacesField.step)
        }
    }

    /// A dot of a block, or its heading (`dot` nil): the kind itself, which opens the whole list of it.
    struct Spot: Hashable {
        let block: Int
        let dot: Int?
    }

    @State private var width: CGFloat = 330

    var body: some View {
        let blocks = Self.blocks(numbers)
        let counts = blocks.map(\.places.count)
        ScrubPicture(
            ink: { size in QiraatPlacesFieldInk(blocks: blocks, accent: accent, plot: Plot(size.width, counts: counts)).equatable() },
            find: { point, size -> Spot? in
                let plot = Plot(size.width, counts: counts)
                guard let block = plot.tops.lastIndex(where: { $0 <= max(point.y, 0) }), counts[block] > 0 else { return nil }
                // The heading over the dots stands for the kind itself.
                guard point.y >= plot.tops[block] + Self.head - 3 else { return Spot(block: block, dot: nil) }
                let x = AppLanguage.isRightToLeft ? size.width - point.x : point.x
                let column = min(max(Int(x / Self.step), 0), plot.columns - 1)
                let row = max(Int((point.y - plot.tops[block] - Self.head) / Self.step), 0)
                return Spot(block: block, dot: min(row * plot.columns + column, counts[block] - 1))
            },
            mark: { spot, size in
                if let spot {
                    let plot = Plot(size.width, counts: counts)
                    if let dot = spot.dot {
                        Circle().fill(Color.primary).frame(width: 9, height: 9)
                            .position(plot.center(block: spot.block, dot: dot))
                            .allowsHitTesting(false)
                    } else {
                        RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.08))
                            .frame(width: size.width + 8, height: Self.head - 2)
                            .position(x: size.width / 2, y: plot.tops[spot.block] + 8)
                            .allowsHitTesting(false)
                    }
                }
            },
            anchor: { spot, size in
                let plot = Plot(size.width, counts: counts)
                guard let dot = spot.dot else { return CGPoint(x: size.width / 2, y: plot.tops[spot.block]) }
                let at = plot.center(block: spot.block, dot: dot)
                return CGPoint(x: at.x, y: at.y - 6)
            },
            callout: { spot in
                guard let dot = spot.dot else {
                    let block = blocks[spot.block]
                    return DataCallout(block.kind.title, lines: [
                        DataCallout.Line(value: String(localized: "\(block.places.count.formatted()) places"), color: accent),
                        DataCallout.Line(value: block.kind.detail),
                    ])
                }
                return QiraatWordCallouts.place(numbers.places[blocks[spot.block].places[dot]])
            },
            tap: open.map { open in { spot in
                guard let dot = spot.dot else {
                    open(.places(.browse(ways: nil, kind: blocks[spot.block].kind)))
                    return
                }
                let place = numbers.places[blocks[spot.block].places[dot]]
                open(.place(surah: place.surah, ayah: place.ayah))
            } }
        )
        .frame(height: Plot(width, counts: counts).height)
        .background(GeometryReader { geometry in
            Color.clear
                .onAppear { width = geometry.size.width }
                .onChange(of: geometry.size.width) { width = $0 }
        })
        .accessibilityElement(children: .ignore)
        .accessibilityValue(blocks.map { "\($0.kind.title): \($0.places.count.formatted())" }.joined(separator: ", "))
    }
}

/// What a place says under the finger: its ayah and the ways it is read.
enum QiraatWordCallouts {
    static func place(_ place: QiraatWordNumbers.Place) -> DataCallout {
        let name = QiraatPrintNumbers.surahName(place.surah)
        var lines = place.readings.prefix(4).enumerated().map { index, reading in
            DataCallout.Line(label: String(localized: "\(place.voices(index).count) of 20"), value: reading,
                             note: place.oneMeaning == nil ? place.english[index] : nil)
        }
        if place.readings.count > 4 { lines.append(DataCallout.Line(value: "…")) }
        return DataCallout("\(name) \(place.reference)", lines: lines, note: place.oneMeaning)
    }
}

private struct QiraatPlacesFieldInk: View, Equatable {
    let blocks: [QiraatPlacesField.Block]
    let accent: Color
    let plot: QiraatPlacesField.Plot

    var body: some View {
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            for (index, block) in blocks.enumerated() {
                let y = plot.tops[index] + 8
                let count = context.resolve(Text(block.places.count.formatted()).font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundColor(.secondary))
                let title = context.fitted(block.kind.title, size: 12, weight: .semibold, color: .primary, width: size.width * 0.5)
                context.draw(title.text, at: CGPoint(x: rightToLeft ? size.width : 0, y: y), anchor: rightToLeft ? .trailing : .leading)
                context.draw(count, at: CGPoint(x: rightToLeft ? 0 : size.width, y: y), anchor: rightToLeft ? .leading : .trailing)
                let example = context.resolve(Text(block.example).font(.system(size: 13)).foregroundColor(accent))
                let between = title.size.width + 12
                context.draw(example, at: CGPoint(x: rightToLeft ? size.width - between : between, y: y - 1), anchor: rightToLeft ? .trailing : .leading)

                var dots = Path()
                for dot in block.places.indices {
                    let at = plot.center(block: index, dot: dot)
                    dots.addEllipse(in: CGRect(x: at.x - 2.2, y: at.y - 2.2, width: 4.4, height: 4.4))
                }
                context.fill(dots, with: .color(accent.opacity(0.85)))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - How many ways

/// A branch for each number of ways a word is read, forking into as many tips, as thick as its places.
struct QiraatWays: View {
    let numbers: QiraatWordNumbers
    let accent: Color
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    private var ways: [(ways: Int, places: Int)] { numbers.ways.keys.sorted().map { ($0, numbers.ways[$0] ?? 0) } }

    private func slot(_ index: Int, _ size: CGSize) -> CGRect {
        let wide = size.width / CGFloat(max(ways.count, 1))
        let x = CGFloat(index) * wide
        return CGRect(x: AppLanguage.isRightToLeft ? size.width - x - wide : x, y: 0, width: wide, height: size.height)
    }

    /// A place each number of ways opens: Maliki and maliki for two, else the first with that many.
    private func example(_ ways: Int) -> QiraatWordNumbers.Place? {
        if ways == 2, let king = numbers.places.first(where: { $0.surah == 1 && $0.ayah == 4 }) { return king }
        return numbers.places.first { $0.readings.count == ways }
    }

    var body: some View {
        let ways = ways
        ScrubPicture(
            ink: { size in
                QiraatWaysInk(ways: ways.map(\.ways), places: ways.map(\.places), accent: accent, slots: ways.indices.map { slot($0, size) }).equatable()
            },
            find: { point, size -> Int? in ways.indices.first { slot($0, size).contains(CGPoint(x: min(max(point.x, 0), size.width - 1), y: 10)) } },
            mark: { spot, size in
                if let spot {
                    let slot = slot(spot, size)
                    RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.07))
                        .frame(width: slot.width, height: slot.height).position(x: slot.midX, y: slot.midY)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in CGPoint(x: slot(spot, size).midX, y: 0) },
            callout: { spot in example(ways[spot].ways).map(QiraatWordCallouts.place) ?? DataCallout(nil, lines: []) },
            tap: open.map { open in { spot in open(.places(.browse(ways: ways[spot].ways, kind: nil))) } }
        )
        .frame(height: 168)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(ways.map { String(localized: "\($0.ways) ways") + ": " + $0.places.formatted() }.joined(separator: ", "))
    }
}

private struct QiraatWaysInk: View, Equatable {
    let ways: [Int]
    let places: [Int]
    let accent: Color
    let slots: [CGRect]

    var body: some View {
        Canvas { context, _ in
            let most = Double(places.max() ?? 1)
            for (index, slot) in slots.enumerated() {
                let floor: CGFloat = 122, fork: CGFloat = 84, top: CGFloat = 20
                // The trunk's thickness is the places' share, on the root so a thin one still shows.
                let thick = CGFloat(2.5 + 17 * (Double(places[index]) / most).squareRoot())
                let count = ways[index]
                let spread = min(slot.width * 0.36, 30)
                for tip in 0..<count {
                    let x = count == 1 ? 0 : (CGFloat(tip) / CGFloat(count - 1) * 2 - 1) * spread
                    let rise = top + abs(x) / max(spread, 1) * 9
                    let offset = (CGFloat(tip) + 0.5) / CGFloat(count) * thick - thick / 2
                    var branch = Path()
                    branch.move(to: CGPoint(x: slot.midX + offset, y: floor))
                    branch.addLine(to: CGPoint(x: slot.midX + offset, y: fork))
                    branch.addCurve(to: CGPoint(x: slot.midX + x, y: rise), control1: CGPoint(x: slot.midX + offset, y: fork - 26),
                                    control2: CGPoint(x: slot.midX + x, y: rise + 34))
                    let width = max(thick / CGFloat(count) - 0.7, 1.4)
                    context.stroke(branch, with: .color(accent.opacity(0.45 + 0.5 * Double(tip) / Double(max(count - 1, 1)))), style: StrokeStyle(lineWidth: width, lineCap: .butt))
                    let bud = max(width * 0.72, 4)
                    context.fill(Path(ellipseIn: CGRect(x: slot.midX + x - bud, y: rise - bud, width: bud * 2, height: bud * 2)), with: .color(accent))
                }
                let figure = context.resolve(Text(places[index].formatted()).font(.system(size: 15, weight: .bold)).monospacedDigit().foregroundColor(.primary))
                context.draw(figure, at: CGPoint(x: slot.midX, y: floor + 15), anchor: .center)
                let name = context.fitted(String(localized: "\(ways[index]) ways"), size: 11, weight: .regular, color: .secondary, width: slot.width - 4)
                context.draw(name.text, at: CGPoint(x: slot.midX, y: floor + 33), anchor: .center)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - How the twenty divide

/// Where a word is read two ways, how many of the twenty stand on each side: a string of twenty beads for
/// each division, and how many places divide so.
struct QiraatDivisions: View {
    let splits: [Int]
    let accent: Color
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    fileprivate static let row: CGFloat = 19

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatDivisionsInk(splits: splits, accent: accent, width: size.width).equatable() },
            find: { point, _ -> Int? in min(max(Int(point.y / Self.row), 0), splits.count - 1) },
            mark: { spot, size in
                if let spot {
                    RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.08))
                        .frame(width: size.width, height: Self.row)
                        .position(x: size.width / 2, y: (CGFloat(spot) + 0.5) * Self.row)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in CGPoint(x: size.width / 2, y: CGFloat(spot) * Self.row) },
            callout: { spot in
                DataCallout(String(localized: "\(spot + 1) read one way, \(19 - spot) the other"), value: String(localized: "\(splits[spot].formatted()) places"), color: accent)
            },
            tap: open.map { open in { spot in
                if splits[spot] > 0 { open(.places(.split(spot + 1))) }
            } }
        )
        .frame(height: CGFloat(splits.count) * Self.row)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(splits.enumerated().map { "\($0.offset + 1)–\(19 - $0.offset): \($0.element)" }.joined(separator: ", "))
    }
}

private struct QiraatDivisionsInk: View, Equatable {
    let splits: [Int]
    let accent: Color
    let width: CGFloat

    var body: some View {
        Canvas { context, _ in
            let rightToLeft = AppLanguage.isRightToLeft
            let most = CGFloat(max(splits.max() ?? 1, 1))
            let bead: CGFloat = 8.2, beads = bead * 20 + 6
            let figures = DataTextWidth.widest(splits.map { $0.formatted() }, size: 10, weight: .semibold) + 6
            let room = width - beads - figures - 8
            for (index, places) in splits.enumerated() {
                let y = (CGFloat(index) + 0.5) * QiraatDivisions.row
                var thread = Path()
                thread.move(to: CGPoint(x: rightToLeft ? width : 0, y: y))
                thread.addLine(to: CGPoint(x: rightToLeft ? width - beads : beads, y: y))
                context.stroke(thread, with: .color(.primary.opacity(0.18)), lineWidth: 0.6)
                for place in 0..<20 {
                    let few = place <= index
                    let x = (CGFloat(place) + 0.5) * bead + (few ? 0 : 5)
                    let dot = CGRect(x: (rightToLeft ? width - x : x) - 3.2, y: y - 3.2, width: 6.4, height: 6.4)
                    context.fill(Path(ellipseIn: dot), with: .color(few ? accent : Color(.systemGray3)))
                }
                let long = max(room * CGFloat(places) / most, 2)
                let from = beads + 8
                let bar = CGRect(x: rightToLeft ? width - from - long : from, y: y - 5, width: long, height: 10)
                context.fill(Path(roundedRect: bar, cornerRadius: 3), with: .color(accent.opacity(0.35)))
                let figure = context.resolve(Text(places.formatted()).font(.system(size: 10, weight: .semibold)).monospacedDigit().foregroundColor(.secondary))
                context.draw(figure, at: CGPoint(x: rightToLeft ? width - from - long - 5 : from + long + 5, y: y), anchor: rightToLeft ? .trailing : .leading)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Alone

/// The readings no other of the twenty shares: a petal for each imam, his own (both narrators) at the
/// heart and what one narrator alone transmits outside it.
struct QiraatAloneRose: View {
    let numbers: QiraatWordNumbers
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    enum Part: Hashable { case both(Int), one(Int) }

    fileprivate struct Plot: Equatable {
        let center: CGPoint
        let hole: CGFloat
        let reach: CGFloat
        let most: Double

        init(_ size: CGSize, numbers: QiraatWordNumbers) {
            center = CGPoint(x: size.width / 2, y: size.height / 2)
            hole = min(size.width, size.height) * 0.05
            reach = min(size.width, size.height) / 2 - 22
            most = Double(QiraatRoster.imams.map { QiraatAloneRose.total($0.index, numbers) }.max() ?? 1)
        }

        /// As far out as the petal's area asks.
        func radius(_ count: Int) -> CGFloat {
            let inner = Double(hole * hole), outer = Double(reach * reach)
            return CGFloat((inner + (outer - inner) * Double(count) / most).squareRoot())
        }
    }

    fileprivate static func total(_ imam: Int, _ numbers: QiraatWordNumbers) -> Int {
        numbers.aloneImam[imam] + numbers.aloneVoice[imam * 2] + numbers.aloneVoice[imam * 2 + 1]
    }

    fileprivate static func degrees(_ imam: Int) -> Double { Double(imam) * 36 * (AppLanguage.isRightToLeft ? -1 : 1) }

    /// The petal's three bands from the heart out: both narrators, the first alone, the second alone.
    fileprivate static func bands(_ imam: Int, _ numbers: QiraatWordNumbers, _ plot: Plot) -> [(part: Part, inner: CGFloat, outer: CGFloat)] {
        let counts = [numbers.aloneImam[imam], numbers.aloneVoice[imam * 2], numbers.aloneVoice[imam * 2 + 1]]
        let parts = [Part.both(imam), .one(imam * 2), .one(imam * 2 + 1)]
        var at = 0
        return zip(parts, counts).compactMap { part, count in
            let inner = plot.radius(at)
            at += count
            return count > 0 ? (part, inner, plot.radius(at)) : nil
        }
    }

    var body: some View {
        ScrubPicture(
            ink: { size in
                QiraatAloneRoseInk(alone: numbers.aloneImam + numbers.aloneVoice, plot: Plot(size, numbers: numbers), numbers: numbers).equatable()
            },
            find: { point, size -> Part? in
                let plot = Plot(size, numbers: numbers)
                let reach = hypot(point.x - plot.center.x, point.y - plot.center.y)
                var turn = YouRound.angle(of: point, from: plot.center) * (AppLanguage.isRightToLeft ? -1 : 1)
                turn = (turn + 18 + 360).truncatingRemainder(dividingBy: 360)
                let bands = Self.bands(min(Int(turn / 36), 9), numbers, plot)
                return (bands.first { reach <= $0.outer } ?? bands.last)?.part
            },
            mark: { spot, size in
                if let spot {
                    let plot = Plot(size, numbers: numbers)
                    let imam = Self.imam(spot)
                    if let band = Self.bands(imam, numbers, plot).first(where: { $0.part == spot }) {
                        YouRound.slice(plot.center, inner: band.inner, outer: band.outer, from: Self.degrees(imam) - 16.5, to: Self.degrees(imam) + 16.5)
                            .stroke(Color.primary, lineWidth: 1.8)
                            .allowsHitTesting(false)
                    }
                }
            },
            anchor: { spot, size in
                let plot = Plot(size, numbers: numbers)
                let imam = Self.imam(spot)
                let band = Self.bands(imam, numbers, plot).first { $0.part == spot }
                return YouRound.point(plot.center, band?.outer ?? plot.hole, Self.degrees(imam))
            },
            callout: { spot in callout(spot) },
            tap: open.map { open in { spot in
                switch spot {
                case let .both(imam): open(.places(.aloneImam(imam)))
                case let .one(voice): open(.places(.aloneVoice(voice)))
                }
            } }
        )
        .aspectRatio(1.06, contentMode: .fit)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(QiraatRoster.imams.map { imam in
            "\(imam.name): \(numbers.aloneImam[imam.index]); " + imam.voices.map { "\($0.name) \(numbers.aloneVoice[$0.index])" }.joined(separator: ", ")
        }.joined(separator: "; "))
    }

    private static func imam(_ part: Part) -> Int {
        switch part {
        case let .both(imam): return imam
        case let .one(voice): return QiraatRoster.voices[voice].imam
        }
    }

    private func callout(_ part: Part) -> DataCallout {
        switch part {
        case let .both(index):
            let imam = QiraatRoster.imams[index]
            return DataCallout(imam.name, lines: [
                DataCallout.Line(value: String(localized: "\(numbers.aloneImam[index]) readings alone"), color: imam.color),
                DataCallout.Line(value: QiraatReaderNames.list(imam.voices.map(\.name))),
            ])
        case let .one(index):
            let voice = QiraatRoster.voices[index]
            return DataCallout(voice.fullName, lines: [
                DataCallout.Line(value: String(localized: "\(numbers.aloneVoice[index]) readings alone"), color: voice.color),
                DataCallout.Line(value: String(localized: "Apart from the imam's other narrator")),
            ])
        }
    }
}

private struct QiraatAloneRoseInk: View, Equatable {
    let alone: [Int]
    let plot: QiraatAloneRose.Plot
    let numbers: QiraatWordNumbers

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.alone == rhs.alone && lhs.plot == rhs.plot }

    var body: some View {
        Canvas { context, size in
            for ring in [0.25, 0.5, 0.75, 1.0] {
                let radius = plot.radius(Int(plot.most * ring))
                context.stroke(Path(ellipseIn: CGRect(x: plot.center.x - radius, y: plot.center.y - radius, width: radius * 2, height: radius * 2)),
                               with: .color(.primary.opacity(0.08)), lineWidth: 0.5)
            }
            for imam in QiraatRoster.imams {
                let degrees = QiraatAloneRose.degrees(imam.index)
                var edge = plot.hole
                for band in QiraatAloneRose.bands(imam.index, numbers, plot) {
                    let strength: Double
                    switch band.part {
                    case .both: strength = 0.95
                    case let .one(voice): strength = voice.isMultiple(of: 2) ? 0.6 : 0.34
                    }
                    let outer = max(band.outer - 0.8, band.inner + 0.8)
                    context.fill(YouRound.slice(plot.center, inner: band.inner, outer: outer, from: degrees - 16.5, to: degrees + 16.5),
                                 with: .color(imam.color.opacity(strength)))
                    edge = band.outer
                }
                if edge < plot.hole + plot.reach * 0.2 {
                    // Alone almost nowhere: the name takes the petal's own empty place, on two lines.
                    let at = YouRound.point(plot.center, plot.reach * 0.54, degrees)
                    let lines = context.broken(imam.name).map { context.fitted($0, size: 10, weight: .semibold, color: .primary, width: 44) }
                    for (index, line) in lines.enumerated() {
                        let y = at.y + (CGFloat(index) - CGFloat(lines.count - 1) / 2) * line.size.height * 0.9
                        context.draw(line.text, at: CGPoint(x: at.x, y: y), anchor: .center)
                    }
                    continue
                }
                let name = context.fitted(imam.name, size: 10, weight: .semibold, color: .primary, width: 74)
                let half = CGSize(width: name.size.width / 2, height: name.size.height / 2)
                let way = degrees * .pi / 180
                let off = abs(CGFloat(sin(way))) * half.width + abs(CGFloat(cos(way))) * half.height + 4
                let at = YouRound.point(plot.center, edge + off, degrees)
                context.draw(name.text, at: CGPoint(x: min(max(at.x, half.width), size.width - half.width), y: min(max(at.y, half.height), size.height - half.height)), anchor: .center)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The Quran end to end

/// The Quran from its first ayah to its last, a line for each riwayah: a stroke wherever its text has
/// another word than Hafs.
struct QiraatStrips: View {
    let strips: [QiraatPrintNumbers.Strip]
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    struct Spot: Hashable {
        let strip: Int
        let ayah: Int
    }

    fileprivate static let row: CGFloat = 15
    fileprivate static let foot: CGFloat = 16

    fileprivate struct Plot: Equatable {
        let names: CGFloat
        let width: CGFloat

        init(_ width: CGFloat) {
            self.width = width
            names = min(QiraatQuilt.nameWidth + 8, width * 0.3)
        }

        func x(_ ayah: Double) -> CGFloat {
            let along = (width - names) * CGFloat(ayah / Double(QiraatPrintNumbers.quranAyahs))
            return AppLanguage.isRightToLeft ? width - names - along : names + along
        }

        func ayah(_ x: CGFloat) -> Int {
            let along = AppLanguage.isRightToLeft ? width - names - x : x - names
            return min(max(Int(along / (width - names) * CGFloat(QiraatPrintNumbers.quranAyahs)), 0), QiraatPrintNumbers.quranAyahs - 1)
        }
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatStripsInk(strips: strips, plot: Plot(size.width)).equatable() },
            find: { point, size -> Spot? in
                let row = min(max(Int(point.y / Self.row), 0), strips.count - 1)
                guard strips.indices.contains(row), let near = Self.nearest(Plot(size.width).ayah(point.x), in: strips[row].ayahs) else { return nil }
                return Spot(strip: row, ayah: near)
            },
            mark: { spot, size in
                if let spot {
                    Capsule().fill(Color.primary).frame(width: 2.5, height: Self.row + 2)
                        .position(x: Plot(size.width).x(Double(spot.ayah)), y: (CGFloat(spot.strip) + 0.5) * Self.row)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in CGPoint(x: Plot(size.width).x(Double(spot.ayah)), y: CGFloat(spot.strip) * Self.row) },
            callout: { spot in
                let strip = strips[spot.strip], place = QiraatPrintNumbers.place(spot.ayah)
                return DataCallout(strip.voice.fullName, lines: [
                    DataCallout.Line(value: "\(QiraatPrintNumbers.surahName(place.surah)) \("\(place.surah):\(place.ayah)".localizedDigits)", color: strip.voice.color),
                    DataCallout.Line(value: String(localized: "\(strip.ayahs.count.formatted()) ayahs in all")),
                ])
            },
            tap: open.map { open in { spot in
                let place = QiraatPrintNumbers.place(spot.ayah)
                open(.pair(Settings.Riwayah.hafsTag, strips[spot.strip].voice.tag, surah: place.surah, ayah: place.ayah))
            } }
        )
        .frame(height: CGFloat(strips.count) * Self.row + Self.foot)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(strips.map { "\($0.voice.fullName): \($0.ayahs.count.formatted())" }.joined(separator: ", "))
    }

    private static func nearest(_ ayah: Int, in ayahs: [Int]) -> Int? {
        guard !ayahs.isEmpty else { return nil }
        var low = 0, high = ayahs.count
        while low < high {
            let middle = (low + high) / 2
            if ayahs[middle] < ayah { low = middle + 1 } else { high = middle }
        }
        let after = low < ayahs.count ? ayahs[low] : nil, before = low > 0 ? ayahs[low - 1] : nil
        switch (before, after) {
        case let (before?, after?): return ayah - before <= after - ayah ? before : after
        default: return before ?? after
        }
    }
}

private struct QiraatStripsInk: View, Equatable {
    let strips: [QiraatPrintNumbers.Strip]
    let plot: QiraatStrips.Plot

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.plot == rhs.plot && lhs.strips.map(\.ayahs.count) == rhs.strips.map(\.ayahs.count) }

    var body: some View {
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            let floor = CGFloat(strips.count) * QiraatStrips.row
            // Where every tenth juz would fall is no mark anyone knows; the long surahs' starts are.
            for surah in [2, 10, 20, 40, 78] {
                let x = plot.x(Double(QiraatPrintNumbers.surahStarts[surah - 1]))
                var line = Path()
                line.move(to: CGPoint(x: x, y: 0))
                line.addLine(to: CGPoint(x: x, y: floor + 2))
                context.stroke(line, with: .color(.primary.opacity(0.14)), lineWidth: 0.5)
                context.inkLabel("\(surah)".localizedDigits, at: CGPoint(x: x, y: size.height - 5), anchor: .center, size: 9)
            }
            for (index, strip) in strips.enumerated() {
                let y = (CGFloat(index) + 0.5) * QiraatStrips.row
                let name = context.fitted(strip.voice.name, size: 9.5, weight: .medium, color: .primary, width: plot.names - 6)
                context.draw(name.text, at: CGPoint(x: rightToLeft ? size.width : 0, y: y), anchor: rightToLeft ? .trailing : .leading)
                let ends = [plot.x(0), plot.x(Double(QiraatPrintNumbers.quranAyahs))].sorted()
                context.fill(Path(CGRect(x: ends[0], y: y - 5.5, width: ends[1] - ends[0], height: 11)), with: .color(strip.voice.color.opacity(0.1)))
                var marks = Path()
                for ayah in strip.ayahs {
                    let x = plot.x(Double(ayah) + 0.5)
                    marks.move(to: CGPoint(x: x, y: y - 5.5))
                    marks.addLine(to: CGPoint(x: x, y: y + 5.5))
                }
                context.stroke(marks, with: .color(strip.voice.color.opacity(0.55)), lineWidth: 0.5)
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
