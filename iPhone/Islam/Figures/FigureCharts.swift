import SwiftUI

#if os(iOS)
// The charts and diagrams of the articles, each a kind that is only data: lives on one scale of years, parts of
// a day or a year round a ring, a family with its lines, steps as tiles, amounts as bars, and things to count
// as dots. A figure is written once (`ArticleFigures`) and drawn here, so all of a kind look alike.

// MARK: - Doors

/// The parts of a figure that open a page, by the part's name (a person by his id), and what opens it. An
/// article's figure has none; on a page of pictures every part leads to its article.
struct FigureDoors {
    var pages: [String: String] = [:]
    var open: (String) -> Void = { _ in }
}

private struct FigureDoorsKey: EnvironmentKey { static let defaultValue = FigureDoors() }

extension EnvironmentValues {
    var figureDoors: FigureDoors {
        get { self[FigureDoorsKey.self] }
        set { self[FigureDoorsKey.self] = newValue }
    }
}

private struct FigureDoor: ViewModifier {
    let part: String
    @Environment(\.figureDoors) private var doors
    func body(content: Content) -> some View {
        if let page = doors.pages[part] {
            Button { doors.open(page) } label: { content.contentShape(Rectangle()) }.buttonStyle(.plain)
        } else {
            content
        }
    }
}

extension View {
    /// This part of a figure opens its page, where the figure stands on a page of pictures.
    func figureDoor(_ part: String) -> some View { modifier(FigureDoor(part: part)) }
}

// MARK: - Lives and reigns

/// Spans of years, one under another on one scale: lives, reigns, the making of books.
struct FigureLives: Equatable {
    struct Row: Equatable, Identifiable {
        let name: String
        let from: Double
        let to: Double
        var paint = 0
        /// The dates as said ("80 to 150 AH"); the span's own when empty.
        var when = ""
        /// The start is not known, so the bar fades in.
        var fades = false
        var id: String { name + when }

        init(_ name: String, _ from: Double, _ to: Double, _ paint: Int = 0, when: String = "", fades: Bool = false) {
            self.name = name; self.from = from; self.to = to; self.paint = paint; self.when = when; self.fades = fades
        }
    }

    let from: Double, to: Double
    let ticks: [Double]
    let rows: [Row]
    var era = "AH"
    /// Moments that cross every row: a year and what happened.
    var marks: [(year: Double, name: String)] = []
    var legend: [(String, Int)] = []

    static func == (a: Self, b: Self) -> Bool { a.rows == b.rows && a.from == b.from && a.to == b.to }
}

