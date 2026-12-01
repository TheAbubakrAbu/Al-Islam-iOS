#if os(iOS)
import UIKit

// A hadith's chain of narrators, and the tree of every chain of it, drawn on its share card
// (Abu, 2026-11-30: "allow me to share the Hadith Chain whether horizontal or vertical we can choose
// ... And then a toggle to show the full absolute chain of all Hadiths").
//
// The chain sheet and the tree page draw themselves in SwiftUI on paper (IsnadDiagram.swift,
// HadithIsnadTreeView.swift). A share card is Core Graphics on one of five grounds, so the same
// chains are laid out here as plain rectangles and lines and drawn in the card's own inks: nothing
// here reads a pack, it is handed the chain (`IsnadChain`) or the tree's layout
// (`HadithIsnadTreeLayout`) the pages already build.

/// Which chain a hadith's share carries.
enum HadithShareChain: String, CaseIterable {
    /// None.
    case off
    /// This narration's own chain, as its text gives it.
    case own
    /// Every chain of it and of the narrations that carry its text, merged into one tree.
    case all
}

/// Which way a shared chain runs.
enum HadithShareChainLayout: String, CaseIterable {
    /// From the Prophet ﷺ at the top down to the compiler.
    case vertical
    /// From the Prophet ﷺ at the right across to the compiler, as the Arabic reads.
    case horizontal
}

/// The faces a shared chain is set in, and what its chips measure by them.
struct ShareChainType {
    let arabic: UIFont
    let english: UIFont
    let detail: UIFont
    let verb: UIFont
    let verbEnglish: UIFont
    let count: UIFont

    /// `arabicFontName`: the share's Arabic face; a name with no font behind it ("Basic") takes the
    /// rounded system face.
    init(arabicFontName: String) {
        func face(_ size: CGFloat) -> UIFont {
            UIFont(name: arabicFontName, size: size) ?? UIFont.roundedSystemFont(ofSize: size)
        }
        arabic = face(16)
        verb = face(12.5)
        english = UIFont.roundedSystemFont(ofSize: 10.5, weight: .semibold)
        detail = UIFont.roundedSystemFont(ofSize: 10)
        verbEnglish = UIFont.roundedSystemFont(ofSize: 9.5)
        count = UIFont.roundedSystemFont(ofSize: 11, weight: .bold)
    }

    /// A line's height in a chip: the Quranic faces carry far more leading than a name needs.
    func line(_ font: UIFont) -> CGFloat { ceil(min(font.lineHeight, font.pointSize * 1.7)) }

    func chipHeight(english hasEnglish: Bool, detail hasDetail: Bool) -> CGFloat {
        12 + line(arabic) + (hasEnglish ? line(english) : 0) + (hasDetail ? line(detail) : 0)
    }

    func width(_ string: String, _ font: UIFont) -> CGFloat {
        string.isEmpty ? 0 : ceil((string as NSString).size(withAttributes: [.font: font]).width)
    }
}

/// A chain laid out: where each name stands and how the names are joined. Coordinates run from the
/// top left, whatever way the chain reads.
struct ShareChainDrawing {
    struct Chip {
        enum Style {
            /// The two ends, and the road a tree is drawn for: filled in the accent.
            case filled
            case tinted
            /// A compiler at the foot of a tree's road.
            case outlined
        }
        var frame: CGRect
        var arabic: String
        var english: String = ""
        var detail: String = ""
        var style: Style = .tinted
    }

    struct Link {
        var points: [CGPoint]
        var strong = true
        var dashed = false
        /// An arrowhead at the last point.
        var arrow = false
    }

    /// Words on a link (the word a narrator received it by), or a count in a pill.
    struct Label {
        var center: CGPoint
        var arabic: String = ""
        var english: String = ""
        var count: String = ""
    }

    var size: CGSize = .zero
    var chips: [Chip] = []
    var links: [Link] = []
    var labels: [Label] = []

