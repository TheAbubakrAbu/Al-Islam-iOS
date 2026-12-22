import SwiftUI

#if os(iOS)
// The kinds of figure Proofs & Dawah needed that no chart was: seven dominoes falling as far as a chapter has
// argued, a grid of what each side holds, a number with the narrow band that allows life, and how far a duty
// reaches. Data, like every kind of FigureCharts.swift.

// MARK: - Seven dominoes

struct FigureDominoes: Equatable {
    /// How many have fallen, and which of them this page pushes.
    var fallen = 7
    var here: [Int] = []
    /// Who stops at a domino, by its number.
    var stops: [Int: String] = [:]

    static let names = ["Reality", "Source", "Creator", "One", "Revelation", "Which?", "Islam"]
}

struct FigureDominoesView: View {
    let dominoes: FigureDominoes

    var body: some View {
        DominoInk(run: Double(dominoes.fallen), here: dominoes.here, stops: dominoes.stops)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: "Seven dominoes: " + FigureDominoes.names.enumerated().map { index, name in
                "\(index + 1), \(name)" + (dominoes.stops[index + 1].map { ", where \($0) stops" } ?? "") + (index < dominoes.fallen ? ", fallen" : "")
            }.joined(separator: "; ")))
    }
}

/// The row itself, `run` dominoes of it down: a half is one on its way.
struct DominoInk: View, Animatable {
    var run: Double
    var here: [Int] = []
    var stops: [Int: String] = [:]

    var animatableData: Double { get { run } set { run = newValue } }
    /// The slot of a domino across a row `width` wide.
    static func slot(_ width: CGFloat) -> CGFloat { width / 7 }