struct FigureLivesView: View {
    let lives: FigureLives
    @ScaledMetric(relativeTo: .caption) private var line: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !lives.marks.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(lives.marks.indices, id: \.self) { index in
                        HStack(spacing: 6) {
                            Rectangle().fill(Color.primary.opacity(0.55)).frame(width: 1.5, height: 11)
                            Text(verbatim: "\(year(lives.marks[index].year)): \(lives.marks[index].name)")
                        }
                    }
                }
                .font(.caption2).foregroundStyle(.secondary)
            }
            ZStack(alignment: .topLeading) {
                GeometryReader { geometry in
                  ForEach(lives.ticks, id: \.self) { tick in
                      Rectangle().fill(Color.primary.opacity(0.09)).frame(width: 1).offset(x: place(tick, geometry.size.width))
                  }
                  ForEach(lives.marks.indices, id: \.self) { index in
                      Rectangle().fill(Color.primary.opacity(0.5)).frame(width: 1.5).offset(x: place(lives.marks[index].year, geometry.size.width))
                  }
                }
                VStack(spacing: 7) {
                  ForEach(lives.rows) { row in
                      GeometryReader { geometry in
                          let x = place(row.from, geometry.size.width), end = place(row.to, geometry.size.width), wide = max(end - x, 5)
                          let hue = FigurePaint.color(row.paint)
                          ZStack(alignment: .topLeading) {
                              NameOverBar(x: x) {
                                  // One text, so a row too wide for the card shrinks as a whole.
                                  (Text(verbatim: row.name + "  ").font(.caption.weight(.semibold)).foregroundColor(.primary)
                                      + Text(verbatim: row.when.isEmpty ? "\(Int(row.from))\u{2013}\(Int(row.to)) \(lives.era)" : row.when).font(.caption2.monospacedDigit()).foregroundColor(.secondary))
                                  .lineLimit(1).minimumScaleFactor(0.6)
                                  // The lines that cross every row stop at the words, whatever the card's ground.
                                  .background(Rectangle().fill(.black).padding(.horizontal, -3).blendMode(.destinationOut))
                              }
                              Capsule()
                                  .fill(LinearGradient(colors: row.fades ? [hue.opacity(0), hue, hue] : [hue.opacity(0.82), hue], startPoint: .leading, endPoint: .trailing))
                                  .frame(width: wide, height: 9).offset(x: x, y: line + 2)
                          }
                      }
                      .frame(height: line + 12)
                      .accessibilityElement(children: .combine)
                      .figureDoor(row.name)
                  }
                }
            }
            .compositingGroup()
            YearsUnderLines(at: lives.ticks.map { place($0, 1) }) {
                ForEach(lives.ticks, id: \.self) { tick in
                    Text(verbatim: year(tick)).font(.caption2).monospacedDigit().foregroundStyle(.secondary).fixedSize()
                }
            }
            .accessibilityHidden(true)
            if !lives.legend.isEmpty { FigureLegend(items: lives.legend) }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func year(_ value: Double) -> String { value < 0 ? "\(Int(-value)) \(lives.era == "CE" ? "BCE" : "before")" : "\(Int(value))\(lives.era.isEmpty ? "" : " " + lives.era)" }
    private func place(_ value: Double, _ width: CGFloat) -> CGFloat { width * CGFloat((value - lives.from) / max(lives.to - lives.from, 1)) }
}

/// A name standing at its bar's start, moved back where it would run off the end.
private struct NameOverBar: Layout {
    let x: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 300, height: subviews.first?.sizeThatFits(.unspecified).height ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let name = subviews.first else { return }
        let size = name.sizeThatFits(.unspecified), wide = min(size.width, bounds.width)
        name.place(at: CGPoint(x: bounds.minX + max(0, min(x, bounds.width - wide)), y: bounds.minY), proposal: ProposedViewSize(width: wide, height: size.height))
    }
}

/// The years under a chart's lines, each centred on its own and kept inside the card. One that
/// would touch the year before it is left out, which is what large text needs.
private struct YearsUnderLines: Layout {
    let at: [CGFloat]
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 300, height: subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var end = -CGFloat.infinity
        for (index, year) in subviews.enumerated() where index < at.count {
            let wide = year.sizeThatFits(.unspecified).width
            let x = max(0, min(at[index] * bounds.width - wide / 2, bounds.width - wide))
            let fits = x >= end + 6
            if fits { end = x + wide }
            year.place(at: CGPoint(x: fits ? bounds.minX + x : -10_000, y: bounds.minY), proposal: .unspecified)
        }
    }
}

/// What the colours are, two to a line.
struct FigureLegend: View {
    let items: [(String, Int)]
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(items.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    RoundedRectangle(cornerRadius: 2.5).fill(FigurePaint.color(items[index].1)).frame(width: 10, height: 10)
                    Text(verbatim: items[index].0).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.caption).foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - A day or a year round a ring

struct FigureRing: Equatable {
    enum Kind { case day, year, plain }
    struct Part: Equatable, Identifiable {
        let name: String
        /// In turns of the ring from its top, clockwise.
        let from: Double
        let to: Double
        var paint = 0
        var note = ""
        var id: String { name }

        init(_ name: String, _ from: Double, _ to: Double, _ paint: Int = 0, _ note: String = "") {
            self.name = name; self.from = from; self.to = to; self.paint = paint; self.note = note
        }
    }

    var kind = Kind.plain
    let parts: [Part]
    var center = ""
    var caption = ""