    var isEmpty: Bool { chips.isEmpty }
}

// MARK: - One narration's chain

extension ShareChainDrawing {
    /// The chain top to bottom, as the chain sheet draws it: a row a generation, the word each
    /// received it by on the link above him, and where the collector gives it by more than one road
    /// the roads side by side until they meet again in him.
    static func vertical(_ chain: IsnadChain, width: CGFloat, type: ShareChainType) -> ShareChainDrawing {
        var out = ShareChainDrawing()
        let widestChip: CGFloat = 236
        let chipGap: CGFloat = 8
        let columnGap: CGFloat = 10

        /// One generation's chips, centred in the span; the first narrator at the right, as it reads.
        func place(_ layer: IsnadLayer, span: ClosedRange<CGFloat>, top: CGFloat, foot: Bool) -> CGFloat {
            let count = CGFloat(max(1, layer.nodes.count))
            let chipWidth = min(widestChip, (span.upperBound - span.lowerBound - (count - 1) * chipGap) / count)
            let rowWidth = chipWidth * count + chipGap * (count - 1)
            let height = layer.nodes.map { type.chipHeight(english: !$0.name.isEmpty, detail: !($0.detail ?? "").isEmpty) }.max()
                ?? type.chipHeight(english: false, detail: false)
            var x = (span.lowerBound + span.upperBound) / 2 + rowWidth / 2 - chipWidth
            for node in layer.nodes {
                let head = node.role == .prophet || node.role == .source
                out.chips.append(Chip(frame: CGRect(x: x, y: top, width: chipWidth, height: height),
                                      arabic: node.arabic, english: node.name, detail: node.detail ?? "",
                                      style: head || foot ? .filled : .tinted))
                x -= chipWidth + chipGap
            }
            return top + height
        }

        /// The link down to `layer` from `from`, carrying the word it was received by; the y its chips start at.
        func link(x: CGFloat, from: CGFloat, to layer: IsnadLayer) -> CGFloat {
            guard !layer.title.isEmpty else {
                out.links.append(Link(points: [CGPoint(x: x, y: from + 2), CGPoint(x: x, y: from + 16)], arrow: true))
                return from + 18
            }
            let labelHeight = type.line(type.verb)
            out.links.append(Link(points: [CGPoint(x: x, y: from + 2), CGPoint(x: x, y: from + 7)]))
            out.labels.append(Label(center: CGPoint(x: x, y: from + 9 + labelHeight / 2), arabic: layer.title, english: layer.subtitle ?? ""))
            out.links.append(Link(points: [CGPoint(x: x, y: from + 11 + labelHeight), CGPoint(x: x, y: from + 19 + labelHeight)], arrow: true))
            return from + 21 + labelHeight
        }

        /// A run of generations in one span; nil `above` opens the chain.
        func column(_ layers: [IsnadLayer], span: ClosedRange<CGFloat>, above: CGFloat?, foot: Bool = false) -> CGFloat? {
            var bottom = above
            let x = (span.lowerBound + span.upperBound) / 2
            for layer in layers {
                let top = bottom.map { link(x: x, from: $0, to: layer) } ?? 0
                bottom = place(layer, span: span, top: top, foot: foot)
            }
            return bottom
        }

        let full: ClosedRange<CGFloat> = 0...width
        var bottom = column(chain.top, span: full, above: nil)
        if chain.branches.count == 1 {
            bottom = column(chain.branches[0].layers, span: full, above: bottom)
        } else if chain.branches.count > 1 {
            let count = CGFloat(chain.branches.count)
            let columnWidth = (width - (count - 1) * columnGap) / count
            // The first road at the right.
            let spans: [ClosedRange<CGFloat>] = chain.branches.indices.map { index in
                let upper = width - CGFloat(index) * (columnWidth + columnGap)
                return (upper - columnWidth)...upper
            }
            let centers = spans.map { ($0.lowerBound + $0.upperBound) / 2 }
            let bar = bottom.map { $0 + 10 }
            if let bottom, let bar, let first = centers.first, let last = centers.last {
                out.links.append(Link(points: [CGPoint(x: width / 2, y: bottom + 2), CGPoint(x: width / 2, y: bar)]))
                out.links.append(Link(points: [CGPoint(x: first, y: bar), CGPoint(x: last, y: bar)]))
            }
            var feet: [CGFloat] = []
            for (index, branch) in chain.branches.enumerated() {
                // The leg starts on the bar, so the link's own 2 point lift is taken back.
                feet.append(column(branch.layers, span: spans[index], above: bar.map { $0 - 2 }) ?? (bar ?? 0))
            }
            if !chain.bottom.isEmpty, let lowest = feet.max(), let first = centers.first, let last = centers.last {
                // The roads close again in the collector.
                let meet = lowest + 12
                for (index, foot) in feet.enumerated() {
                    out.links.append(Link(points: [CGPoint(x: centers[index], y: foot + 2), CGPoint(x: centers[index], y: meet)]))
                }
                out.links.append(Link(points: [CGPoint(x: first, y: meet), CGPoint(x: last, y: meet)]))
                // The collector's link lifts 2 points off what it starts from: it starts on the bar.
                bottom = meet - 2
            } else {
                bottom = feet.max()
            }
        }
        bottom = column(chain.bottom, span: full, above: bottom, foot: true)
        out.size = CGSize(width: width, height: ceil(bottom ?? 0))
        return out
    }