    var body: some View {
        Canvas { context, size in
            let unit = size.width / 320, slot = Self.slot(size.width), foot = size.height - 24 * unit
            var ground = Path(); ground.move(to: CGPoint(x: 0, y: foot)); ground.addLine(to: CGPoint(x: size.width, y: foot))
            context.stroke(ground, with: .color(.primary.opacity(0.18)), lineWidth: 1.5 * unit)
            for index in 0 ..< 7 {
                let down = min(max(run - Double(index), 0), 1), lit = here.contains(index + 1), last = index == 6
                let hue = FigurePaint.color(last ? 1 : lit ? 0 : 7), tall = 62 * unit, wide = 13 * unit
                var stone = context
                // It turns on its right foot, as far as the one after it lets it fall.
                stone.translateBy(x: slot * (CGFloat(index) + 0.5) - 5 * unit, y: foot); stone.rotate(by: .degrees(down * (last ? 0 : 33)))
                let body = CGRect(x: -wide / 2, y: -tall, width: wide, height: tall)
                stone.fill(Path(roundedRect: body.offsetBy(dx: 4 * unit, dy: -2.5 * unit), cornerRadius: 3 * unit), with: .color(hue.opacity(0.4)))
                stone.fill(Path(roundedRect: body, cornerRadius: 3 * unit), with: .linearGradient(Gradient(colors: [hue.opacity(lit || last ? 0.85 : 0.6), hue.opacity(lit || last ? 1 : 0.8)]), startPoint: CGPoint(x: 0, y: -tall), endPoint: .zero))
                for dot in 0 ... index {
                    let alone = dot == index && index % 2 == 0
                    stone.fill(Path(ellipseIn: CGRect(x: (alone ? -1.5 : dot % 2 == 0 ? -4.4 : 1.4) * unit, y: -tall + (6 + CGFloat(dot / 2) * 6.4) * unit, width: 3 * unit, height: 3 * unit)), with: .color(.white.opacity(0.95)))
                }
                let name = Text(verbatim: FigureDominoes.names[index]).font(.system(size: 9.4 * unit, weight: lit || last ? .heavy : .semibold)).foregroundColor(lit ? FigurePaint.color(0) : last ? FigurePaint.color(1) : .secondary)
                context.draw(name, at: CGPoint(x: slot * (CGFloat(index) + 0.5), y: foot + 13 * unit))
                if let stop = stops[index + 1] {
                    let words = context.resolve(Text(verbatim: stop).font(.system(size: 9.4 * unit, weight: .bold)).foregroundColor(.white)), wide = words.measure(in: CGSize(width: 200, height: 40)).width + 12 * unit
                    let level = (index % 2 == 0 ? 8 : 26) * unit, at = min(max(slot * (CGFloat(index) + 0.5), wide / 2), size.width - wide / 2)
                    var pole = Path(); pole.move(to: CGPoint(x: slot * (CGFloat(index) + 0.5) - 5 * unit, y: level + 8 * unit)); pole.addLine(to: CGPoint(x: slot * (CGFloat(index) + 0.5) - 5 * unit, y: foot - tall))
                    context.stroke(pole, with: .color(FigurePaint.color(4)), style: StrokeStyle(lineWidth: 1.3 * unit, dash: [3 * unit, 2 * unit]))
                    context.fill(Path(roundedRect: CGRect(x: at - wide / 2, y: level - 8 * unit, width: wide, height: 16 * unit), cornerRadius: 8 * unit), with: .color(FigurePaint.color(4)))
                    context.draw(words, at: CGPoint(x: at, y: level))
                }
            }
        }
        .aspectRatio(320 / (stops.isEmpty ? 98 : 140), contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - What each side holds

/// Beliefs down the side and who holds them across: a full mark for yes, a ring for no.
struct FigureGrid: Equatable {
    struct Row: Equatable, Identifiable {
        let name: String
        let holds: [Bool]
        var id: String { name }
        init(_ name: String, _ holds: [Bool]) { self.name = name; self.holds = holds }
    }
    let columns: [String]
    let rows: [Row]
}

struct FigureGridView: View {
    let grid: FigureGrid
    @ScaledMetric(relativeTo: .caption) private var dot: CGFloat = 22
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the largest sizes a row's words need the whole width, and its marks stand under them.
        ZStack { if typeSize.isAccessibilitySize { stacked } else { across } }
            .environment(\.layoutDirection, .leftToRight)
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(grid.rows) { row in
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: row.name).font(.caption.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .top, spacing: 4) {
                        ForEach(grid.columns.indices, id: \.self) { index in
                            VStack(spacing: 3) {
                                mark(row, index)
                                Text(verbatim: grid.columns[index]).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.5)
                            }
                            .frame(maxWidth: .infinity).figureDoor(grid.columns[index])
                        }
                    }
                }
                .accessibilityElement(children: .contain)
            }
        }
    }

    private func mark(_ row: FigureGrid.Row, _ index: Int) -> some View {
        let holds = index < row.holds.count && row.holds[index], hue = FigurePaint.color(paint(grid.columns[index])), side = min(dot, 38)
        return ZStack {
            Circle().strokeBorder(hue.opacity(holds ? 0 : 0.35), lineWidth: 1.5)
            if holds { Circle().fill(hue); Image(systemName: "checkmark").font(.system(size: side * 0.45, weight: .heavy)).foregroundStyle(.white) }
        }
        .frame(width: side, height: side)
        .accessibilityElement().accessibilityLabel(Text(verbatim: "\(grid.columns[index]), \(holds ? "yes" : "no")"))
    }

    private var across: some View {
        Grid(alignment: .leading, horizontalSpacing: 6, verticalSpacing: 0) {
            GridRow(alignment: .bottom) {
                Color.clear.frame(width: 1, height: 1)
                ForEach(grid.columns, id: \.self) { name in
                    Text(verbatim: name).font(.caption2.weight(.bold)).foregroundStyle(FigurePaint.color(paint(name))).multilineTextAlignment(.center)
                        .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: 76).gridColumnAlignment(.center).figureDoor(name)
                }
            }
            .padding(.bottom, 6)
            ForEach(grid.rows) { row in
                Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1)
                GridRow {
                    Text(verbatim: row.name).font(.caption.weight(.semibold)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(grid.columns.indices, id: \.self) { index in mark(row, index) }
                }
                .padding(.vertical, 7)
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: row.name + ": " + zip(grid.columns, row.holds).map { "\($0), \($1 ? "yes" : "no")" }.joined(separator: "; ")))
            }
        }
    }

    /// A column keeps one colour through the page.
    private func paint(_ name: String) -> Int { [1, 3, 4, 2][(grid.columns.firstIndex(of: name) ?? 0) % 4] }
}

// MARK: - A number and its narrow band

/// A value on its scale, true to size, with the band inside which life is possible.
struct FigureDial: Equatable {
    let from: Double, to: Double
    let band: ClosedRange<Double>
    let value: Double
    let says: String
    /// What the world is on either side of the band.
    let below: String, above: String
    let ticks: [(at: Double, says: String)]

    static func == (a: Self, b: Self) -> Bool { a.value == b.value && a.says == b.says }
}