    /// An hour of the clock as a turn of a day's ring, noon at its top; an hour past midnight counts on (26 is 2 am).
    static func hour(_ value: Double) -> Double { (value - 12) / 24 }
    /// A month's share of a year's ring, the first month 1, `through` it or its first `days`.
    static func month(_ name: String, _ number: Int, through: Int? = nil, _ paint: Int = 0, _ note: String = "") -> Part {
        Part(name, Double(number - 1) / 12, Double(through ?? number) / 12, paint, note)
    }
    /// Days within a month of a year's ring.
    static func days(_ name: String, _ month: Int, _ from: Double, _ to: Double, _ paint: Int = 0, _ note: String = "") -> Part {
        Part(name, (Double(month - 1) + (from - 1) / 30) / 12, (Double(month - 1) + to / 30) / 12, paint, note)
    }

    static let months = ["Muḥarram", "Ṣafar", "Rabīʿ I", "Rabīʿ II", "Jumādā I", "Jumādā II", "Rajab", "Shaʿbān", "Ramaḍān", "Shawwāl", "Dhul-Qaʿdah", "Dhul-Ḥijjah"]
}

struct FigureRingView: View {
    let ring: FigureRing

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Canvas { context, size in draw(context, size) }
                VStack(spacing: 1) {
                    Text(verbatim: ring.center).font(.headline)
                    if !ring.caption.isEmpty { Text(verbatim: ring.caption).font(.caption2).foregroundStyle(.secondary) }
                }
                .multilineTextAlignment(.center).padding(76).dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            .aspectRatio(1, contentMode: .fit).frame(maxWidth: 330).frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .leftToRight).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 7) {
                ForEach(ring.parts) { part in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        RoundedRectangle(cornerRadius: 3).fill(FigurePaint.color(part.paint)).frame(width: 11, height: 11)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: part.name).font(.caption.weight(.semibold))
                            if !part.note.isEmpty { Text(verbatim: part.note).font(.caption).foregroundStyle(.secondary) }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    .figureDoor(part.name)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func draw(_ context: GraphicsContext, _ size: CGSize) {
        let side = min(size.width, size.height), middle = CGPoint(x: size.width / 2, y: size.height / 2), out = side * (ring.kind == .plain ? 0.47 : ring.kind == .day ? 0.352 : 0.4), thick = side * 0.105
        func spot(_ turn: Double, _ radius: CGFloat) -> CGPoint { let a = (turn - 0.25) * 2 * .pi; return CGPoint(x: middle.x + cos(a) * radius, y: middle.y + sin(a) * radius) }
        func band(_ from: Double, _ to: Double) -> Path {
            var path = Path(); path.addArc(center: middle, radius: out - thick / 2, startAngle: .radians((from - 0.25) * 2 * .pi), endAngle: .radians((to - 0.25) * 2 * .pi), clockwise: false); return path
        }
        if ring.kind == .day {
            // The hours: the night dark below, the light rising through dawn to noon at the top.
            let outer = out + thick * 0.4, inner = out - thick * 1.25
            var hours = Path(ellipseIn: CGRect(x: middle.x - outer, y: middle.y - outer, width: outer * 2, height: outer * 2))
            hours.addEllipse(in: CGRect(x: middle.x - inner, y: middle.y - inner, width: inner * 2, height: inner * 2))
            context.fill(hours, with: .linearGradient(Gradient(colors: [.paint(0x8ec5dd), .paint(0xf5c98d), .paint(0x4a4a86), .paint(0x121a3c)]), startPoint: CGPoint(x: 0, y: middle.y - out), endPoint: CGPoint(x: 0, y: middle.y + out)), style: FillStyle(eoFill: true))
        } else {
            context.stroke(band(0, 0.99999), with: .color(.primary.opacity(0.09)), lineWidth: thick)
        }
        for part in ring.parts where part.to > part.from {
            // A gap between neighbours, but never one wider than the part: a day of the year is a sliver, not nothing.
            let gap = min(0.0025, (part.to - part.from) * 0.1), short = max(0, 0.005 - (part.to - part.from)) / 2
            context.stroke(band(part.from + gap - short, part.to - gap + short), with: .color(FigurePaint.color(part.paint)), lineWidth: ring.kind == .day ? thick * 0.62 : thick)
        }
        if ring.kind == .year {
            for (index, name) in FigureRing.months.enumerated() {
                let start = Double(index) / 12, half = start + 1.0 / 24, at = spot(half, out + side * 0.052)
                var cut = Path(); cut.move(to: spot(start, out - thick)); cut.addLine(to: spot(start, out)); var gap = context; gap.blendMode = .destinationOut; gap.stroke(cut, with: .color(.black), lineWidth: 2)
                var turned = context; turned.translateBy(x: at.x, y: at.y)
                let low = half > 0.25 && half < 0.75; turned.rotate(by: .radians(half * 2 * .pi + (low ? .pi : 0)))
                turned.draw(Text(verbatim: name).font(.system(size: side * 0.034, weight: .semibold)).foregroundColor(.primary), at: .zero)
            }
        }
        if ring.kind == .day {
            for (name, turn) in [("noon", 0.0), ("6 pm", 0.25), ("midnight", 0.5), ("6 am", 0.75)] {
                let flat = turn == 0.25 || turn == 0.75
                context.draw(Text(verbatim: name).font(.system(size: side * 0.034, weight: .semibold)).foregroundColor(.secondary), at: spot(turn, out + side * (flat ? 0.099 : 0.07)))
            }
        }
    }
}