    /// The chain across, as the Arabic reads: from the Prophet ﷺ at the right, each narrator to the
    /// left of the one he received it from. A chain longer than a row snakes: at the row's end it
    /// turns down, and the next row runs back the other way, so the line from one narrator to the
    /// next is never broken. Every chip of a road is one width, so the turns stand under each other.
    /// It is laid out `across` points wide (the card grows to hold it: a row of names a phone's
    /// width could not hold beside one another), or `width` where that is wider. A chain the
    /// collector gives by more than one road is drawn road by road, each from the Prophet ﷺ down.
    static func horizontal(_ chain: IsnadChain, width: CGFloat, type: ShareChainType, across: CGFloat = 640) -> ShareChainDrawing {
        var out = ShareChainDrawing()
        let room = max(width, across)
        let arrow: CGFloat = 28
        let rowGap: CGFloat = 26
        let roadGap: CGFloat = 30

        struct Step {
            var arabic: String
            var english: String
            var detail: String
            var style: Chip.Style
        }

        let roads: [[(layer: IsnadLayer, foot: Bool)]] = {
            let top = chain.top.map { ($0, false) }
            let foot = chain.bottom.map { ($0, true) }
            if chain.branches.count > 1 {
                return chain.branches.map { top + $0.layers.map { ($0, false) } + foot }
            }
            return [top + (chain.branches.first?.layers ?? []).map { ($0, false) } + foot]
        }()

        var y: CGFloat = 0
        var drawn: CGFloat = 0
        for (roadIndex, road) in roads.enumerated() {
            if roadIndex > 0 {
                // A faint rule between two roads.
                out.links.append(Link(points: [CGPoint(x: room * 0.3, y: y + roadGap / 2), CGPoint(x: room * 0.7, y: y + roadGap / 2)],
                                      strong: false))
                y += roadGap
            }
            // One chip a generation: narrators the text joins ("فلان وفلان") share theirs.
            let steps: [Step] = road.compactMap { entry in
                let nodes = entry.layer.nodes
                guard !nodes.isEmpty else { return nil }
                let head = nodes.contains { $0.role == .prophet || $0.role == .source }
                return Step(arabic: nodes.map(\.arabic).joined(separator: " و "),
                            english: nodes.map(\.name).filter { !$0.isEmpty }.joined(separator: " & "),
                            detail: nodes.count == 1 ? (nodes[0].detail ?? "") : "",
                            style: head || entry.foot ? .filled : .tinted)
            }
            guard !steps.isEmpty else { continue }
            // One width for the road: its widest name, within bounds (a longer one is drawn smaller).
            let natural = steps.map { max(type.width($0.arabic, type.arabic), type.width($0.english, type.english),
                                          type.width($0.detail, type.detail)) + 24 }.max() ?? 120
            let chipWidth = min(190, max(84, natural), room)
            let perRow = max(1, min(steps.count, Int((room + arrow) / (chipWidth + arrow))))
            let height = steps.map { type.chipHeight(english: !$0.english.isEmpty, detail: !$0.detail.isEmpty) }.max() ?? 40
            let rowWidth = CGFloat(perRow) * chipWidth + CGFloat(perRow - 1) * arrow
            let left = ((room - rowWidth) / 2).rounded()
            drawn = max(drawn, rowWidth)

            /// Where the chip in `slot` of a row stands: slot 0 at the right on a row read right to
            /// left, at the left on the row that runs back.
            func x(slot: Int, row: Int) -> CGFloat {
                let fromLeft = row.isMultiple(of: 2) ? perRow - 1 - slot : slot
                return left + CGFloat(fromLeft) * (chipWidth + arrow)
            }
            for (index, step) in steps.enumerated() {
                let row = index / perRow, slot = index % perRow
                let top = y + CGFloat(row) * (height + rowGap)
                let frame = CGRect(x: x(slot: slot, row: row), y: top, width: chipWidth, height: height)
                out.chips.append(Chip(frame: frame, arabic: step.arabic, english: step.english, detail: step.detail, style: step.style))
                guard index < steps.count - 1 else { continue }
                if slot < perRow - 1 {
                    // On along the row: leftward on a row read right to left, rightward on the way back.
                    let leftward = row.isMultiple(of: 2)
                    let from = leftward ? frame.minX - 4 : frame.maxX + 4
                    let to = leftward ? frame.minX - arrow + 4 : frame.maxX + arrow - 4
                    out.links.append(Link(points: [CGPoint(x: from, y: frame.midY), CGPoint(x: to, y: frame.midY)], arrow: true))
                } else {
                    // The turn: down from the row's last chip to the first of the next, under it.
                    out.links.append(Link(points: [CGPoint(x: frame.midX, y: frame.maxY + 4), CGPoint(x: frame.midX, y: frame.maxY + rowGap - 4)],
                                          arrow: true))
                }
            }
            let rows = (steps.count + perRow - 1) / perRow
            y += CGFloat(rows) * height + CGFloat(rows - 1) * rowGap
        }
        // As wide as its widest road, so the card grows no wider than the chain needs.
        let trim = ((room - drawn) / 2).rounded()
        if trim > 0 {
            for index in out.chips.indices { out.chips[index].frame.origin.x -= trim }
            for index in out.links.indices { out.links[index].points = out.links[index].points.map { CGPoint(x: $0.x - trim, y: $0.y) } }
        }
        out.size = CGSize(width: max(1, drawn), height: ceil(y))
        return out
    }
}