struct FigureDialView: View {
    let dial: FigureDial

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Canvas { context, size in
                let unit = size.width / 320, top = 26 * unit, tall = 26 * unit
                func x(_ value: Double) -> CGFloat { size.width * CGFloat((value - dial.from) / (dial.to - dial.from)) }
                let strip = Path(roundedRect: CGRect(x: 0, y: top, width: size.width, height: tall), cornerRadius: 9 * unit)
                context.fill(strip, with: .linearGradient(Gradient(colors: [FigurePaint.color(3).opacity(0.5), FigurePaint.color(7).opacity(0.35), FigurePaint.color(0).opacity(0.5)]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)))
                let band = CGRect(x: x(dial.band.lowerBound), y: top, width: x(dial.band.upperBound) - x(dial.band.lowerBound), height: tall)
                context.fill(Path(band), with: .color(FigurePaint.color(5)))
                context.draw(Text(verbatim: "life").font(.system(size: 11 * unit, weight: .heavy)).foregroundColor(.white), at: CGPoint(x: band.midX, y: band.midY))
                var pin = Path(); pin.move(to: CGPoint(x: x(dial.value), y: top - 1 * unit)); pin.addLine(to: CGPoint(x: x(dial.value) - 5 * unit, y: top - 9 * unit)); pin.addLine(to: CGPoint(x: x(dial.value) + 5 * unit, y: top - 9 * unit)); pin.closeSubpath()
                context.fill(pin, with: .color(.primary))
                context.draw(Text(verbatim: dial.says).font(.system(size: 11 * unit, weight: .bold)).foregroundColor(.primary), at: CGPoint(x: x(dial.value), y: 9 * unit))
                for tick in dial.ticks {
                    var line = Path(); line.move(to: CGPoint(x: x(tick.at), y: top + tall)); line.addLine(to: CGPoint(x: x(tick.at), y: top + tall + 4 * unit)); context.stroke(line, with: .color(.primary.opacity(0.4)), lineWidth: 1)
                    context.draw(Text(verbatim: tick.says).font(.system(size: 9.5 * unit, weight: .semibold)).foregroundColor(.secondary), at: CGPoint(x: min(max(x(tick.at), 8 * unit), size.width - 12 * unit), y: top + tall + 11 * unit))
                }
            }
            .aspectRatio(320 / 70, contentMode: .fit).accessibilityHidden(true)
            FigureLegend(items: [("Below the band: \(dial.below)", 3), ("Above the band: \(dial.above)", 0)])
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .combine).accessibilityLabel(Text(verbatim: "\(dial.says). Life is possible in a narrow band. Below it: \(dial.below). Above it: \(dial.above)."))
    }
}

// MARK: - How far a duty reaches

/// Rings from the self outward, each a people a duty reaches, with its text.
struct FigureReach: Equatable {
    struct Ring: Equatable, Identifiable {
        let name: String, note: String
        var paint = 0
        var id: String { name }
        init(_ name: String, _ note: String, _ paint: Int = 0) { self.name = name; self.note = note; self.paint = paint }
    }
    /// The innermost first.
    let rings: [Ring]
}

struct FigureReachView: View {
    let reach: FigureReach

    var body: some View {
        Canvas { context, size in
            let unit = size.width / 320, count = reach.rings.count, step = 44 * unit
            for index in stride(from: count - 1, through: 0, by: -1) {
                let ring = reach.rings[index], hue = FigurePaint.color(ring.paint), tall = step * CGFloat(index + 1) + 8 * unit, wide = min(size.width, (212 + CGFloat(index) * 108 / CGFloat(max(count - 1, 1))) * unit)
                let box = Path(roundedRect: CGRect(x: (size.width - wide) / 2 + 1, y: size.height - tall, width: wide - 2, height: tall + 80 * unit), cornerRadius: 40 * unit)
                context.fill(box, with: .color(Color(uiColorSafe: true))); context.fill(box, with: .color(hue.opacity(0.26))); context.stroke(box, with: .color(hue), lineWidth: 1.6 * unit)
                context.draw(Text(verbatim: ring.name).font(.system(size: 11.5 * unit, weight: .bold)).foregroundColor(.primary), at: CGPoint(x: size.width / 2, y: size.height - tall + 17 * unit))
                context.draw(Text(verbatim: ring.note).font(.system(size: 9.2 * unit, weight: .medium)).foregroundColor(.secondary), at: CGPoint(x: size.width / 2, y: size.height - tall + 30 * unit))
            }
        }
        .aspectRatio(320 / (CGFloat(reach.rings.count) * 44 + 10), contentMode: .fit)
        .clipped()
        .accessibilityElement().accessibilityLabel(Text(verbatim: "From the nearest outward: " + reach.rings.map { "\($0.name), \($0.note)" }.joined(separator: "; ")))
    }
}
#endif