extension Color {
    /// The card's own ground, for a gap cut through a drawing.
    init(uiColorSafe: Bool) {
        #if canImport(UIKit)
        self.init(uiColor: .secondarySystemGroupedBackground)
        #else
        self.init(.sRGB, white: 0.12, opacity: 1)
        #endif
    }
}

// MARK: - A family

/// People and the lines between them. A person stands in a row (0 at the top) at a place across it (0 to 1),
/// under a parent; a dashed line is a line with generations left out.
struct FigureKin: Equatable {
    struct Person: Equatable, Identifiable {
        let id: String
        let name: String
        let row: Double
        let x: Double
        var parents: [String] = []
        var paint: Int? = nil
        var note = ""
        /// Generations stand between this one and his parent.
        var far = false
        /// The row the line runs straight down to before it turns to this one, past names standing between.
        var trunk: Double? = nil

        init(_ id: String, _ name: String, row: Double, x: Double, of parents: [String] = [], paint: Int? = nil, note: String = "", far: Bool = false, trunk: Double? = nil) {
            self.id = id; self.name = name; self.row = row; self.x = x; self.parents = parents; self.paint = paint; self.note = note; self.far = far; self.trunk = trunk
        }
    }

    let people: [Person]
    /// Two who married, by id: joined by a short double line.
    var couples: [(String, String)] = []
    var rowHeight: CGFloat = 58
    var legend: [(String, Int)] = []

    static func == (a: Self, b: Self) -> Bool { a.people == b.people }
}

struct FigureKinView: View {
    let kin: FigureKin
    let accent: Color