// MARK: - The tree of every chain

extension ShareChainDrawing {
    /// The tree as its page lays it out (`HadithIsnadTreeLayout`): a row a generation and a column a
    /// road, this narration's own road a straight line at the right. `horizontal` turns it on its
    /// side: a column a generation from the Prophet ﷺ at the right, a row a road.
    static func tree(_ layout: HadithIsnadTreeLayout, labels: HadithIsnadTreeLabels, horizontal: Bool) -> ShareChainDrawing {
        typealias Tree = HadithIsnadTreeLayout
        var out = ShareChainDrawing()
        let placed = layout.placed
        guard !placed.isEmpty else { return out }
        let chipWidth = Tree.chipWidth, chipHeight = layout.chipHeight

        // Where each chip stands. Upright, the page's own places; on its side, its row and column swapped.
        var centers = placed.map(\.center)
        var size = layout.size
        let strip: CGFloat = 30
        let across = chipWidth + 30, down = chipHeight + 12
        if horizontal {
            let depths = placed.map { Int((($0.center.y - Tree.inset - chipHeight / 2) / layout.rowPitch).rounded()) }
            let roads = placed.map { Int(((layout.width - Tree.inset - Tree.rail - $0.center.x) / Tree.columnPitch - 0.5).rounded()) }
            let deepest = depths.max() ?? 0
            let widthAcross = CGFloat(deepest + 1) * across - 30 + 2 * Tree.inset
            size = CGSize(width: widthAcross, height: strip + CGFloat(max(1, layout.roads)) * down - 12 + 2 * Tree.inset)
            centers = placed.indices.map { index in
                CGPoint(x: widthAcross - Tree.inset - chipWidth / 2 - CGFloat(depths[index]) * across,
                        y: strip + Tree.inset + chipHeight / 2 + CGFloat(roads[index]) * down)
            }
            // Each level's count over its column.
            var seen: Set<Int> = []
            for index in placed.indices where placed[index].node.kind == .narrator && seen.insert(depths[index]).inserted {
                if let level = layout.levels.first(where: { $0.depth == depths[index] }) {
                    out.labels.append(Label(center: CGPoint(x: centers[index].x, y: strip / 2 + 2), count: level.count.formatted()))
                }
            }
        } else {
            for level in layout.levels {
                out.labels.append(Label(center: CGPoint(x: layout.railX, y: level.y), count: level.count.formatted()))
            }
        }
        out.size = size

        for (index, item) in placed.enumerated() {
            let node = item.node
            let frame = CGRect(x: centers[index].x - chipWidth / 2, y: centers[index].y - chipHeight / 2, width: chipWidth, height: chipHeight)
            switch node.kind {
            case .root:
                out.chips.append(Chip(frame: frame, arabic: "رَسُولُ اللَّهِ ﷺ", english: HadithIsnadEnglish.prophet, style: .filled))
            case .narrator:
                let arabic = node.narratorID.flatMap { labels.names[$0] }.flatMap { $0.isEmpty ? nil : $0 } ?? node.text
                let english = node.narratorID.flatMap { labels.english[$0] } ?? HadithIsnadEnglish.relation(node.text) ?? ""
                out.chips.append(Chip(frame: frame, arabic: arabic, english: english, style: item.highlighted ? .filled : .tinted))
            case .compiler:
                let compiler = labels.compilers[node.slug] ?? HadithCatalogBook.bySlug[node.slug]?.arabicTitle ?? node.slug
                let shown = node.refs.prefix(3).map { ref in
                    HadithCatalogBook.displayNumber(labels.numbers["\(node.slug):\(ref.idInBook)"] ?? String(ref.idInBook))
                }
                let detail = shown.joined(separator: ", ") + (node.refs.count > 3 ? " +\(node.refs.count - 3)" : "")
                out.chips.append(Chip(frame: frame, arabic: compiler, english: HadithIsnadEnglish(slug: node.slug).compiler, detail: detail,
                                      style: item.highlighted ? .filled : .outlined))
            }

            // The link from the narrator above: this narration's road strong, the rest faint; dashed
            // from the root where no narration beneath names the Prophet ﷺ.
            guard let parent = item.parent, placed.indices.contains(parent) else { continue }
            let above = placed[parent]
            let strong = item.highlighted && above.highlighted
            let dashed = above.node.kind == .root && !node.raised
            var points: [CGPoint]
            if horizontal {
                let start = CGPoint(x: centers[parent].x - chipWidth / 2, y: centers[parent].y)
                let end = CGPoint(x: centers[index].x + chipWidth / 2, y: centers[index].y)
                points = [start]
                if abs(start.y - end.y) >= 0.5 {
                    let middle = (start.x + end.x) / 2
                    points += [CGPoint(x: middle, y: start.y), CGPoint(x: middle, y: end.y)]
                }
                points.append(end)
            } else {
                let start = CGPoint(x: centers[parent].x, y: centers[parent].y + chipHeight / 2)
                let end = CGPoint(x: centers[index].x, y: centers[index].y - chipHeight / 2)
                points = [start]
                if abs(start.x - end.x) >= 0.5 {
                    let middle = (start.y + end.y) / 2
                    points += [CGPoint(x: start.x, y: middle), CGPoint(x: end.x, y: middle)]
                }
                points.append(end)
            }
            out.links.append(Link(points: points, strong: strong, dashed: dashed))
        }
        // The strong road over the faint ones.
        out.links.sort { !$0.strong && $1.strong }
        return out
    }
}

