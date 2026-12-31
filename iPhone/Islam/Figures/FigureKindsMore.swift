import SwiftUI

#if os(iOS)
// The kinds of figure that came with the second round of article diagrams (Abu, 2026-12-22: "add more diagrams in
// all articles"): a path of questions, a round of stages, layers, what two things share, the middle between two
// extremes, moments true to their years, the parts of a whole, levels, places to stand, two sides against each
// other, chains with a link missing, and one thing divided. Data, like every kind of FigureCharts.swift.

// MARK: - Parts they share

extension View {
    /// A figure's box: its hue under the words, as every tile of a figure has.
    fileprivate func figureBox(_ hue: Color, strength: Double = 0.13, corner: CGFloat = 13, line: Bool = false) -> some View {
        background(RoundedRectangle(cornerRadius: corner, style: .continuous).fill(hue.opacity(strength)))
            .overlay { if line { RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(hue.opacity(0.55), lineWidth: 1.2) } }
    }
}

/// An arrow drawn to the end of its frame, from the leading side or from the top.
private struct FigureArrow: View {
    var down = false
    var hue = Color.primary.opacity(0.45)

    var body: some View {
        Canvas { context, size in
            var line = Path(), head = Path()
            if down {
                let x = size.width / 2, end = size.height - 1
                line.move(to: CGPoint(x: x, y: 0)); line.addLine(to: CGPoint(x: x, y: end - 3))
                head.move(to: CGPoint(x: x - 4.5, y: end - 6)); head.addLine(to: CGPoint(x: x, y: end)); head.addLine(to: CGPoint(x: x + 4.5, y: end - 6))
            } else {
                let y = size.height / 2, end = size.width - 1
                line.move(to: CGPoint(x: 0, y: y)); line.addLine(to: CGPoint(x: end - 3, y: y))
                head.move(to: CGPoint(x: end - 6, y: y - 4.5)); head.addLine(to: CGPoint(x: end, y: y)); head.addLine(to: CGPoint(x: end - 6, y: y + 4.5))
            }
            context.stroke(line, with: .color(hue), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            context.stroke(head, with: .color(hue), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - A path of questions

/// Questions asked in order. One answer to each leaves the path for its ruling, the other goes on to the next.
struct FigureAsk: Equatable {
    struct Question: Equatable {
        let asks: String
        /// The answer that leaves the path, and where it leads.
        let out: String, to: String
        var note = ""
        var paint = 0
        /// The answer that goes on.
        var on = "Yes"

        init(_ asks: String, _ out: String, _ to: String, _ note: String = "", paint: Int = 0, on: String = "Yes") {
            self.asks = asks; self.out = out; self.to = to; self.note = note; self.paint = paint; self.on = on
        }
    }

    let questions: [Question]
    let end: String
    var endNote = ""
    var endPaint = 5
}

struct FigureAskView: View {
    let ask: FigureAsk
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption) private var bridge: CGFloat = 42
    @ScaledMetric(relativeTo: .caption) private var fall: CGFloat = 25

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(ask.questions.indices, id: \.self) { index in
                let question = ask.questions[index]
                Group { if typeSize.isAccessibilitySize { stacked(question, index) } else { across(question, index) } }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: "\(question.asks) \(question.out): \(question.to). \(question.note) \(question.on): go on."))
                onward(question.on)
            }
            VStack(spacing: 2) {
                Text(verbatim: ask.end).font(.caption.weight(.bold))
                if !ask.endNote.isEmpty { Text(verbatim: ask.endNote).font(.caption2).foregroundStyle(.secondary) }
            }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity)
            .figureBox(FigurePaint.color(ask.endPaint), strength: 0.2, line: true)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func across(_ question: FigureAsk.Question, _ index: Int) -> some View {
        HStack(spacing: 0) {
            asked(question, index)
            VStack(spacing: 1) {
                Text(verbatim: question.out).font(.caption2.weight(.heavy)).foregroundStyle(FigurePaint.color(question.paint)).lineLimit(1).minimumScaleFactor(0.6)
                FigureArrow(hue: FigurePaint.color(question.paint)).frame(height: 11)
            }
            .padding(.horizontal, 3).padding(.bottom, 12).frame(width: bridge)
            led(question)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func stacked(_ question: FigureAsk.Question, _ index: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            asked(question, index)
            Text(verbatim: "\(question.out):").font(.caption2.weight(.heavy)).foregroundStyle(FigurePaint.color(question.paint)).padding(.leading, 12)
            led(question)
        }
    }

    private func asked(_ question: FigureAsk.Question, _ index: Int) -> some View {
        Text(verbatim: question.asks).font(.caption.weight(.semibold)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 11).padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .figureBox(.primary, strength: 0.06, line: false)
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Color.primary.opacity(0.16), lineWidth: 1))
    }

    private func led(_ question: FigureAsk.Question) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: question.to).font(.caption.weight(.bold))
            if !question.note.isEmpty { Text(verbatim: question.note).font(.caption2).foregroundStyle(.secondary) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 11).padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .figureBox(FigurePaint.color(question.paint), strength: 0.17)
    }

    private func onward(_ answer: String) -> some View {
        HStack(spacing: 4) {
            FigureArrow(down: true, hue: FigurePaint.color(5)).frame(width: 14, height: fall)
            Text(verbatim: answer).font(.caption2.weight(.heavy)).foregroundStyle(FigurePaint.color(5))
        }
        .padding(.leading, 30).padding(.vertical, 1)
        .accessibilityHidden(true)
    }
}

// MARK: - A round of stages

/// Stages that come round again, or the parts that stand about one thing (`turns` false).
struct FigureCycle: Equatable {
    struct Stage: Equatable {
        let symbol: String, name: String
        var note = ""
        var paint = 0
        init(_ symbol: String, _ name: String, _ note: String = "", _ paint: Int = 1) { self.symbol = symbol; self.name = name; self.note = note; self.paint = paint }
    }
    let stages: [Stage]
    var center = ""
    var caption = ""
    var turns = true
}