    var body: some View {
        let rows = (kin.people.map(\.row).max() ?? 0) + 1
        VStack(spacing: 10) {
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack {
                    Canvas { context, _ in lines(context, width) }
                    ForEach(kin.people) { person in
                        plate(person).position(x: width * CGFloat(person.x), y: (CGFloat(person.row) + 0.5) * kin.rowHeight)
                    }
                }
            }
            .frame(height: CGFloat(rows) * kin.rowHeight)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .environment(\.layoutDirection, .leftToRight)
            if !kin.legend.isEmpty { FigureLegend(items: kin.legend) }
        }
    }

    @ViewBuilder private func plate(_ person: FigureKin.Person) -> some View {
        let hue = person.paint.map { FigurePaint.color($0) } ?? accent
        let words = VStack(spacing: 0) {
            Text(verbatim: person.name).font(.caption.weight(.bold)).foregroundStyle(person.paint == nil ? Color.primary : .white)
            if !person.note.isEmpty { Text(verbatim: person.note).font(.system(size: 9.5)).foregroundStyle(person.paint == nil ? Color.secondary : .white.opacity(0.9)) }
        }
        .lineLimit(4).multilineTextAlignment(.center).fixedSize()
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(person.paint == nil ? Color(uiColorSafe: true) : hue))
        let dressed = words
            .overlay { if person.paint == nil { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(accent.opacity(0.45), lineWidth: 1) } }
        dressed.figureDoor(person.id)
    }

    private func lines(_ context: GraphicsContext, _ width: CGFloat) {
        let places = Dictionary(uniqueKeysWithValues: kin.people.map { ($0.id, CGPoint(x: width * CGFloat($0.x), y: (CGFloat($0.row) + 0.5) * kin.rowHeight)) })
        for person in kin.people {
            guard let end = places[person.id] else { continue }
            for parent in person.parents {
                guard var start = places[parent] else { continue }
                var path = Path(); path.move(to: start)
                if let trunk = person.trunk { start.y = (CGFloat(trunk) + 0.5) * kin.rowHeight; path.addLine(to: start) }
                let half = (start.y + end.y) / 2
                path.addCurve(to: end, control1: CGPoint(x: start.x, y: half + 6), control2: CGPoint(x: end.x, y: half - 6))
                let hue = person.paint.map { FigurePaint.color($0) } ?? accent
                context.stroke(path, with: .color(hue.opacity(0.65)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: person.far ? [1, 5] : []))
            }
        }
        for (a, b) in kin.couples {
            guard let from = places[a], let to = places[b] else { continue }
            // The two lines stand either side of the way from one to the other, whether it runs across or down.
            let long = max(hypot(to.x - from.x, to.y - from.y), 1), side = CGPoint(x: -(to.y - from.y) / long, y: (to.x - from.x) / long)
            for lift in [-1.8, 1.8] { var path = Path(); path.move(to: CGPoint(x: from.x + side.x * lift, y: from.y + side.y * lift)); path.addLine(to: CGPoint(x: to.x + side.x * lift, y: to.y + side.y * lift)); context.stroke(path, with: .color(.primary.opacity(0.35)), lineWidth: 1.2) }
        }
    }
}

// MARK: - Steps as tiles

/// What is done, in order: a tile each with its picture, its name and how many times.
struct FigureSteps: Equatable {
    struct Step: Equatable {
        let symbol: String
        let name: String
        var note = ""
        /// Drawn as that many drops or dots; none for a thing done once with no count.
        var times = 0
        var paint = 0

        init(_ symbol: String, _ name: String, _ note: String = "", times: Int = 0, paint: Int = 1) {
            self.symbol = symbol; self.name = name; self.note = note; self.times = times; self.paint = paint
        }
    }
    let steps: [Step]
    var numbered = true
    var columns = 3
}

struct FigureStepsView: View {
    let steps: FigureSteps
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = typeSize.isAccessibilitySize ? 1 : typeSize > .xLarge ? 2 : steps.columns
        let rows = stride(from: 0, to: steps.steps.count, by: columns).map { Array($0 ..< min($0 + columns, steps.steps.count)) }
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(rows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { index in tile(steps.steps[index], index) }
                    if row.count < columns { Color.clear.gridCellColumns(columns - row.count).gridCellUnsizedAxes([.horizontal, .vertical]) }
                }
            }
        }
        // Each row as tall as its longest tile, and no taller, whatever height it is offered.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tile(_ step: FigureSteps.Step, _ index: Int) -> some View {
        let hue = FigurePaint.color(step.paint)
        return VStack(spacing: 5) {
            Image(systemName: step.symbol).font(.title2.weight(.semibold)).foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(Circle().fill(LinearGradient(colors: [hue.opacity(0.75), hue], startPoint: .top, endPoint: .bottom)))
                .overlay(alignment: .topLeading) {
                    if steps.numbered {
                        Text(verbatim: "\(index + 1)").font(.caption2.weight(.heavy)).monospacedDigit().foregroundStyle(hue)
                            .frame(minWidth: 18, minHeight: 18).background(Circle().fill(Color(uiColorSafe: true))).overlay(Circle().strokeBorder(hue, lineWidth: 1.5)).offset(x: -5, y: -3)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityHidden(true)
            Text(verbatim: step.name).font(.caption.weight(.bold)).foregroundStyle(Color.primary)
            if step.times > 0 {
                HStack(spacing: 3) { ForEach(0 ..< min(step.times, 10), id: \.self) { _ in Circle().fill(hue).frame(width: 6, height: 6) } }
                    .accessibilityLabel(Text(verbatim: "\(step.times) times"))
            }
            if !step.note.isEmpty { Text(verbatim: step.note).font(.caption2).foregroundStyle(.secondary) }
        }
        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 10).padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(hue.opacity(0.11)))
        .accessibilityElement(children: .combine)
        .figureDoor(step.name)
    }
}