// MARK: - Drawing

extension ShareChainDrawing {
    /// The drawing as a piece of a share card, in the card's inks. `minimumScale`: how small the
    /// card may draw it before the card grows wider instead (a tree's names stay readable).
    func diagram(inks: ShareCardInks, type: ShareChainType, minimumScale: CGFloat = 0.62) -> ShareCardDiagram {
        let drawing = self
        return ShareCardDiagram(size: size, minimumScale: minimumScale) { cg in
            drawing.draw(in: cg, inks: inks, type: type)
        }
    }

    private func draw(in cg: CGContext, inks: ShareCardInks, type: ShareChainType) {
        let palette = inks.palette
        let accent = inks.accent
        // What reads on the accent itself: the darker or the lighter end, whichever stands clearer.
        let onAccent: UIColor = ShareInk.contrast(.white, on: accent) >= ShareInk.contrast(UIColor(white: 0.08, alpha: 1), on: accent)
            ? .white : UIColor(white: 0.08, alpha: 1)

        // Links, under the chips.
        cg.setLineCap(.round)
        cg.setLineJoin(.round)
        for link in links where link.points.count >= 2 {
            cg.saveGState()
            cg.setStrokeColor(accent.withAlphaComponent(link.strong ? 0.85 : 0.42).cgColor)
            cg.setLineWidth(link.strong ? 2 : 1.5)
            if link.dashed { cg.setLineDash(phase: 0, lengths: [5, 5]) }
            cg.move(to: link.points[0])
            for point in link.points.dropFirst() { cg.addLine(to: point) }
            cg.strokePath()
            if link.arrow, let tip = link.points.last {
                let before = link.points[link.points.count - 2]
                let angle = atan2(tip.y - before.y, tip.x - before.x)
                let reach: CGFloat = 4.5
                cg.setLineDash(phase: 0, lengths: [])
                for side: CGFloat in [-1, 1] {
                    cg.move(to: tip)
                    cg.addLine(to: CGPoint(x: tip.x - reach * cos(angle + side * 0.6), y: tip.y - reach * sin(angle + side * 0.6)))
                }
                cg.strokePath()
            }
            cg.restoreGState()
        }

        // Chips.
        for chip in chips {
            let path = UIBezierPath(roundedRect: chip.frame, cornerRadius: min(13, chip.frame.height / 2))
            let nameInk: UIColor, secondInk: UIColor, detailInk: UIColor
            switch chip.style {
            case .filled:
                cg.setFillColor(accent.cgColor)
                cg.addPath(path.cgPath)
                cg.fillPath()
                nameInk = onAccent
                secondInk = onAccent.withAlphaComponent(0.9)
                detailInk = onAccent.withAlphaComponent(0.82)
            case .tinted, .outlined:
                cg.setFillColor(accent.withAlphaComponent(palette.isDark ? 0.16 : 0.12).cgColor)
                cg.addPath(path.cgPath)
                cg.fillPath()
                cg.setStrokeColor(accent.withAlphaComponent(chip.style == .outlined ? 0.6 : 0.22).cgColor)
                cg.setLineWidth(chip.style == .outlined ? 1.5 : 1)
                cg.addPath(UIBezierPath(roundedRect: chip.frame.insetBy(dx: 0.5, dy: 0.5), cornerRadius: min(12.5, chip.frame.height / 2)).cgPath)
                cg.strokePath()
                nameInk = accent
                secondInk = palette.text.withAlphaComponent(0.88)
                detailInk = palette.caption
            }
            var lines: [(String, UIFont, UIColor, Bool)] = [(chip.arabic, type.arabic, nameInk, true)]
            if !chip.english.isEmpty { lines.append((chip.english, type.english, secondInk, false)) }
            if !chip.detail.isEmpty { lines.append((chip.detail, type.detail, detailInk, Self.isArabic(chip.detail))) }
            let total = lines.reduce(CGFloat(0)) { $0 + type.line($1.1) }
            var y = chip.frame.midY - total / 2
            for line in lines {
                let height = type.line(line.1)
                Self.drawLine(line.0, font: line.1, color: line.2, rightToLeft: line.3,
                              in: CGRect(x: chip.frame.minX + 7, y: y, width: chip.frame.width - 14, height: height))
                y += height
            }
        }

        // Words on the links, and the counts.
        for label in labels {
            if !label.count.isEmpty {
                let text = NSAttributedString(string: label.count, attributes: [.font: type.count, .foregroundColor: accent])
                let words = text.size()
                let rect = CGRect(x: label.center.x - max(26, ceil(words.width) + 12) / 2, y: label.center.y - 11,
                                  width: max(26, ceil(words.width) + 12), height: 22)
                cg.setFillColor(accent.withAlphaComponent(0.16).cgColor)
                cg.addPath(UIBezierPath(roundedRect: rect, cornerRadius: 11).cgPath)
                cg.fillPath()
                cg.setStrokeColor(accent.withAlphaComponent(0.45).cgColor)
                cg.setLineWidth(1)
                cg.addPath(UIBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 10.5).cgPath)
                cg.strokePath()
                text.draw(at: CGPoint(x: rect.midX - ceil(words.width) / 2, y: rect.midY - ceil(words.height) / 2))
                continue
            }
            // "حَدَّثَنَا · narrated to us": the Arabic, then its meaning, on one line at the link.
            let line = NSMutableAttributedString(string: label.arabic, attributes: [.font: type.verb, .foregroundColor: palette.text.withAlphaComponent(0.85)])
            if !label.english.isEmpty {
                line.append(NSAttributedString(string: "  " + label.english, attributes: [.font: type.verbEnglish, .foregroundColor: palette.caption]))
            }
            let words = line.size()
            let height = type.line(type.verb)
            line.draw(with: CGRect(x: label.center.x - ceil(words.width) / 2, y: label.center.y - height / 2, width: ceil(words.width) + 2, height: height + 4),
                      options: [.usesLineFragmentOrigin], context: nil)
        }
    }

    private static func isArabic(_ string: String) -> Bool {
        string.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
    }

    /// One line in a chip: at its size where it fits, smaller where it does not, cut with an
    /// ellipsis where even that is too wide.
    private static func drawLine(_ string: String, font: UIFont, color: UIColor, rightToLeft: Bool, in rect: CGRect) {
        var font = font
        let natural = (string as NSString).size(withAttributes: [.font: font]).width
        if natural > rect.width, natural > 0 {
            font = font.withSize(font.pointSize * max(0.64, rect.width / natural))
        }
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingTail
        style.baseWritingDirection = rightToLeft ? .rightToLeft : .leftToRight
        let line = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
        let height = ceil(min(font.lineHeight, font.pointSize * 1.7))
        // Centred on the line's own height: a face with deep leading would otherwise sit low.
        let drawn = ceil(line.boundingRect(with: CGSize(width: rect.width, height: .greatestFiniteMagnitude),
                                           options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil).height)
        line.draw(with: CGRect(x: rect.minX, y: rect.midY - min(drawn, height * 1.6) / 2, width: rect.width, height: max(drawn, height)),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
    }
}
#endif
