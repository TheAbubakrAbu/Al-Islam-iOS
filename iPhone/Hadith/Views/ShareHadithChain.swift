#if os(iOS)
import UIKit

// A hadith's chain of narrators, and the tree of every chain of it, drawn on its share card
// (Abu, 2026-11-30: "allow me to share the Hadith Chain whether horizontal or vertical we can choose
// ... And then a toggle to show the full absolute chain of all Hadiths"; then, 2026-12-01: "Maybe we
// should only have one chain of narration type of sharing and it'll be a mix of what we have"). ONE
// chain now: the tree of every chain of the narration, upright, with this narration's own road
// straight down the middle from the Prophet ﷺ and the word each of its narrators received it by on
// its links, the other roads branching off to either side; a narration with no tree, its own chain
// down the card. The chain across the card, and the tree on its side, are gone.
//
// The chain sheet and the tree page draw themselves in SwiftUI on paper (IsnadDiagram.swift,
// HadithIsnadTreeView.swift). A share card is Core Graphics on one of five grounds, so the same
// chains are laid out here as plain rectangles and lines and drawn in the card's own inks: nothing
// here reads a pack, it is handed the chain (`IsnadChain`) or the tree's layout
// (`HadithIsnadTreeLayout`) the pages already build.

/// Whether a hadith's share carries a chain. The sheet offers one switch (`.all` when on): the
/// share draws the tree where the narration has one and its own chain where it has only that.
enum HadithShareChain: String, CaseIterable {
    /// None.
    case off
    /// This narration's own chain, as its text gives it.
    case own
    /// Every chain of it and of the narrations that carry its text, merged into one tree.
    case all
}

/// How a chain is written in the shared TEXT: a line a road with arrows, or a numbered list.
enum HadithShareChainLayout: String, CaseIterable {
    case vertical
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
        /// The English runs on to as many as three lines (a group of names in the tree of the qiraat).
        var wraps = false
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
}

// MARK: - The tree of every chain

extension ShareChainDrawing {
    /// The gap between generations a shared tree is laid out with: room for the word on the middle
    /// road's links when there is a chain to take them from, the page's own 22 points otherwise.
    static func treeGap(words: Bool) -> CGFloat { words ? 52 : 22 }

    /// The tree as its page lays it out (`HadithIsnadTreeLayout`): a row a generation and a column a
    /// road, this narration's own road straight down the middle. `chain`, the narration's own chain,
    /// puts the word each narrator of that road received it by on the link into him, as the chain
    /// down the card carries it (the layout should then have `treeGap(words: true)`), so the shared
    /// tree is the chain and every other road of it at once.
    static func tree(_ layout: HadithIsnadTreeLayout, labels: HadithIsnadTreeLabels, chain: IsnadChain? = nil,
                     type: ShareChainType? = nil) -> ShareChainDrawing {
        typealias Tree = HadithIsnadTreeLayout
        var out = ShareChainDrawing()
        let placed = layout.placed
        guard !placed.isEmpty else { return out }
        let chipWidth = Tree.chipWidth, chipHeight = layout.chipHeight
        out.size = layout.size
        for level in layout.levels {
            out.labels.append(Label(center: CGPoint(x: layout.railX, y: level.y), count: level.count.formatted()))
        }

        // The word each narrator of this narration's road received it by, from its own chain: by the
        // narrator's id, and the compiler's from the chain's foot.
        var words: [Int: (arabic: String, english: String)] = [:]
        var compilerWord: (arabic: String, english: String)?
        if let chain {
            let layers = chain.top + chain.branches.flatMap(\.layers) + chain.bottom
            for layer in layers where !layer.title.isEmpty {
                for node in layer.nodes {
                    if let id = node.narratorID, words[id] == nil { words[id] = (layer.title, layer.subtitle ?? "") }
                }
            }
            if let foot = (chain.bottom.last ?? layers.last), !foot.title.isEmpty {
                compilerWord = (foot.title, foot.subtitle ?? "")
            }
        }
        func word(_ item: Tree.Placed) -> (arabic: String, english: String)? {
            guard item.highlighted else { return nil }
            switch item.node.kind {
            case .narrator: return item.node.narratorID.flatMap { words[$0] }
            case .compiler: return compilerWord
            case .root: return nil
            }
        }
        let wordHeight = type.map { $0.line($0.verb) } ?? 22

        for (index, item) in placed.enumerated() {
            let node = item.node
            let frame = CGRect(x: item.center.x - chipWidth / 2, y: item.center.y - chipHeight / 2, width: chipWidth, height: chipHeight)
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
            let start = CGPoint(x: above.center.x, y: above.center.y + chipHeight / 2)
            let end = CGPoint(x: item.center.x, y: item.center.y - chipHeight / 2)
            if abs(start.x - end.x) < 0.5 {
                if strong, let said = word(item) {
                    // Down the middle road: the word on the link, the line broken round it, the arrow
                    // into the narrator who received it.
                    let fork = start.y + 9
                    let center = (fork + end.y) / 2
                    out.links.append(Link(points: [CGPoint(x: start.x, y: start.y + 2), CGPoint(x: start.x, y: center - wordHeight / 2 - 2)],
                                          strong: true, dashed: dashed))
                    out.labels.append(Label(center: CGPoint(x: start.x, y: center), arabic: said.arabic, english: said.english))
                    out.links.append(Link(points: [CGPoint(x: start.x, y: center + wordHeight / 2 + 2), CGPoint(x: end.x, y: end.y - 2)],
                                          strong: true, dashed: dashed, arrow: true))
                } else {
                    out.links.append(Link(points: [start, end], strong: strong, dashed: dashed))
                }
            } else {
                // A fork: down from the narrator, across, and down to the road. Off the middle road
                // the bar runs high, clear of the word written lower on its link.
                let bar = above.highlighted && !words.isEmpty ? start.y + 9 : (start.y + end.y) / 2
                out.links.append(Link(points: [start, CGPoint(x: start.x, y: bar), CGPoint(x: end.x, y: bar), end],
                                      strong: strong, dashed: dashed))
            }
        }
        // The strong road over the faint ones.
        out.links.sort { !$0.strong && $1.strong }
        return out
    }
}