struct FigureCycleView: View {
    let cycle: FigureCycle
    /// Three stand in a triangle, which needs no room below it.
    private var three: Bool { cycle.stages.count == 3 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { geometry in
                let wide = geometry.size.width, reach = min(wide * 0.36, 132), middle = CGPoint(x: wide / 2, y: geometry.size.height / 2 - 6 + (three ? reach * 0.2 : 0))
                ZStack {
                    Canvas { context, _ in ring(context, middle, reach) }
                    VStack(spacing: 1) {
                        Text(verbatim: cycle.center).font(.subheadline.weight(.bold))
                        if !cycle.caption.isEmpty { Text(verbatim: cycle.caption).font(.caption2).foregroundStyle(.secondary) }
                    }
                    .multilineTextAlignment(.center).frame(width: reach * 1.1).position(middle)
                    ForEach(cycle.stages.indices, id: \.self) { index in
                        let stage = cycle.stages[index], turn = angle(index)
                        node(stage, index).position(x: middle.x + CGFloat(cos(turn)) * reach, y: middle.y + CGFloat(sin(turn)) * reach + 9)
                    }
                }
            }
            .aspectRatio(three ? 1.19 : 1.02, contentMode: .fit).frame(maxWidth: 380).frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityHidden(true)
            if cycle.stages.contains(where: { !$0.note.isEmpty }) {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(cycle.stages.indices, id: \.self) { index in
                        let stage = cycle.stages[index]
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(verbatim: "\(index + 1)").font(.caption2.weight(.heavy)).monospacedDigit().foregroundStyle(FigurePaint.color(stage.paint)).frame(minWidth: 11)
                            (Text(verbatim: stage.name + (stage.note.isEmpty ? "" : "  ")).font(.caption.weight(.semibold)) + Text(verbatim: stage.note).font(.caption).foregroundColor(.secondary))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: cycle.stages.contains { !$0.note.isEmpty } ? .contain : .ignore)
        .accessibilityLabel(Text(verbatim: "\(cycle.center) \(cycle.caption): " + cycle.stages.map(\.name).joined(separator: ", ")))
    }

    private func angle(_ index: Int) -> Double { (Double(index) / Double(cycle.stages.count) - 0.25) * 2 * .pi }

    private func node(_ stage: FigureCycle.Stage, _ index: Int) -> some View {
        let hue = FigurePaint.color(stage.paint)
        return VStack(spacing: 3) {
            Image(systemName: stage.symbol).font(.body.weight(.semibold)).foregroundStyle(.white).frame(width: 42, height: 42)
                .background(Circle().fill(LinearGradient(colors: [hue.opacity(0.8), hue], startPoint: .top, endPoint: .bottom)))
                .background(Circle().fill(Color(uiColorSafe: true)).padding(-5))
                .overlay(alignment: .topLeading) {
                    Text(verbatim: "\(index + 1)").font(.system(size: 10, weight: .heavy)).foregroundStyle(hue).frame(width: 16, height: 16)
                        .background(Circle().fill(Color(uiColorSafe: true))).overlay(Circle().strokeBorder(hue, lineWidth: 1.3)).offset(x: -4, y: -3)
                }
            Text(verbatim: stage.name).font(.system(size: 11, weight: .bold)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                .frame(width: 92, height: 27, alignment: .top)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(uiColorSafe: true).opacity(0.86)).padding(.horizontal, 8))
        }
    }