// MARK: - Amounts

/// Amounts as bars, longest first or in their own order, each with its figure in words.
struct FigureBars: Equatable {
    struct Bar: Equatable, Identifiable {
        let name: String
        let value: Double
        let says: String
        var paint = 1
        var id: String { name }
        init(_ name: String, _ value: Double, _ says: String, _ paint: Int = 1) { self.name = name; self.value = value; self.says = says; self.paint = paint }
    }
    let bars: [Bar]
    var legend: [(String, Int)] = []
    static func == (a: Self, b: Self) -> Bool { a.bars == b.bars }
}

struct FigureBarsView: View {
    let bars: FigureBars
    var body: some View {
        let top = max(bars.bars.map(\.value).max() ?? 1, 0.0001)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(bars.bars) { bar in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(verbatim: bar.name).font(.caption.weight(.semibold))
                        Spacer(minLength: 8)
                        Text(verbatim: bar.says).font(.caption).monospacedDigit().foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    GeometryReader { geometry in
                        let hue = FigurePaint.color(bar.paint)
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.07))
                            Capsule().fill(LinearGradient(colors: [hue.opacity(0.7), hue], startPoint: .leading, endPoint: .trailing)).frame(width: max(geometry.size.width * CGFloat(bar.value / top), bar.value > 0 ? 7 : 0))
                        }
                    }
                    .frame(height: 11)
                }
                .accessibilityElement(children: .combine)
                .figureDoor(bar.name)
            }
            if !bars.legend.isEmpty { FigureLegend(items: bars.legend) }
        }
    }
}

// MARK: - Things to count

/// Dots, one for each thing, coloured by the group it is in.
struct FigureDots: Equatable {
    struct Group: Equatable {
        let name: String
        let count: Int
        var paint = 0
        init(_ name: String, _ count: Int, _ paint: Int = 0) { self.name = name; self.count = count; self.paint = paint }
    }
    let groups: [Group]
    var across = 10
    /// Each group begins a line of its own.
    var apart = false
    /// Said under the dots in place of the groups' own names and counts.
    var legend: [(String, Int)] = []

    static func == (a: Self, b: Self) -> Bool { a.groups == b.groups && a.across == b.across && a.apart == b.apart }
}

struct FigureDotsView: View {
    let dots: FigureDots
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            if dots.apart {
                ForEach(dots.groups.indices, id: \.self) { index in
                    let group = dots.groups[index]
                    VStack(alignment: .leading, spacing: 5) {
                        HStack { Text(verbatim: group.name).font(.caption.weight(.semibold)); Spacer(minLength: 6); Text(verbatim: group.count.formatted()).font(.caption).monospacedDigit().foregroundStyle(.secondary) }
                        field([group])
                    }
                    .accessibilityElement(children: .combine)
                }
            } else {
                field(dots.groups)
                FigureLegend(items: dots.legend.isEmpty ? dots.groups.map { ("\($0.name): \($0.count.formatted())", $0.paint) } : dots.legend)
            }
        }
    }

    private func field(_ groups: [FigureDots.Group]) -> some View {
        let total = groups.reduce(0) { $0 + $1.count }, rows = max(1, Int((Double(total) / Double(dots.across)).rounded(.up)))
        return Canvas { context, size in
            let step = size.width / CGFloat(dots.across), r = min(step * 0.39, 11)
            var index = 0
            for group in groups {
                for _ in 0 ..< group.count {
                    let at = CGPoint(x: (CGFloat(index % dots.across) + 0.5) * step, y: (CGFloat(index / dots.across) + 0.5) * step)
                    context.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .color(FigurePaint.color(group.paint)))
                    index += 1
                }
            }
        }
        .aspectRatio(CGFloat(dots.across) / CGFloat(rows), contentMode: .fit)
        .accessibilityHidden(true)
    }
}
#endif