// MARK: - The chains of the qiraat

extension ShareChainDrawing {
    /// A reading's chains as the tree of the ten lays them out (`QiraatTreeLayout`): the riwayah down
    /// the middle filled, the Companions and the Successors as one chip each with their names, its twin
    /// narrator branching off beside it, each row's count in the rail. A shared ayah draws its own
    /// imam's (Abu, 2026-12-01: "would be fire if I could also share qiraah chains").
    static func qiraat(_ layout: QiraatTreeLayout) -> ShareChainDrawing {
        var out = ShareChainDrawing()
        let tree = layout.tree
        out.size = layout.size
        for row in layout.rows {
            out.labels.append(Label(center: CGPoint(x: layout.railX, y: row.center), count: row.count.formatted()))
        }
        for (index, node) in tree.nodes.enumerated() {
            let frame = layout.frames[index]
            let highlighted = tree.highlighted.contains(index)
            let style: Chip.Style = highlighted ? .filled : (node.kind == .narrator ? .outlined : .tinted)
            out.chips.append(Chip(frame: frame, arabic: node.arabic,
                                  english: node.isGroup ? node.names.joined(separator: ", ") : node.english,
                                  detail: node.detail, style: style, wraps: node.isGroup))
            guard let parent = node.parent else { continue }
            let above = layout.frames[parent]
            let start = CGPoint(x: above.midX, y: above.maxY)
            let end = CGPoint(x: frame.midX, y: frame.minY)
            var points = [start]
            if abs(start.x - end.x) > 0.5 {
                let bar = start.y + QiraatTreeLayout.gap / 2
                points += [CGPoint(x: start.x, y: bar), CGPoint(x: end.x, y: bar)]
            }
            points.append(end)
            out.links.append(Link(points: points, strong: highlighted && tree.highlighted.contains(parent)))
        }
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
            if chip.wraps {
                // The name over a short list that runs to as many as four lines, and the years
                // under it from the first of them to die to the last.
                let style = NSMutableParagraphStyle()
                style.alignment = .center
                style.lineBreakMode = .byWordWrapping
                let list = NSAttributedString(string: chip.english, attributes: [.font: type.english, .foregroundColor: secondInk, .paragraphStyle: style])
                let width = chip.frame.width - 14
                let tallest = 4 * type.line(type.english)
                let listHeight = min(tallest, ceil(list.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                                                    options: [.usesLineFragmentOrigin], context: nil).height))
                let nameHeight = type.line(type.arabic)
                let detailHeight = chip.detail.isEmpty ? 0 : type.line(type.detail)
                let top = chip.frame.midY - (nameHeight + listHeight + detailHeight) / 2
                Self.drawLine(chip.arabic, font: type.arabic, color: nameInk, rightToLeft: true,
                              in: CGRect(x: chip.frame.minX + 7, y: top, width: width, height: nameHeight))
                list.draw(with: CGRect(x: chip.frame.minX + 7, y: top + nameHeight, width: width, height: listHeight + 2),
                          options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
                if !chip.detail.isEmpty {
                    Self.drawLine(chip.detail, font: type.detail, color: detailInk, rightToLeft: false,
                                  in: CGRect(x: chip.frame.minX + 7, y: top + nameHeight + listHeight, width: width, height: detailHeight))
                }
                continue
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
            // A chain across the card puts the two on lines of their own, over and under its arrow:
            // an English-only label is drawn without the gap.
            let line = NSMutableAttributedString(string: label.arabic, attributes: [.font: type.verb, .foregroundColor: palette.text.withAlphaComponent(0.85)])
            if !label.english.isEmpty {
                line.append(NSAttributedString(string: (label.arabic.isEmpty ? "" : "  ") + label.english,
                                               attributes: [.font: type.verbEnglish, .foregroundColor: palette.caption]))
            }
            let words = line.size()
            let height = type.line(label.arabic.isEmpty ? type.verbEnglish : type.verb)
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
        // Two points spare: shrunk to the exact width, rounding in the drawing cut the last letters
        // off ("Kufah · d. 156 AH (773 C…").
        let room = rect.width - 2
        if natural > room, natural > 0 {
            font = font.withSize(font.pointSize * max(0.64, room / natural))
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