    private func ring(_ context: GraphicsContext, _ middle: CGPoint, _ reach: CGFloat) {
        let count = cycle.stages.count
        guard count > 1 else { return }
        if cycle.turns {
            // An arrow stops short of the disc, and of the name under it where it comes or goes from below.
            func gap(_ turn: Double, leaving: Bool) -> Double { (33 + 25 * max(0, leaving ? cos(turn) : -cos(turn))) / Double(reach) }
            for index in 0 ..< count {
                let next = angle(index) + 2 * .pi / Double(count)
                let start = angle(index) + gap(angle(index), leaving: true), end = next - gap(next, leaving: false)
                guard end > start else { continue }
                var arc = Path(); arc.addArc(center: middle, radius: reach, startAngle: .radians(start), endAngle: .radians(end - 0.05), clockwise: false)
                let hue = Color.primary.opacity(0.32)
                context.stroke(arc, with: .color(hue), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                let tip = CGPoint(x: middle.x + CGFloat(cos(end)) * reach, y: middle.y + CGFloat(sin(end)) * reach), way = end + .pi / 2 - 0.06
                var head = Path(); head.move(to: CGPoint(x: tip.x + CGFloat(cos(way + 2.5)) * 8, y: tip.y + CGFloat(sin(way + 2.5)) * 8)); head.addLine(to: tip); head.addLine(to: CGPoint(x: tip.x + CGFloat(cos(way - 2.5)) * 8, y: tip.y + CGFloat(sin(way - 2.5)) * 8))
                context.stroke(head, with: .color(hue), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            }
        } else {
            for index in 0 ..< count {
                let turn = angle(index); var spoke = Path()
                spoke.move(to: CGPoint(x: middle.x + CGFloat(cos(turn)) * reach * 0.5, y: middle.y + CGFloat(sin(turn)) * reach * 0.42)); spoke.addLine(to: CGPoint(x: middle.x + CGFloat(cos(turn)) * (reach - 25), y: middle.y + CGFloat(sin(turn)) * (reach - 25)))
                context.stroke(spoke, with: .color(FigurePaint.color(cycle.stages[index].paint).opacity(0.6)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
    }
}

// MARK: - Layers

/// Layers, the top one first: a pyramid that stands on its foundation, a funnel that lets less through at each
/// step, or a wall of equal courses. A wall numbered 1, 2, 3 is an order of things, each pointing to the next.
struct FigureStack: Equatable {
    enum Shape: Equatable { case pyramid, funnel, wall }
    struct Level: Equatable {
        let name: String
        var note = ""
        /// Written on the layer itself: a count, a rank. Short.
        var says = ""
        var paint = 0
        init(_ name: String, _ note: String = "", says: String = "", paint: Int = 1) { self.name = name; self.note = note; self.says = says; self.paint = paint }
    }
    var shape = Shape.pyramid
    let levels: [Level]
}

private struct FigureSlice: Shape {
    let top: CGFloat, bottom: CGFloat
    func path(in rect: CGRect) -> Path {
        let corner: CGFloat = 5, a = rect.width * top / 2, b = rect.width * bottom / 2, x = rect.midX
        var path = Path()
        path.move(to: CGPoint(x: x, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: x + a, y: rect.minY), tangent2End: CGPoint(x: x + b, y: rect.maxY), radius: corner)
        path.addArc(tangent1End: CGPoint(x: x + b, y: rect.maxY), tangent2End: CGPoint(x: x, y: rect.maxY), radius: corner)
        path.addArc(tangent1End: CGPoint(x: x - b, y: rect.maxY), tangent2End: CGPoint(x: x - a, y: rect.minY), radius: corner)
        path.addArc(tangent1End: CGPoint(x: x - a, y: rect.minY), tangent2End: CGPoint(x: x, y: rect.minY), radius: corner)
        path.closeSubpath()
        return path
    }
}

/// One of an order: its foot points into the next.
private struct FigureLink: Shape {
    let first: Bool, last: Bool
    func path(in rect: CGRect) -> Path {
        let dip = min(9, rect.width * 0.24), foot = last ? rect.maxY : rect.maxY - 1
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        if first { path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)) } else { path.addLine(to: CGPoint(x: rect.midX, y: rect.minY + dip)); path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)) }
        path.addLine(to: CGPoint(x: rect.maxX, y: foot))
        if last { path.addLine(to: CGPoint(x: rect.minX, y: foot)) } else { path.addLine(to: CGPoint(x: rect.midX, y: foot + dip)); path.addLine(to: CGPoint(x: rect.minX, y: foot)) }
        path.closeSubpath()
        return path
    }
}

struct FigureStackView: View {
    let stack: FigureStack
    @ScaledMetric(relativeTo: .caption) private var least: CGFloat = 40

    var body: some View {
        let ordered = stack.shape == .wall && stack.levels.allSatisfy { Int($0.says) != nil }, wide: CGFloat = ordered ? 38 : 124
        VStack(spacing: 4) {
            ForEach(stack.levels.indices, id: \.self) { index in
                let level = stack.levels[index], hue = FigurePaint.color(level.paint), ink = LinearGradient(colors: [hue.opacity(0.85), hue], startPoint: .top, endPoint: .bottom)
                HStack(spacing: 13) {
                    ZStack {
                        if ordered { FigureLink(first: index == 0, last: index == stack.levels.count - 1).fill(ink) } else { FigureSlice(top: edge(index), bottom: edge(index + 1)).fill(ink) }
                    }
                        .overlay {
                            Text(verbatim: level.says).font(.caption.weight(.heavy)).monospacedDigit().foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.55)
                                .offset(y: ordered && index < stack.levels.count - 1 ? 3 : 0)
                                .frame(maxWidth: wide * max(0.3, (edge(index) + edge(index + 1)) / 2) - 8).dynamicTypeSize(...DynamicTypeSize.xLarge)
                        }
                        .frame(width: wide)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: level.name).font(.caption.weight(.bold))
                        if !level.note.isEmpty { Text(verbatim: level.note).font(.caption2).foregroundStyle(.secondary) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, minHeight: least, alignment: .leading)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: [level.says, level.name, level.note].filter { !$0.isEmpty }.joined(separator: ", ")))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    /// How wide the layers are at the line above layer `index`, of the whole.
    private func edge(_ index: Int) -> CGFloat {
        let share = CGFloat(index) / CGFloat(max(stack.levels.count, 1))
        switch stack.shape {
        case .wall: return 1
        case .pyramid: return 0.3 + 0.7 * share
        case .funnel: return 1 - 0.7 * share
        }
    }
}

// MARK: - What two things share

struct FigureOverlap: Equatable {
    struct Side: Equatable {
        let name: String
        let holds: [String]
        var paint = 1
        init(_ name: String, _ holds: [String], _ paint: Int = 1) { self.name = name; self.holds = holds; self.paint = paint }
    }
    let left: Side
    let both: [String]
    let right: Side
}

struct FigureOverlapView: View {
    let overlap: FigureOverlap
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack { if typeSize > .xxLarge { stacked } else { drawn } }
            .environment(\.layoutDirection, .leftToRight)
    }

    private var drawn: some View {
        VStack(spacing: 7) {
            HStack { name(overlap.left); Spacer(minLength: 8); name(overlap.right) }.padding(.horizontal, 12)
            HStack(spacing: 6) { column(overlap.left.holds); column(overlap.both, bold: true); column(overlap.right.holds) }
                .padding(.horizontal, 9).padding(.vertical, 27)
                .frame(minHeight: 158)
                .fixedSize(horizontal: false, vertical: true)
                .background {
                    GeometryReader { geometry in
                        let wide = geometry.size.width * 0.665
                        ForEach([0, 1], id: \.self) { side in
                            let hue = FigurePaint.color(side == 0 ? overlap.left.paint : overlap.right.paint)
                            RoundedRectangle(cornerRadius: 60, style: .continuous).fill(hue.opacity(0.2))
                                .overlay(RoundedRectangle(cornerRadius: 60, style: .continuous).strokeBorder(hue, lineWidth: 1.8))
                                .frame(width: wide).offset(x: side == 0 ? 0 : geometry.size.width - wide)
                        }
                    }
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Both: \(overlap.both.joined(separator: "; ")). Only \(overlap.left.name): \(overlap.left.holds.joined(separator: "; ")). Only \(overlap.right.name): \(overlap.right.holds.joined(separator: "; "))."))
    }

    private func name(_ side: FigureOverlap.Side) -> some View {
        Text(verbatim: side.name).font(.caption.weight(.heavy)).foregroundStyle(FigurePaint.color(side.paint))
    }

    private func column(_ words: [String], bold: Bool = false) -> some View {
        VStack(spacing: 9) {
            ForEach(words, id: \.self) { word in
                Text(verbatim: word).font(bold ? .caption2.weight(.bold) : .caption2.weight(.medium)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 10) {
            list("Both", overlap.both, 2)
            list("Only \(overlap.left.name)", overlap.left.holds, overlap.left.paint)
            list("Only \(overlap.right.name)", overlap.right.holds, overlap.right.paint)
        }
    }

    private func list(_ title: String, _ words: [String], _ paint: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: title).font(.caption.weight(.heavy)).foregroundStyle(FigurePaint.color(paint))
            ForEach(words, id: \.self) { Text(verbatim: $0).font(.caption) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(11).frame(maxWidth: .infinity, alignment: .leading).figureBox(FigurePaint.color(paint))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The middle between two extremes

/// Questions two groups go wrong on from opposite sides, with what stands between them.
struct FigureBetween: Equatable {
    struct Row: Equatable {
        let on: String, less: String, middle: String, more: String
        init(_ on: String, _ less: String, _ middle: String, _ more: String) { self.on = on; self.less = less; self.middle = middle; self.more = more }
    }
    let rows: [Row]
    var less = "Too little"
    var middle = "The middle"
    var more = "Too much"
}

struct FigureBetweenView: View {
    let between: FigureBetween
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            if !typeSize.isAccessibilitySize {
                HStack(alignment: .bottom, spacing: 8) { head(between.less, 0); head(between.middle, 5); head(between.more, 0) }.accessibilityHidden(true)
            }
            ForEach(between.rows.indices, id: \.self) { index in
                let row = between.rows[index]
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: row.on).font(.caption.weight(.bold)).frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .center)
                    if typeSize.isAccessibilitySize {
                        ForEach([(between.less, row.less, 0), (between.middle, row.middle, 5), (between.more, row.more, 0)], id: \.0) { part in
                            (Text(verbatim: part.0 + "  ").font(.caption2.weight(.heavy)).foregroundColor(FigurePaint.color(part.2)) + Text(verbatim: part.1).font(.caption)).fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        track
                        HStack(alignment: .top, spacing: 8) { side(row.less); side(row.middle, bold: true); side(row.more) }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(row.on). \(between.less): \(row.less). \(between.middle): \(row.middle). \(between.more): \(row.more)."))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func head(_ words: String, _ paint: Int) -> some View {
        Text(verbatim: words).font(.caption2.weight(.heavy)).foregroundStyle(FigurePaint.color(paint)).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
    }

    private func side(_ words: String, bold: Bool = false) -> some View {
        Text(verbatim: words).font(bold ? .caption2.weight(.semibold) : .caption2).foregroundStyle(bold ? Color.primary : .secondary).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
    }

    private var track: some View {
        Canvas { context, size in
            let y = size.height / 2, low = FigurePaint.color(0), high = FigurePaint.color(5)
            context.fill(Path(roundedRect: CGRect(x: size.width / 6, y: y - 3, width: size.width * 2 / 3, height: 6), cornerRadius: 3),
                         with: .linearGradient(Gradient(colors: [low, low.opacity(0.35), high, low.opacity(0.35), low]), startPoint: CGPoint(x: size.width / 6, y: 0), endPoint: CGPoint(x: size.width * 5 / 6, y: 0)))
            for x in [size.width / 6, size.width * 5 / 6] {
                context.fill(Path(ellipseIn: CGRect(x: x - 6, y: y - 6, width: 12, height: 12)), with: .color(low))
                var cross = Path(); cross.move(to: CGPoint(x: x - 2.4, y: y - 2.4)); cross.addLine(to: CGPoint(x: x + 2.4, y: y + 2.4)); cross.move(to: CGPoint(x: x + 2.4, y: y - 2.4)); cross.addLine(to: CGPoint(x: x - 2.4, y: y + 2.4))
                context.stroke(cross, with: .color(.white), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
            context.fill(Path(ellipseIn: CGRect(x: size.width / 2 - 9, y: y - 9, width: 18, height: 18)), with: .color(high))
            var tick = Path(); tick.move(to: CGPoint(x: size.width / 2 - 4, y: y + 0.4)); tick.addLine(to: CGPoint(x: size.width / 2 - 1, y: y + 3.4)); tick.addLine(to: CGPoint(x: size.width / 2 + 4.2, y: y - 3.2))
            context.stroke(tick, with: .color(.white), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .frame(height: 20)
    }
}

// MARK: - Moments, true to their years

/// Moments down one line, as far apart as their years are, so a gap looks as long as it was.
struct FigureYears: Equatable {
    struct Moment: Equatable {
        let year: Double
        let when: String, name: String
        var note = ""
        var paint = 0
        init(_ year: Double, _ when: String, _ name: String, _ note: String = "", _ paint: Int = 1) { self.year = year; self.when = when; self.name = name; self.note = note; self.paint = paint }
    }
    let moments: [Moment]
    var height: CGFloat = 240
}

private struct MomentPlace: PreferenceKey {
    static let defaultValue: [Int: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) { value.merge(nextValue()) { $1 } }
}

/// Labels down a line, each beside its own place where there is room and below the one before where there is not.
private struct MomentsDown: Layout {
    /// Each one's share of the way down.
    let at: [Double]
    let height: CGFloat, gap: CGFloat

    private func tops(_ width: CGFloat, _ subviews: Subviews) -> (tops: [CGFloat], end: CGFloat) {
        var end: CGFloat = 0, tops: [CGFloat] = []
        for (index, label) in subviews.enumerated() {
            let top = max(CGFloat(at[index]) * height, end)
            tops.append(top); end = top + label.sizeThatFits(ProposedViewSize(width: width, height: nil)).height + gap
        }
        return (tops, end - gap)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 300
        return CGSize(width: width, height: max(tops(width, subviews).end, height))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (label, top) in zip(subviews, tops(bounds.width, subviews).tops) {
            label.place(at: CGPoint(x: bounds.minX, y: bounds.minY + top), proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}

struct FigureYearsView: View {
    let years: FigureYears
    @ScaledMetric(relativeTo: .caption) private var line: CGFloat = 15

    var body: some View {
        let first = years.moments.map(\.year).min() ?? 0, last = years.moments.map(\.year).max() ?? 1, share = years.moments.map { ($0.year - first) / max(last - first, 0.001) }
        MomentsDown(at: share, height: years.height, gap: 7) {
            ForEach(years.moments.indices, id: \.self) { index in
                let moment = years.moments[index]
                VStack(alignment: .leading, spacing: 0) {
                    (Text(verbatim: moment.when + "  ").font(.caption.weight(.heavy).monospacedDigit()).foregroundColor(FigurePaint.color(moment.paint)) + Text(verbatim: moment.name).font(.caption.weight(.semibold)))
                    if !moment.note.isEmpty { Text(verbatim: moment.note).font(.caption2).foregroundStyle(.secondary) }
                }
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                .anchorPreference(key: MomentPlace.self, value: .bounds) { [index: $0] }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.leading, 44)
        .backgroundPreferenceValue(MomentPlace.self) { places in
            GeometryReader { geometry in
                let tops = places.mapValues { geometry[$0].minY }
                Canvas { context, _ in
                    let x: CGFloat = 9, half = line / 2 + 1
                    var spine = Path(); spine.move(to: CGPoint(x: x, y: half)); spine.addLine(to: CGPoint(x: x, y: years.height + half))
                    context.stroke(spine, with: .color(.primary.opacity(0.2)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    for (index, moment) in years.moments.enumerated() {
                        let y = CGFloat(share[index]) * years.height + half, to = (tops[index] ?? y) + half, hue = FigurePaint.color(moment.paint)
                        var lead = Path(); lead.move(to: CGPoint(x: x, y: y)); lead.addLine(to: CGPoint(x: x + 9, y: y)); lead.addLine(to: CGPoint(x: x + 22, y: to)); lead.addLine(to: CGPoint(x: x + 30, y: to))
                        context.stroke(lead, with: .color(hue.opacity(0.75)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                        context.fill(Path(ellipseIn: CGRect(x: x - 6, y: y - 6, width: 12, height: 12)), with: .color(Color(uiColorSafe: true)))
                        context.fill(Path(ellipseIn: CGRect(x: x - 4.5, y: y - 4.5, width: 9, height: 9)), with: .color(hue))
                    }
                }
            }
            .accessibilityHidden(true)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - The parts of a whole

struct FigureShare: Equatable {
    struct Part: Equatable {
        let name: String
        let value: Double
        let says: String
        var paint = 0
        init(_ name: String, _ value: Double, _ says: String, _ paint: Int = 1) { self.name = name; self.value = value; self.says = says; self.paint = paint }
    }
    let parts: [Part]
}

struct FigureShareView: View {
    let share: FigureShare

    var body: some View {
        let whole = max(share.parts.reduce(0) { $0 + $1.value }, 0.0001)
        VStack(alignment: .leading, spacing: 11) {
            GeometryReader { geometry in
                let room = geometry.size.width - CGFloat(share.parts.count - 1) * 2
                HStack(spacing: 2) {
                    ForEach(share.parts.indices, id: \.self) { index in
                        let part = share.parts[index], wide = room * CGFloat(part.value / whole), hue = FigurePaint.color(part.paint)
                        ZStack {
                            Rectangle().fill(LinearGradient(colors: [hue.opacity(0.82), hue], startPoint: .top, endPoint: .bottom))
                            if wide > 34 { Text(verbatim: "\(Int((part.value / whole * 100).rounded()))%").font(.caption.weight(.heavy)).monospacedDigit().foregroundStyle(.white).dynamicTypeSize(...DynamicTypeSize.large) }
                        }
                        .frame(width: max(wide, 2))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
            .frame(height: 42).accessibilityHidden(true)
            VStack(spacing: 6) {
                ForEach(share.parts.indices, id: \.self) { index in
                    let part = share.parts[index]
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        RoundedRectangle(cornerRadius: 3).fill(FigurePaint.color(part.paint)).frame(width: 11, height: 11)
                        Text(verbatim: part.name).font(.caption.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Text(verbatim: part.says).font(.caption).monospacedDigit().foregroundStyle(.secondary).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - Levels

/// Columns against one set of levels, with the stretch each takes in: from the navel to the knee.
struct FigureBands: Equatable {
    struct Band: Equatable {
        /// Levels, counted from the top one, 0.
        let from: Double, to: Double
        var paint = 0
        init(_ from: Double, _ to: Double, _ paint: Int = 1) { self.from = from; self.to = to; self.paint = paint }
    }
    struct Column: Equatable {
        let name: String
        let bands: [Band]
        init(_ name: String, _ bands: [Band]) { self.name = name; self.bands = bands }
    }
    let levels: [String]
    let columns: [Column]
    var legend: [(String, Int)] = []

    static func == (a: Self, b: Self) -> Bool { a.levels == b.levels && a.columns == b.columns }
}

struct FigureBandsView: View {
    let bands: FigureBands

    var body: some View {
        let step: CGFloat = 34, tall = step * CGFloat(max(bands.levels.count - 1, 1))
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .bottom, spacing: 7) {
                VStack(alignment: .trailing, spacing: 0) {
                    ForEach(bands.levels.indices, id: \.self) { index in
                        Text(verbatim: bands.levels[index]).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1).fixedSize().frame(height: step)
                    }
                }
                .padding(.vertical, -step / 2 + 6)
                ForEach(bands.columns.indices, id: \.self) { index in
                    let column = bands.columns[index]
                    VStack(spacing: 7) {
                        Text(verbatim: column.name).font(.caption2.weight(.bold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        ZStack(alignment: .top) {
                            Capsule().fill(Color.primary.opacity(0.07))
                            ForEach(column.bands.indices, id: \.self) { piece in
                                let band = column.bands[piece], hue = FigurePaint.color(band.paint)
                                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(LinearGradient(colors: [hue.opacity(0.8), hue], startPoint: .top, endPoint: .bottom))
                                    .frame(height: CGFloat(band.to - band.from) * step).offset(y: CGFloat(band.from) * step)
                            }
                        }
                        .frame(width: 34, height: tall).padding(.vertical, 6)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .background(alignment: .bottom) {
                Canvas { context, size in
                    for index in bands.levels.indices {
                        let y = size.height - 6 - tall + CGFloat(index) * step
                        var line = Path(); line.move(to: CGPoint(x: 52, y: y)); line.addLine(to: CGPoint(x: size.width, y: y))
                        context.stroke(line, with: .color(.primary.opacity(0.13)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: bands.columns.map { column in
                "\(column.name): " + column.bands.map { "from \(level($0.from)) to \(level($0.to))" }.joined(separator: ", ")
            }.joined(separator: "; ")))
            if !bands.legend.isEmpty { FigureLegend(items: bands.legend) }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func level(_ value: Double) -> String { bands.levels[min(max(Int(value.rounded()), 0), bands.levels.count - 1)].lowercased() }
}

// MARK: - Where to stand

/// Small plans from above, the qiblah at the top: who stands where.
struct FigurePlans: Equatable {
    struct Spot: Equatable {
        /// Across the plan from its left and down it from its top, each 0 to 1.
        let x: Double, y: Double
        var paint = 1
        /// Drawn lying down, as a bier is, the head on the right.
        var lies = false
        init(_ x: Double, _ y: Double, _ paint: Int = 1, lies: Bool = false) { self.x = x; self.y = y; self.paint = paint; self.lies = lies }
    }
    struct Plan: Equatable {
        let name: String
        var note = ""
        let spots: [Spot]
        init(_ name: String, _ note: String = "", _ spots: [Spot]) { self.name = name; self.note = note; self.spots = spots }
    }
    let plans: [Plan]
    var legend: [(String, Int)] = []

    /// A row of `count` side by side at a height, centred on `x`.
    static func row(_ count: Int, _ y: Double, _ paint: Int = 1, x: Double = 0.5, gap: Double = 0.135) -> [Spot] {
        (0 ..< count).map { Spot(x + (Double($0) - Double(count - 1) / 2) * gap, y, paint) }
    }

    static func == (a: Self, b: Self) -> Bool { a.plans == b.plans }
}

struct FigurePlansView: View {
    let plans: FigurePlans
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = typeSize.isAccessibilitySize ? 1 : 2
        VStack(alignment: .leading, spacing: 11) {
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(Array(stride(from: 0, to: plans.plans.count, by: columns)), id: \.self) { start in
                    GridRow {
                        ForEach(start ..< min(start + columns, plans.plans.count), id: \.self) { index in tile(plans.plans[index]) }
                        if start + columns > plans.plans.count { Color.clear.gridCellUnsizedAxes([.horizontal, .vertical]) }
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            if !plans.legend.isEmpty { FigureLegend(items: plans.legend) }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func tile(_ plan: FigurePlans.Plan) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [.paint(0x3d7a6d), .paint(0x2c5a52)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                for line in 1 ..< 6 {
                    let y = size.height * (0.12 + CGFloat(line) * 0.16)
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.white.opacity(0.09)))
                }
                // The wall of the qiblah, and the niche in it.
                context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.055)), with: .color(.paint(0xe9dcc0)))
                var niche = Path(); niche.addArc(center: CGPoint(x: size.width / 2, y: size.height * 0.055), radius: size.height * 0.055, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
                context.fill(niche, with: .color(.paint(0xe9dcc0)))
                for spot in plan.spots {
                    let at = CGPoint(x: size.width * spot.x, y: size.height * spot.y), r = size.width * 0.052, hue = FigurePaint.color(spot.paint)
                    if spot.lies {
                        let bier = CGRect(x: at.x - r * 3, y: at.y - r * 0.9, width: r * 6, height: r * 1.8)
                        context.fill(Path(roundedRect: bier, cornerRadius: r * 0.9), with: .color(.paint(0xf6f1e6))); context.stroke(Path(roundedRect: bier, cornerRadius: r * 0.9), with: .color(.black.opacity(0.25)), lineWidth: 1)
                        // The head, on the right: so the right side is toward the qiblah.
                        context.fill(Path(ellipseIn: CGRect(x: bier.maxX - r * 1.6, y: at.y - r * 0.55, width: r * 1.1, height: r * 1.1)), with: .color(.paint(0x8a6238)))
                    } else {
                        context.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .color(hue))
                        context.stroke(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.9)), lineWidth: 1.5)
                    }
                }
            }
            .aspectRatio(1.32, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(verbatim: plan.name).font(.caption.weight(.bold))
            if !plan.note.isEmpty { Text(verbatim: plan.note).font(.caption2).foregroundStyle(.secondary) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(8).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .figureBox(.primary, strength: 0.06)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Two sides

/// Two sides back to back, a bar each way from the middle: the numbers at a battle.
struct FigureSides: Equatable {
    struct Row: Equatable {
        let name: String
        let left: Double, right: Double
        let saysLeft: String, saysRight: String
        init(_ name: String, _ left: Double, _ saysLeft: String, _ right: Double, _ saysRight: String) { self.name = name; self.left = left; self.right = right; self.saysLeft = saysLeft; self.saysRight = saysRight }
    }
    let left: String, right: String
    let rows: [Row]
    var leftPaint = 1, rightPaint = 0
    /// Every row on one scale; otherwise each row is measured on its own longer side.
    var together = false
}

struct FigureSidesView: View {
    let sides: FigureSides

    var body: some View {
        let most = max(sides.rows.flatMap { [$0.left, $0.right] }.max() ?? 1, 0.0001)
        VStack(spacing: 11) {
            HStack {
                Text(verbatim: sides.left).foregroundStyle(FigurePaint.color(sides.leftPaint)); Spacer(minLength: 10); Text(verbatim: sides.right).foregroundStyle(FigurePaint.color(sides.rightPaint)).multilineTextAlignment(.trailing)
            }
            .font(.caption.weight(.heavy)).fixedSize(horizontal: false, vertical: true)
            ForEach(sides.rows.indices, id: \.self) { index in
                let row = sides.rows[index], top = sides.together ? most : max(row.left, row.right, 0.0001)
                VStack(spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: row.saysLeft).font(.caption.weight(.semibold)).monospacedDigit().frame(maxWidth: .infinity, alignment: .leading)
                        Text(verbatim: row.name).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center).layoutPriority(1)
                        Text(verbatim: row.saysRight).font(.caption.weight(.semibold)).monospacedDigit().multilineTextAlignment(.trailing).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    GeometryReader { geometry in
                        let half = geometry.size.width / 2 - 1.5
                        HStack(spacing: 3) {
                            bar(half, row.left / top, sides.leftPaint, .trailing); bar(half, row.right / top, sides.rightPaint, .leading)
                        }
                    }
                    .frame(height: 14)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(row.name): \(sides.left), \(row.saysLeft); \(sides.right), \(row.saysRight)"))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func bar(_ room: CGFloat, _ share: Double, _ paint: Int, _ side: Alignment) -> some View {
        let hue = FigurePaint.color(paint), outer: CGFloat = 7
        return ZStack(alignment: side) {
            Rectangle().fill(Color.primary.opacity(0.06))
            Rectangle().fill(LinearGradient(colors: side == .trailing ? [hue, hue.opacity(0.75)] : [hue.opacity(0.75), hue], startPoint: .leading, endPoint: .trailing))
                .frame(width: share > 0 ? max(room * CGFloat(share), 4) : 0)
                .clipShape(EndsRounded(left: side == .trailing ? outer : 0, right: side == .trailing ? 0 : outer))
        }
        .frame(width: room)
        .clipShape(EndsRounded(left: side == .trailing ? outer : 0, right: side == .trailing ? 0 : outer))
    }
}

/// A bar rounded at one end only.
private struct EndsRounded: Shape {
    let left: CGFloat, right: CGFloat
    func path(in rect: CGRect) -> Path {
        let l = min(left, rect.height / 2, rect.width), r = min(right, rect.height / 2, rect.width)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + l, y: rect.minY)); path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY)); path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY)); path.addLine(to: CGPoint(x: rect.minX + l, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - l), control: CGPoint(x: rect.minX, y: rect.maxY)); path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + l))
        path.addQuadCurve(to: CGPoint(x: rect.minX + l, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Chains with a link missing

/// Chains of transmission under one set of heads, each link there, missing, unnamed or in doubt.
struct FigureLinks: Equatable {
    struct Row: Equatable {
        let name: String
        var note = ""
        /// One letter to a link, from the first head: "o" there, "x" missing, "?" hidden or in doubt, "2" a second beside it.
        let links: String
        var paint = 1
        init(_ name: String, _ note: String = "", _ links: String, _ paint: Int = 1) { self.name = name; self.note = note; self.links = links; self.paint = paint }
    }
    let heads: [String]
    let rows: [Row]
}

struct FigureLinksView: View {
    let links: FigureLinks

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            ForEach(links.rows.indices, id: \.self) { index in
                let row = links.rows[index]
                VStack(alignment: .leading, spacing: 5) {
                    (Text(verbatim: row.name + (row.note.isEmpty ? "" : "  ")).font(.caption.weight(.bold)) + Text(verbatim: row.note).font(.caption).foregroundColor(.secondary)).fixedSize(horizontal: false, vertical: true)
                    Canvas { context, size in chain(context, size, row) }.frame(height: 24)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(row.name). \(row.note)"))
            }
            HStack(alignment: .top, spacing: 0) {
                ForEach(links.heads, id: \.self) { head in
                    Text(verbatim: head).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.secondary).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func chain(_ context: GraphicsContext, _ size: CGSize, _ row: FigureLinks.Row) {
        let marks = Array(row.links), slot = size.width / CGFloat(max(links.heads.count, 1)), y = size.height / 2, hue = FigurePaint.color(row.paint), lost = FigurePaint.color(0)
        func x(_ index: Int) -> CGFloat { slot * (CGFloat(index) + 0.5) }
        for index in 1 ..< max(marks.count, 1) {
            let broken = marks[index] == "x" || marks[index - 1] == "x", doubt = marks[index] == "?" || marks[index - 1] == "?"
            var line = Path(); line.move(to: CGPoint(x: x(index - 1) + 11, y: y)); line.addLine(to: CGPoint(x: x(index) - 11, y: y))
            context.stroke(line, with: .color(broken ? lost.opacity(0.55) : hue.opacity(0.7)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, dash: broken || doubt ? [2, 5] : []))
        }
        for (index, mark) in marks.enumerated() {
            for lift: CGFloat in mark == "2" ? [-6.5, 6.5] : [0] {
                let r: CGFloat = mark == "2" ? 5.5 : 8.5, circle = Path(ellipseIn: CGRect(x: x(index) - r, y: y - r + lift, width: r * 2, height: r * 2))
                switch mark {
                case "x":
                    context.stroke(circle, with: .color(lost), style: StrokeStyle(lineWidth: 1.8, dash: [3, 3]))
                    context.draw(Text(verbatim: "\u{00D7}").font(.system(size: 13, weight: .heavy)).foregroundColor(lost), at: CGPoint(x: x(index), y: y))
                case "?":
                    context.fill(circle, with: .color(FigurePaint.color(2).opacity(0.25))); context.stroke(circle, with: .color(FigurePaint.color(2)), lineWidth: 1.8)
                    context.draw(Text(verbatim: "?").font(.system(size: 11, weight: .heavy)).foregroundColor(FigurePaint.color(2)), at: CGPoint(x: x(index), y: y))
                default:
                    context.fill(circle, with: .color(hue))
                }
            }
        }
    }
}

// MARK: - One thing divided

/// One thing and the kinds it divides into, each with what falls under it.
struct FigureSplit: Equatable {
    struct Branch: Equatable {
        let name: String
        var note = ""
        let holds: [String]
        var paint = 1
        init(_ name: String, _ note: String = "", _ holds: [String] = [], _ paint: Int = 1) { self.name = name; self.note = note; self.holds = holds; self.paint = paint }
    }
    let root: String
    var rootNote = ""
    let branches: [Branch]
}

struct FigureSplitView: View {
    let split: FigureSplit
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let down = typeSize > .xxLarge
        VStack(spacing: down ? 8 : 0) {
            VStack(spacing: 1) {
                Text(verbatim: split.root).font(.subheadline.weight(.bold))
                if !split.rootNote.isEmpty { Text(verbatim: split.rootNote).font(.caption2).foregroundStyle(.secondary) }
            }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16).padding(.vertical, 8).figureBox(.primary, strength: 0.08)
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
            if down {
                ForEach(split.branches.indices, id: \.self) { index in branch(split.branches[index]) }
            } else {
                Canvas { context, size in
                    let count = split.branches.count
                    for index in 0 ..< count {
                        let x = size.width * (CGFloat(index) + 0.5) / CGFloat(count), top = CGPoint(x: size.width / 2, y: 0)
                        var path = Path(); path.move(to: top); path.addCurve(to: CGPoint(x: x, y: size.height), control1: CGPoint(x: top.x, y: size.height * 0.75), control2: CGPoint(x: x, y: size.height * 0.25))
                        context.stroke(path, with: .color(FigurePaint.color(split.branches[index].paint).opacity(0.75)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    }
                }
                .frame(height: 28).accessibilityHidden(true)
                // The heads are one height, and so is what stands under them, whichever has the most words.
                Grid(horizontalSpacing: 7, verticalSpacing: 0) {
                    GridRow { ForEach(split.branches.indices, id: \.self) { index in head(split.branches[index]).clipShape(HalfRounded(top: true)) } }
                    GridRow { ForEach(split.branches.indices, id: \.self) { index in held(split.branches[index]).clipShape(HalfRounded(top: false)) } }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: split.branches.map { ([$0.name, $0.note].filter { !$0.isEmpty }.joined(separator: ", ")) + ": " + $0.holds.joined(separator: "; ") }.joined(separator: ". ")))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func branch(_ branch: FigureSplit.Branch) -> some View {
        VStack(spacing: 0) { head(branch); held(branch) }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .combine)
    }

    private func head(_ branch: FigureSplit.Branch) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: branch.name).font(.caption.weight(.bold)).foregroundStyle(.white)
            if !branch.note.isEmpty { Text(verbatim: branch.note).font(.caption2).foregroundStyle(.white.opacity(0.92)) }
        }
        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 6).padding(.vertical, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(FigurePaint.color(branch.paint))
    }

    private func held(_ branch: FigureSplit.Branch) -> some View {
        VStack(spacing: 6) {
            ForEach(branch.holds, id: \.self) { held in
                Text(verbatim: held).font(.caption2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 6)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, branch.holds.isEmpty ? 0 : 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(FigurePaint.color(branch.paint).opacity(0.13))
    }
}

// MARK: - One thing answered by another

/// Two columns of short words, each on the left leading to the one beside it.
struct FigurePairs: Equatable {
    struct Row: Equatable {
        let left: String, right: String
        /// Where the right is written, over its words: an āyah's number.
        var place = ""
        init(_ left: String, _ right: String, _ place: String = "") { self.left = left; self.right = right; self.place = place }
    }
    let left: String, right: String
    let rows: [Row]
    var leftPaint = 1, rightPaint = 2
}

struct FigurePairsView: View {
    let pairs: FigurePairs
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let down = typeSize.isAccessibilitySize
        VStack(spacing: down ? 16 : 8) {
            if !down {
                HStack(alignment: .bottom, spacing: 24) { head(pairs.left, pairs.leftPaint); head(pairs.right, pairs.rightPaint) }.accessibilityHidden(true)
            }
            ForEach(pairs.rows.indices, id: \.self) { index in
                let row = pairs.rows[index]
                Group {
                    if down {
                        VStack(spacing: 3) {
                            head(pairs.left, pairs.leftPaint); cell("", row.left, pairs.leftPaint)
                            FigureArrow(down: true).frame(width: 14, height: 16)
                            head(pairs.right, pairs.rightPaint); cell(row.place, row.right, pairs.rightPaint)
                        }
                    } else {
                        HStack(spacing: 3) {
                            cell("", row.left, pairs.leftPaint)
                            FigureArrow().frame(width: 18, height: 14)
                            cell(row.place, row.right, pairs.rightPaint)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(pairs.left): \(row.left). \(pairs.right): \([row.place, row.right].filter { !$0.isEmpty }.joined(separator: ", "))."))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.layoutDirection, .leftToRight)
    }

    private func head(_ words: String, _ paint: Int) -> some View {
        Text(verbatim: words).font(.caption.weight(.heavy)).foregroundStyle(FigurePaint.color(paint)).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
    }

    /// The two of a row fill its height, whichever has more words.
    private func cell(_ place: String, _ words: String, _ paint: Int) -> some View {
        VStack(spacing: 1) {
            if !place.isEmpty { Text(verbatim: place).font(.caption.weight(.heavy)).monospacedDigit() }
            Text(verbatim: words).font(.caption)
        }
        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 8).padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .figureBox(FigurePaint.color(paint), strength: 0.14)
    }
}

/// A card's head or its foot: rounded at that end only.
private struct HalfRounded: Shape {
    let top: Bool
    func path(in rect: CGRect) -> Path {
        let corner = min(12, rect.width / 2, rect.height), round = top ? rect.minY : rect.maxY, flat = top ? rect.maxY : rect.minY
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: flat))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: round), tangent2End: CGPoint(x: rect.maxX, y: round), radius: corner)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: round), tangent2End: CGPoint(x: rect.maxX, y: flat), radius: corner)
        path.addLine(to: CGPoint(x: rect.maxX, y: flat))
        path.closeSubpath()
        return path
    }
}

// MARK: - Where the Quran speaks of it

/// The 114 surahs in a row, each as tall as the ayahs in it that name one thing. Counted from the Hafs text
/// (Scripts/build_quran_mentions.py for words, ProphetFacts for the prophets), never typed.
struct FigureMentions: Equatable {
    /// A word of `QuranMentions`, or a prophet of `ProphetFacts` by his key.
    let key: String
    var paint = 1
    init(_ key: String, _ paint: Int = 1) { self.key = key; self.paint = paint }

    /// Ayahs by surah.
    var counts: [Int: Int] {
        if let word = QuranMentions.words[key] { return word.counts }
        return Dictionary(uniqueKeysWithValues: (ProphetFacts.named(key)?.surahs ?? []).map { ($0.number, $0.ayahs.count) })
    }
}

struct FigureMentionsInk: View {
    let mentions: FigureMentions
    static let height: CGFloat = 112

    var body: some View {
        let counts = mentions.counts, most = max(counts.values.max() ?? 1, 1)
        Canvas { context, size in
            let slot = size.width / 114, floor = size.height - 17, head: CGFloat = most > 1 ? 22 : 6, hue = FigurePaint.color(mentions.paint)
            context.fill(Path(roundedRect: CGRect(x: 0, y: floor + 1, width: size.width, height: 2), cornerRadius: 1), with: .color(.primary.opacity(0.18)))
            for (surah, count) in counts {
                let tall = max(CGFloat(count) / CGFloat(most) * (floor - head), 5), wide = max(slot * 0.86, 2.2), x = slot * (CGFloat(surah) - 0.5)
                context.fill(Path(roundedRect: CGRect(x: x - wide / 2, y: floor - tall, width: wide, height: tall), cornerRadius: min(wide / 2, 1.6)), with: .linearGradient(Gradient(colors: [hue, hue.opacity(0.65)]), startPoint: CGPoint(x: 0, y: floor - tall), endPoint: CGPoint(x: 0, y: floor)))
            }
            // The tallest says what it is, where one stands above the rest.
            if most > 1, let tallest = counts.filter({ $0.value == most }).keys.min() {
                let words = context.resolve(Text(verbatim: "\(most) in \(QuranMentions.surahNames[tallest - 1])").font(.system(size: 10.5, weight: .bold)).foregroundColor(.primary)), wide = words.measure(in: size).width
                context.draw(words, at: CGPoint(x: min(max(slot * (CGFloat(tallest) - 0.5), wide / 2), size.width - wide / 2), y: 9))
            }
            for tick in [1, 20, 40, 60, 80, 100, 114] {
                let words = context.resolve(Text(verbatim: "\(tick)").font(.system(size: 9.5, weight: .semibold)).foregroundColor(.secondary)), wide = words.measure(in: size).width
                context.draw(words, at: CGPoint(x: min(max(slot * (CGFloat(tick) - 0.5), wide / 2), size.width - wide / 2), y: floor + 11))
            }
        }
        .frame(height: Self.height)
        .environment(\.layoutDirection, .leftToRight)
    }

    /// "In 25 ayahs of 13 surahs", which stands over the row, with the surahs named when they are few.
    static func sum(_ counts: [Int: Int]) -> String {
        let ayahs = counts.values.reduce(0, +)
        let few = counts.count <= 4 ? ": " + counts.keys.sorted().map { QuranMentions.surahNames[$0 - 1] }.joined(separator: ", ") : ""
        return "In \(ayahs) \(ayahs == 1 ? "ayah" : "ayahs") of \(counts.count) \(counts.count == 1 ? "surah" : "surahs")\(few)"
    }
}
#endif
