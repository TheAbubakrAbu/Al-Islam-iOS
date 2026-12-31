#if os(iOS)
import SwiftUI
import UIKit

// The tree of narrators of one narration (HadithIsnadTrees.swift), reached from the chain sheet, the
// similar sheet and the same-chain list (Abu, 2026-10-27: "one big chain from prophet Muhammad and all
// the different forks and all the other chains"): every chain of it and of the narrations that carry
// its text, merged from the Prophet ﷺ down through every fork to each compiler, drawn with this
// narration's own road as a straight line down the middle and every other fork branching off it to
// either side (2026-12-01; it stood at the right edge until then), and
// shared as an image. Nothing is merged here: the pack shipped the tree; the page lays it out.
// Since 2026-10-31 the tree sits on a canvas the reader pinches to zoom and drags in both directions
// (Abu: "allow me to zoom in and out for tree of narrators"), the generations closer together, and
// each name carries its English under it, always (Abu, 2026-11-15: "Don't have a button for chain of
// narrators to be English just always have it"; it was a switch from 2026-10-31 until then).

/// The door to the tree, the row the three pages share: drawn like the same-chain door.
struct HadithIsnadTreeDoor: View {
    private let settings = Settings.shared

    let summary: HadithIsnadTreesPack.Summary
    let open: () -> Void

    var body: some View {
        Button {
            settings.hapticFeedback()
            open()
        } label: {
            // The app's door row (`SettingsRowLabel`): the accent chip, the title over its caption,
            // the chevron. It drew its own bare glyph and chevron until 2026-11-15.
            // The counts every hadith row says (`HadithReachLine`), and its name by the narrowest
            // point; a tree inside one book leaves out "1 books". A row that only points at another
            // narration counts no chains, and says how many hadiths the tree joins.
            SettingsRowLabel(title: String(localized: "Tree of Narrators"), systemImage: "arrow.triangle.branch",
                             subtitle: summary.chains > 0
                                ? HadithReachLine.words(summary) + (summary.narrowness.map { JoinSeparator.dot + $0.title } ?? "")
                                : String(localized: "\(summary.narrations) hadiths")
                                    + (summary.books == 1 ? "" : JoinSeparator.dot + String(localized: "\(summary.books) books")),
                             showsChevron: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - The layout

/// Where each node of a tree sits: one row per generation down from the root, one column per road,
/// this narration's own road straight down the middle and the others branching off it to both sides
/// (`SpineTreeColumns`). Computed once per tree; the diagram and the shared image draw it alike.
struct HadithIsnadTreeLayout {
    struct Placed: Identifiable {
        /// The node's index in the tree.
        let id: Int
        let node: HadithIsnadTree.Node
        let center: CGPoint
        let parent: Int?
        /// On the road from the root to the narration the page is about.
        let highlighted: Bool
    }

    static let chipWidth: CGFloat = 124
    static let columnPitch: CGFloat = 136
    static let inset: CGFloat = 12
    static let chipCorner: CGFloat = 12
    /// The strip beside the middle road, between it and the roads to its right, where each level's
    /// count stands (Abu, 2026-11-30: "For all chains whether riwayah or qiraah or Hadith mention in
    /// pills that's easy to spot how many are for each link"). The tree opens on the middle, so the
    /// counts are in view.
    static let rail: CGFloat = 40

    /// One level of the tree: its row's centre and how many different narrators stand on it.
    struct Level: Identifiable {
        let depth: Int
        let y: CGFloat
        let count: Int
        var id: Int { depth }
    }

    /// A chip with the English under the Arabic needs a line more.
    let chipHeight: CGFloat
    /// The pitch between generations: the chip and the gap under it.
    let rowPitch: CGFloat
    let english: Bool

    /// By node index.
    let placed: [Placed]
    let width: CGFloat
    let height: CGFloat
    let roads: Int
    let highlighted: Set<Int>
    /// Every level below the Prophet ﷺ that has narrators on it, top down.
    let levels: [Level]
    /// The middle road's x: where the canvas opens.
    let spineX: CGFloat
    /// The middle road, root first (nodes of the tree).
    let spine: [Int]

    /// `gap`: the room between two generations, 22 points on the page; the shared card makes it
    /// taller to write the word each narrator received it by on the middle road's links.
    init(tree: HadithIsnadTree, source: (slug: String, idInBook: Int)?, english: Bool = false, gap: CGFloat = 22) {
        self.english = english
        let chipHeight: CGFloat = english ? 74 : 62
        let rowPitch: CGFloat = chipHeight + gap
        self.chipHeight = chipHeight
        self.rowPitch = rowPitch
        let nodes = tree.nodes
        var parents = [Int?](repeating: nil, count: nodes.count)
        for (index, node) in nodes.enumerated() {
            for child in node.children where nodes.indices.contains(child) { parents[child] = index }
        }
        var highlighted: Set<Int> = []
        if let source, let leaf = nodes.firstIndex(where: { node in
            node.kind == .compiler && node.slug == source.slug && node.refs.contains { $0.idInBook == source.idInBook }
        }) {
            var at: Int? = leaf
            while let index = at, highlighted.insert(index).inserted { at = parents[index] }
        }
        let columns = SpineTreeColumns(children: nodes.map(\.children), highlighted: highlighted)
        let pitch = Self.columnPitch
        // Column 0 at x 0; the rail between it and the right side.
        func x(_ column: CGFloat) -> CGFloat { column > 0 ? Self.rail + column * pitch : column * pitch }
        let xs = nodes.indices.map { x(columns.column[$0]) }
        let left = (xs.min() ?? 0) - pitch / 2
        let right = max((xs.max() ?? 0) + pitch / 2, pitch / 2 + Self.rail)
        // The two sides equally wide, so the root stands in the middle of the whole (Abu, 2026-12-01:
        // "have the prophet ﷺ be in the middle").
        let half = max(-left, right)
        let lowest = -half, highest = half
        let shift = Self.inset - lowest
        let width = highest - lowest + 2 * Self.inset
        let deepest = columns.depth.max() ?? 0
        self.width = width
        self.height = CGFloat(deepest) * rowPitch + chipHeight + 2 * Self.inset
        self.roads = max(columns.leaves, 1)
        self.highlighted = highlighted
        self.spineX = shift
        self.spine = columns.spine
        self.placed = nodes.indices.map { index in
            Placed(id: index, node: nodes[index],
                   center: CGPoint(x: xs[index] + shift, y: Self.inset + CGFloat(columns.depth[index]) * rowPitch + chipHeight / 2),
                   parent: parents[index], highlighted: highlighted.contains(index))
        }
        // Each row's narrators, a man counted once on a row however many roads he stands on there; a
        // relation ("أبيه") is a man of his own.
        var byDepth: [Int: Set<Int>] = [:]
        for index in nodes.indices where nodes[index].kind == .narrator {
            byDepth[columns.depth[index], default: []].insert(nodes[index].narratorID.flatMap { $0 > 0 ? $0 : nil } ?? -(index + 1))
        }
        self.levels = byDepth.keys.sorted().map { depth in
            Level(depth: depth, y: Self.inset + CGFloat(depth) * rowPitch + chipHeight / 2, count: byDepth[depth]?.count ?? 0)
        }
    }

    /// Where a level's count stands: the middle of the rail, right of the middle road.
    var railX: CGFloat { spineX + (Self.columnPitch + Self.rail) / 2 }

    var size: CGSize { CGSize(width: width, height: height) }

    /// The rectangle a node's chip fills, in the layout's coordinates.
    func chipFrame(_ placed: Placed) -> CGRect {
        CGRect(x: placed.center.x - Self.chipWidth / 2, y: placed.center.y - chipHeight / 2,
               width: Self.chipWidth, height: chipHeight)
    }

    /// The chip at a point, if one is drawn there.
    func chip(at point: CGPoint) -> Placed? {
        placed.first { chipFrame($0).contains(point) }
    }

    /// The links between the chips as four paths, one per way a link is drawn: this narration's own
    /// road strong and every other faint, each plain or dashed (the link from the root is dashed where
    /// no narration beneath names the Prophet ﷺ). The canvas strokes them as vector layers and the
    /// shared image on its own canvas, from the same four.
    struct Links {
        let faint: CGPath
        let strong: CGPath
        let faintDashed: CGPath
        let strongDashed: CGPath

        static let faintWidth: CGFloat = 1.5
        static let strongWidth: CGFloat = 2.5
        static let faintOpacity: CGFloat = 0.4
        static let strongOpacity: CGFloat = 0.9
        static let dash: [CGFloat] = [5, 5]
    }

    var links: Links {
        let faint = CGMutablePath(), strong = CGMutablePath()
        let faintDashed = CGMutablePath(), strongDashed = CGMutablePath()
        let half = chipHeight / 2
        for node in placed {
            guard let parent = node.parent, placed.indices.contains(parent) else { continue }
            let above = placed[parent]
            let isStrong = node.highlighted && above.highlighted
            let isDashed = above.node.kind == .root && !node.node.raised
            let path = isDashed ? (isStrong ? strongDashed : faintDashed) : (isStrong ? strong : faint)
            let start = CGPoint(x: above.center.x, y: above.center.y + half)
            let end = CGPoint(x: node.center.x, y: node.center.y - half)
            path.move(to: start)
            if abs(start.x - end.x) < 0.5 {
                path.addLine(to: end)
            } else {
                // A fork: down from the narrator, across, and down to the road.
                let middle = (start.y + end.y) / 2
                path.addLine(to: CGPoint(x: start.x, y: middle))
                path.addLine(to: CGPoint(x: end.x, y: middle))
                path.addLine(to: end)
            }
        }
        return Links(faint: faint, strong: strong, faintDashed: faintDashed, strongDashed: strongDashed)
    }
}

/// What the tree's chips say, read once when the page loads: the narrators' names in Arabic and in
/// English (the narrator index), the compilers' names (the chains pack), the narrations' numbers.
struct HadithIsnadTreeLabels {
    var names: [Int: String] = [:]
    var english: [Int: String] = [:]
    var compilers: [String: String] = [:]
    var numbers: [String: String] = [:]
}

// MARK: - The diagram

/// The tree drawn: the links beneath, a chip per node over them, in the layout's coordinates (always
/// left to right; this narration's road is the middle by construction). The shared image draws all of it;
/// the page's canvas draws the chips alone and strokes the links itself, as vector layers
/// (`drawsLinks` false): a SwiftUI `Canvas` is one bitmap the size of the tree, which a tree of
/// sixty roads (8,600 points, 25,800 pixels) is too wide to have, so its links were simply not drawn.
///
/// A chip is never a `Button`. On the canvas a tap is the scroll view's own (`HadithZoomableCanvas`),
/// because a finger that came down on a SwiftUI button could not start a pinch or a drag: neither of
/// the scroll view's gestures ever began (measured 2026-11-23, see the canvas). VoiceOver still opens
/// a chip, through its accessibility action.
struct HadithIsnadTreeDiagram: View {
    @Environment(\.appearance) private var appearance

    let layout: HadithIsnadTreeLayout
    let labels: HadithIsnadTreeLabels
    /// The rendered image's fixed light look (the page follows the app's theme).
    var forImage = false
    var drawsLinks = true
    var onNarratorTap: ((Int) -> Void)? = nil
    var onLeafTap: ((String, [Int]) -> Void)? = nil

    private var accent: Color { appearance.accent }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if drawsLinks {
                Canvas { context, _ in
                    typealias Links = HadithIsnadTreeLayout.Links
                    let links = layout.links
                    func stroke(_ path: CGPath, strong: Bool, dashed: Bool) {
                        guard !path.isEmpty else { return }
                        context.stroke(Path(path), with: .color(accent.opacity(strong ? Links.strongOpacity : Links.faintOpacity)),
                                       style: StrokeStyle(lineWidth: strong ? Links.strongWidth : Links.faintWidth,
                                                          lineCap: .round, lineJoin: .round, dash: dashed ? Links.dash : []))
                    }
                    stroke(links.faint, strong: false, dashed: false)
                    stroke(links.faintDashed, strong: false, dashed: true)
                    stroke(links.strong, strong: true, dashed: false)
                    stroke(links.strongDashed, strong: true, dashed: true)
                }
            }

            ForEach(layout.placed) { placed in
                chip(placed)
                    .position(placed.center)
            }

            ForEach(layout.levels) { level in
                levelCount(level.count)
                    .position(x: layout.railX, y: level.y)
            }
        }
        .frame(width: layout.width, height: layout.height)
        // The layout's coordinates are plain: the middle road is the middle by construction.
        .environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder
    private func chip(_ placed: HadithIsnadTreeLayout.Placed) -> some View {
        let node = placed.node
        switch node.kind {
        case .root:
            chipBody(arabic: "رَسُولُ اللَّهِ ﷺ", english: layout.english ? HadithIsnadEnglish.prophet : nil, detail: nil,
                     filled: true, outlined: false, large: true, glyph: nil)
        case .narrator:
            let arabic = node.narratorID.flatMap { labels.names[$0] }.flatMap { $0.isEmpty ? nil : $0 } ?? node.text
            let english = layout.english ? (node.narratorID.flatMap { labels.english[$0] } ?? HadithIsnadEnglish.relation(node.text)) : nil
            if let onNarratorTap, let narratorID = node.narratorID, !forImage {
                chipBody(arabic: arabic, english: english, detail: nil, filled: placed.highlighted, outlined: false, large: false,
                         glyph: "person.text.rectangle")
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(Text("Opens every narration naming this narrator"))
                    .accessibilityAction { onNarratorTap(narratorID) }
            } else {
                chipBody(arabic: arabic, english: english, detail: nil, filled: placed.highlighted, outlined: false, large: false, glyph: nil)
            }
        case .compiler:
            let compiler = labels.compilers[node.slug] ?? HadithCatalogBook.bySlug[node.slug]?.arabicTitle ?? node.slug
            let shown = node.refs.prefix(3).map { ref in
                HadithCatalogBook.displayNumber(labels.numbers["\(node.slug):\(ref.idInBook)"] ?? String(ref.idInBook))
            }
            let detail = shown.joined(separator: ", ") + (node.refs.count > 3 ? " +\(node.refs.count - 3)" : "")
            let english = layout.english ? HadithIsnadEnglish(slug: node.slug).compiler : nil
            if let onLeafTap, !forImage {
                chipBody(arabic: compiler, english: english, detail: detail, filled: placed.highlighted, outlined: true, large: false,
                         glyph: "list.bullet.rectangle")
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(Text("Opens the narrations this road reaches"))
                    .accessibilityAction { onLeafTap(node.slug, node.refs.map(\.idInBook)) }
            } else {
                chipBody(arabic: compiler, english: english, detail: detail, filled: placed.highlighted, outlined: true, large: false, glyph: nil)
            }
        }
    }

    /// How many narrators stand on a level: a small capsule in the rail.
    private func levelCount(_ count: Int) -> some View {
        Text(verbatim: count.formatted())
            .font(.caption.weight(.bold))
            .monospacedDigit()
            .foregroundColor(forImage ? accent : accent)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 6)
            .frame(minWidth: 26, minHeight: 22)
            .background(Capsule().fill(accent.opacity(forImage ? 0.14 : 0.16)))
            .overlay(Capsule().strokeBorder(accent.opacity(0.45), lineWidth: 1))
            .accessibilityLabel(Text(count == 1 ? String(localized: "1 narrator at this level") : String(localized: "\(count) narrators at this level")))
    }

    private func chipBody(arabic: String, english: String?, detail: String?, filled: Bool, outlined: Bool, large: Bool, glyph: String?) -> some View {
        let primaryText: Color = forImage ? .black : .primary
        let secondLine = english.flatMap { $0.isEmpty ? nil : $0 }
        return VStack(spacing: 2) {
            Text(HadithTashkeel.name(arabic))
                .font(appearance.islamArabicFont(base: large ? 19 : 15, relativeTo: .body))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .foregroundColor(filled ? .white : accent)
                .lineLimit(detail == nil && secondLine == nil ? 2 : 1)
                .minimumScaleFactor(0.65)
                .multilineTextAlignment(.center)

            if let secondLine {
                Text(secondLine)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(filled ? Color.white.opacity(0.9) : primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            if let detail {
                Text(detail)
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundColor(filled ? Color.white.opacity(0.9) : primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            if let glyph {
                Image(systemName: glyph)
                    .font(.system(size: 9))
                    .foregroundColor(filled ? Color.white.opacity(0.85) : accent.opacity(0.8))
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .frame(width: HadithIsnadTreeLayout.chipWidth, height: layout.chipHeight)
        .background(
            RoundedRectangle(cornerRadius: HadithIsnadTreeLayout.chipCorner, style: .continuous)
                .fill(filled
                      ? AnyShapeStyle(LinearGradient(colors: [accent, accent.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing))
                      : AnyShapeStyle(forImage ? accent.opacity(0.12) : accent.opacity(0.1)))
        )
        .overlay(
            RoundedRectangle(cornerRadius: HadithIsnadTreeLayout.chipCorner, style: .continuous)
                .strokeBorder(accent.opacity(outlined && !filled ? 0.55 : 0), lineWidth: 1.5)
        )
    }
}

extension HadithIsnadEnglish {
    /// The English of a relation node of the tree ("أبيه"), or nil for a word the table does not know.
    static func relation(_ arabic: String) -> String? {
        let english = HadithIsnadEnglish(slug: "").narrator(arabic: arabic, id: nil)
        return english.isEmpty ? nil : english
    }
}

/// The tree framed for sharing: a title, the tree, and the app's name at the foot, on paper.
struct HadithIsnadTreeShareCard: View {
    let title: String
    let subtitle: String
    let layout: HadithIsnadTreeLayout
    let labels: HadithIsnadTreeLabels

    static func width(for layout: HadithIsnadTreeLayout) -> CGFloat { max(layout.width, 320) + 48 }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundColor(.black)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundColor(Color.black.opacity(0.6))
            }
            .multilineTextAlignment(.center)

            HadithIsnadTreeDiagram(layout: layout, labels: labels, forImage: true)

            Text(verbatim: AppIdentifiers.displayName)
                .font(.caption2.weight(.semibold))
                .foregroundColor(Color.black.opacity(0.45))
        }
        .padding(24)
        .frame(width: Self.width(for: layout))
        .background(Color(red: 0.99, green: 0.98, blue: 0.95))
    }
}

// MARK: - The canvas

/// The canvas's zoom, between the page's three buttons and the scroll view: the buttons ask through
/// it, and read from it only whether a step is left. So a pinch publishes when the zoom reaches or
/// leaves an end and at no other time. The page used to hold the scale itself, as `@State`: every
/// step of a pinch then ran the page's body, laid the tree out twice and rebuilt the hosted diagram,
/// 50 to 290 ms a step on the shelf's largest tree (295 chips; measured 2026-11-23, when Abu
/// reported "it just lags out").
final class HadithTreeZoom: ObservableObject {
    /// The closest the canvas zooms in.
    static let maximumScale: CGFloat = 3
    /// Below this a chip is too small to read or to hit, so a tap steps in instead of opening it.
    static let readableScale: CGFloat = 0.55

    @Published fileprivate(set) var canZoomIn = true
    @Published fileprivate(set) var canZoomOut = true
    fileprivate weak var scroll: FittingScrollView?

    func zoomIn() { step(2) }
    func zoomOut() { step(0.5) }

    /// Back to the whole tree in view.
    func showWhole() {
        guard let scroll else { return }
        scroll.setZoomScale(scroll.minimumZoomScale, animated: true)
    }

    /// Twice as close or half, between the whole tree and the closest zoom. The natural size is a
    /// stop on the way, in or out: a step never jumps over the size the tree is drawn to be read at.
    private func step(_ factor: CGFloat) {
        guard let scroll else { return }
        let from = scroll.zoomScale
        var target = from * factor
        if (from < 0.999 && target > 1) || (from > 1.001 && target < 1) { target = 1 }
        scroll.setZoomScale(min(scroll.maximumZoomScale, max(scroll.minimumZoomScale, target)), animated: true)
    }

    /// The scroll view's zoom moved: the buttons hear of it only when an end is reached or left.
    /// Published on the next turn of the run loop, since the first fit zooms inside a layout pass.
    fileprivate func note(_ scroll: UIScrollView) {
        let zoomIn = scroll.zoomScale < scroll.maximumZoomScale - 0.01
        let zoomOut = scroll.zoomScale > scroll.minimumZoomScale + 0.001
        guard zoomIn != canZoomIn || zoomOut != canZoomOut else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if zoomIn != self.canZoomIn { self.canZoomIn = zoomIn }
            if zoomOut != self.canZoomOut { self.canZoomOut = zoomOut }
        }
    }
}

/// A path the canvas strokes beneath its content, in the content's coordinates. A vector layer: it
/// is drawn at the zoom on screen, sharp at every scale, and has no bitmap to outgrow.
struct HadithCanvasStroke {
    let path: CGPath
    let color: UIColor
    let width: CGFloat
    var dash: [CGFloat] = []
}

/// What a tap on the canvas found: the frame to light, and what to open.
struct HadithCanvasTarget {
    let frame: CGRect
    let cornerRadius: CGFloat
    let open: () -> Void
    /// A card raised at the chip instead of `open` (a narrator's, a qiraah's): handed the chip's
    /// frame where it stands on the canvas now, in the canvas view's own coordinates, for the
    /// popover's anchor.
    var anchored: ((CGRect) -> Void)? = nil
}

/// A SwiftUI view on a UIScrollView that pans in both directions and pinches to zoom (a SwiftUI
/// ScrollView zooms nothing). Opens with the whole tree in view when that still reads, else at its
/// natural size scrolled to the top of its `focusX` (a tree's middle road, where the root and this
/// narration's own road stand). The whole tree is the floor of the zoom, whatever its size. A tap opens what it lands on,
/// a double tap on the ground between steps in and out.
///
/// Rebuilt 2026-11-23 (Abu: "If I zoom out too much for Hadith chain image it just lags out and
/// doesn't work pinch and zoom. Pinch and zoom and whatnot is just broken in general"), on what a
/// scripted pinch and a frame counter showed:
/// - The content takes no touches. Its chips were SwiftUI buttons, and with a finger down on one
///   neither the pinch nor the drag ever began: four pinches out of four did nothing on a freshly
///   opened tree, and the further out the zoom, the less of the screen is not a chip. The taps are
///   the scroll view's own now (`target`), hit-tested against the layout.
/// - The content is rebuilt when `key` changes and never otherwise. It used to be rebuilt on every
///   pass of the page, and the page ran once for every step of a pinch (see `HadithTreeZoom`).
/// - The links are vector layers under the content (`strokes`), not a `Canvas` inside it, which
///   is one bitmap the size of the tree: at sixty roads it drew nothing at all.
/// - The floor is the whole tree. It was a fifth of the natural size, where a wide tree is still
///   four screens across, the pinch bounced back, and Show the Whole Tree did not.
/// - The content sits in a plain view that the scroll view zooms and keeps centred by its frame;
///   the hosted view inside it is never transformed or inset.
///
/// The hosted view keeps its own SwiftUI environment, so the appearance is passed in by the page.
struct HadithZoomableCanvas<Key: Equatable, Content: View>: UIViewRepresentable {
    let contentSize: CGSize
    /// The x (in the content) the canvas opens centred on, at its natural size: a tree's middle
    /// road. Nil opens at the right edge.
    var focusX: CGFloat? = nil
    /// What the content and the strokes are drawn from: they are rebuilt when it changes.
    let key: Key
    let zoom: HadithTreeZoom
    let strokes: [HadithCanvasStroke]
    /// What stands at a point of the content, when a tap there opens something.
    let target: (CGPoint) -> HadithCanvasTarget?
    @ViewBuilder let content: () -> Content

    func makeUIView(context: Context) -> FittingScrollView {
        let coordinator = context.coordinator
        let scroll = FittingScrollView()
        scroll.delegate = coordinator
        scroll.maximumZoomScale = HadithTreeZoom.maximumScale
        scroll.bouncesZoom = true
        // A tree smaller than the canvas still gives under the finger, and the drag stays the canvas's.
        scroll.alwaysBounceVertical = true
        scroll.alwaysBounceHorizontal = true
        scroll.showsHorizontalScrollIndicator = true
        scroll.showsVerticalScrollIndicator = true
        scroll.backgroundColor = .clear
        scroll.contentInsetAdjustmentBehavior = .never

        let zoomView = UIView(frame: CGRect(origin: .zero, size: contentSize))
        zoomView.backgroundColor = .clear
        let host = UIHostingController(rootView: content())
        if #available(iOS 16.4, *) { host.safeAreaRegions = [] }
        host.view.backgroundColor = .clear
        host.view.isUserInteractionEnabled = false
        host.view.frame = zoomView.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        zoomView.addSubview(host.view)
        scroll.addSubview(zoomView)
        scroll.zoomView = zoomView
        scroll.naturalSize = contentSize
        scroll.focusX = focusX
        scroll.contentSize = contentSize

        coordinator.host = host
        coordinator.scroll = scroll
        coordinator.key = key
        coordinator.target = target
        coordinator.zoom = zoom
        coordinator.draw(strokes)
        zoom.scroll = scroll

        let tap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tapped(_:)))
        tap.delegate = coordinator
        scroll.addGestureRecognizer(tap)
        coordinator.tap = tap
        let doubleTap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.doubleTapped(_:)))
        doubleTap.numberOfTapsRequired = 2
        doubleTap.delegate = coordinator
        scroll.addGestureRecognizer(doubleTap)
        coordinator.doubleTap = doubleTap
        return scroll
    }

    func updateUIView(_ scroll: FittingScrollView, context: Context) {
        let coordinator = context.coordinator
        // The closure reads the page's current state; taking the newest costs nothing.
        coordinator.target = target
        guard coordinator.key != key else { return }
        coordinator.key = key
        coordinator.host?.rootView = content()
        coordinator.draw(strokes)
        if scroll.naturalSize != contentSize {
            // Another tree (the scope left some roads out): start again from its whole.
            scroll.zoomScale = 1
            scroll.naturalSize = contentSize
            scroll.focusX = focusX
            scroll.zoomView?.frame = CGRect(origin: .zero, size: contentSize)
            scroll.contentSize = contentSize
            scroll.needsFit = true
            scroll.setNeedsLayout()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIScrollViewDelegate, UIGestureRecognizerDelegate {
        var host: UIHostingController<Content>?
        weak var scroll: FittingScrollView?
        var key: Key?
        var target: ((CGPoint) -> HadithCanvasTarget?)?
        weak var zoom: HadithTreeZoom?
        weak var tap: UITapGestureRecognizer?
        weak var doubleTap: UITapGestureRecognizer?
        private var strokeLayers: [CAShapeLayer] = []

        /// The strokes as shape layers under the hosted content, replacing the ones before.
        func draw(_ strokes: [HadithCanvasStroke]) {
            guard let zoomView = scroll?.zoomView else { return }
            strokeLayers.forEach { $0.removeFromSuperlayer() }
            strokeLayers = strokes.filter { !$0.path.isEmpty }.map { stroke in
                let layer = CAShapeLayer()
                layer.path = stroke.path
                layer.strokeColor = stroke.color.cgColor
                layer.fillColor = nil
                layer.lineWidth = stroke.width
                layer.lineCap = .round
                layer.lineJoin = .round
                layer.lineDashPattern = stroke.dash.isEmpty ? nil : stroke.dash.map { NSNumber(value: Double($0)) }
                zoomView.layer.insertSublayer(layer, at: 0)
                return layer
            }
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { scroll?.zoomView }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            (scrollView as? FittingScrollView)?.centerContent()
            zoom?.note(scrollView)
        }

        func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
            zoom?.note(scrollView)
        }

        /// A tap opens what it lands on. Where the chips are too small to read it steps in around
        /// the finger instead: an overview is a map, and a chip a few points wide is not a button.
        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let scroll, let zoomView = scroll.zoomView else { return }
            let point = gesture.location(in: zoomView)
            if scroll.zoomScale < HadithTreeZoom.readableScale {
                show(point, at: 1)
            } else if let found = target?(point) {
                flash(found, in: zoomView)
                if let anchored = found.anchored {
                    // The scroll view's bounds start at its offset: the visible frame starts at zero.
                    let onCanvas = zoomView.convert(found.frame, to: scroll)
                    anchored(onCanvas.offsetBy(dx: -scroll.bounds.minX, dy: -scroll.bounds.minY))
                } else {
                    found.open()
                }
            }
        }

        /// A double tap on the ground between the chips: in to the natural size around the finger,
        /// or from there back out to the whole tree.
        @objc func doubleTapped(_ gesture: UITapGestureRecognizer) {
            guard let scroll, let zoomView = scroll.zoomView else { return }
            if scroll.zoomScale < 0.999 {
                show(gesture.location(in: zoomView), at: 1)
            } else {
                scroll.setZoomScale(scroll.minimumZoomScale, animated: true)
            }
        }

        /// A single tap is for what opens and a double tap for the ground between, so neither
        /// waits on the other: a chip opens on the touch, not a third of a second after it.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let scroll, let zoomView = scroll.zoomView else { return true }
            let small = scroll.zoomScale < HadithTreeZoom.readableScale
            let opens = target?(touch.location(in: zoomView)) != nil
            if gestureRecognizer === tap { return small || opens }
            if gestureRecognizer === doubleTap { return !small && !opens }
            return true
        }

        /// Zooms to `scale` with a point of the content in the middle of the canvas.
        private func show(_ point: CGPoint, at scale: CGFloat) {
            guard let scroll else { return }
            let size = CGSize(width: scroll.bounds.width / scale, height: scroll.bounds.height / scale)
            scroll.zoom(to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2,
                                   width: size.width, height: size.height), animated: true)
        }

        /// The pressed look a button gave: a wash over the chip that fades as its page opens.
        private func flash(_ found: HadithCanvasTarget, in zoomView: UIView) {
            let layer = CALayer()
            layer.frame = found.frame
            layer.cornerRadius = found.cornerRadius
            layer.cornerCurve = .continuous
            layer.backgroundColor = UIColor.label.resolvedColor(with: zoomView.traitCollection).withAlphaComponent(0.22).cgColor
            zoomView.layer.addSublayer(layer)
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0
            fade.duration = 0.4
            fade.fillMode = .forwards
            fade.isRemovedOnCompletion = false
            CATransaction.begin()
            CATransaction.setCompletionBlock { layer.removeFromSuperlayer() }
            layer.add(fade, forKey: "fade")
            CATransaction.commit()
        }
    }
}

/// The scroll view under the canvas. On the first layout with a size it shows the whole tree when
/// that still reads (a zoom of half or more), else the natural size scrolled to the top of the
/// middle road (`focusX`), where the root and this narration's own road stand. The whole tree in view is as far
/// out as it zooms, and a tree smaller than the view sits in its middle.
final class FittingScrollView: UIScrollView {
    /// What the scroll view zooms: a plain view the size of the tree, holding the links and the
    /// hosted chips.
    weak var zoomView: UIView?
    var naturalSize: CGSize = .zero
    /// Where it opens across, in the content at its natural size; nil is the right edge.
    var focusX: CGFloat?
    var needsFit = true
    private var lastBounds: CGSize = .zero

    /// The zoom that shows the whole tree: 1 for a tree that fits at its natural size.
    var wholeScale: CGFloat {
        guard naturalSize.width > 0, naturalSize.height > 0, bounds.width > 0, bounds.height > 0 else { return 1 }
        return min(1, bounds.width / naturalSize.width, bounds.height / naturalSize.height)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != .zero, naturalSize != .zero else { return }
        if bounds.size != lastBounds || needsFit {
            lastBounds = bounds.size
            let whole = wholeScale
            minimumZoomScale = whole
            if needsFit {
                needsFit = false
                zoomScale = whole >= 0.5 ? whole : 1
                // On the middle road, where the root and this narration's own road stand.
                let widest = max(0, contentSize.width - bounds.width)
                let x = focusX.map { $0 * zoomScale - bounds.width / 2 } ?? widest
                contentOffset = CGPoint(x: min(max(0, x), widest), y: 0)
            } else if zoomScale < whole {
                // A wider canvas (the phone turned): the whole tree is larger in it.
                zoomScale = whole
            }
        }
        centerContent()
    }

    /// A tree narrower or shorter than the view sits in its middle, not in a corner. By the zoomed
    /// view's frame, as the scroll view lays it out itself, and not by an inset: an inset moves the
    /// offset under a pinch that is working it out.
    func centerContent() {
        guard let zoomView else { return }
        var frame = zoomView.frame
        frame.origin.x = frame.width < bounds.width ? (bounds.width - frame.width) / 2 : 0
        frame.origin.y = frame.height < bounds.height ? (bounds.height - frame.height) / 2 : 0
        if frame.origin != zoomView.frame.origin { zoomView.frame = frame }
    }

    /// A drag that starts on the canvas moves the tree and nothing else. UIKit asks the view under
    /// the finger before any gesture begins (how a slider keeps a swipe that starts on its thumb),
    /// and the canvas answers no to every drag but its own: the sheet this page stands in would
    /// otherwise pull down under a drag on a tree too short to scroll, and the page before it come
    /// back under a drag to the right. A swipe in from the screen's edge still goes back.
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer is UIPanGestureRecognizer, gestureRecognizer !== panGestureRecognizer,
           !(gestureRecognizer is UIScreenEdgePanGestureRecognizer) {
            return false
        }
        return super.gestureRecognizerShouldBegin(gestureRecognizer)
    }
}

// MARK: - The page

/// One narration's tree: the counts and the share above, the tree on its canvas filling the rest of
/// the page, the zoom buttons over its corner, and the toolbar menu that leaves out the narrations of
/// similar wording. A switch above the canvas turns the page into the list of every hadith the tree
/// reaches, by book, each opening in its chapter on a tap (Abu, 2026-11-28: "For similar chains and
/// tree of narrators list all the Hadiths and the books it's in too like in a list view and allow me
/// to tap on it and it will open it").
struct HadithIsnadTreeView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.colorScheme) private var colorScheme
    private let settings = Settings.shared

    let book: HadithCatalogBook
    let hadith: HadithBookData.Hadith
    let summary: HadithIsnadTreesPack.Summary

    /// Which narrations' chains the tree keeps: all the pack merged, or only the ones carrying this
    /// text (the similar-wording narrations left out).
    enum Scope: String, CaseIterable, Identifiable {
        case all, sameText

        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: return String(localized: "Similar Wording Too")
            case .sameText: return String(localized: "Same Text Only")
            }
        }
    }

    /// The tree on its canvas, or the hadiths it reaches as a list.
    enum Mode: String, CaseIterable, Identifiable {
        case tree, hadiths
        var id: String { rawValue }
    }

    struct Leaf: Identifiable {
        let slug: String
        let ids: [Int]
        var id: String { slug + ids.map(String.init).joined(separator: ",") }
    }

    @State private var tree: HadithIsnadTree?
    @State private var labels = HadithIsnadTreeLabels()
    /// "slug:idInBook" of the narrations in the tree that match this one by similar wording only.
    @State private var similar: Set<String> = []
    @State private var scope: Scope = .all
    @State private var pushedNarrator: Int?
    @State private var pushedLeaf: Leaf?
    /// The narrator whose card is up, and where his chip stands on the canvas (kept while the card
    /// fades out); a tap on a narrator raises it before his page.
    @State private var carded: (id: Int, anchor: CGRect)?
    @State private var showsCard = false
    @State private var missing = false
    /// The tree as the scope leaves it, laid out; nil while it loads, or when the scope leaves
    /// nothing. Made by `redraw` when the tree arrives and when the scope changes, and held: it was
    /// a computed property the body read twice, so every pass of the page pruned and laid the tree
    /// out twice over.
    @State private var drawn: Drawn?
    @State private var drawnSerial = 0
    /// The canvas's zoom: the three buttons watch it, the page does not (`HadithTreeZoom`), which
    /// is why it is held as plain state and not as a `@StateObject`, whose owner runs on every
    /// change it publishes.
    @State private var zoom = HadithTreeZoom()
    /// "-isnadTreeHadiths" opens the page on its list: headless verification only.
    @State private var mode: Mode = {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-isnadTreeHadiths") { return .hadiths }
        #endif
        return .tree
    }()
    /// The hadiths of the tree as drawn, as the study screens' list: made with the drawing, by book.
    @State private var list: HadithListModel?

    /// A tree laid out with this narration's road first, and its links as the canvas strokes them.
    struct Drawn {
        let tree: HadithIsnadTree
        let layout: HadithIsnadTreeLayout
        let links: HadithIsnadTreeLayout.Links
        /// Which drawing this is: the canvas rebuilds its content when the number moves.
        let serial: Int
    }

    /// What the canvas's content is drawn from (`HadithZoomableCanvas.key`).
    private struct CanvasKey: Equatable {
        let serial: Int
        let appearance: AppearanceEnvironment
        let colorScheme: ColorScheme
    }

    private var reference: String { book.displayReference(hadith.displayNumber) }

    /// Prunes the tree to the scope and lays it out.
    private func redraw() {
        guard let tree else { return }
        var shown: HadithIsnadTree? = tree
        if scope == .sameText, !similar.isEmpty {
            shown = tree.pruned { slug, idInBook in !similar.contains("\(slug):\(idInBook)") }
        }
        drawnSerial += 1
        drawn = shown.map { shown in
            let layout = HadithIsnadTreeLayout(tree: shown, source: (book.slug, hadith.idInBook), english: true)
            return Drawn(tree: shown, layout: layout, links: layout.links, serial: drawnSerial)
        }
        // The list: this hadith first in its book, then the shelf's order, grouped by book.
        let refs = drawn?.tree.refs ?? []
        list = HadithListModel(requests: refs.map { HadithListEntry.Request(slug: $0.slug, idInBook: $0.idInBook) },
                               sort: .book, grouping: .book)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let drawn, mode == .hadiths, let list {
                HadithResolvedList(
                    model: list,
                    emptyText: String(localized: "No hadith of this tree could be read."),
                    footnote: String(localized: "Every hadith whose chain is drawn in this tree, by book. Tap one to read it in its chapter.")
                ) {
                    EmptyView()
                }
                .id(drawn.serial)
            } else if let drawn {
                canvas(drawn)
            } else if tree != nil {
                EmptyStateView("Every chain here belongs to a narration of similar wording.",
                               symbol: "arrow.triangle.branch", size: .page)
                    .padding()
                Spacer()
            } else if missing {
                EmptyStateView("This narration's tree could not be drawn.",
                               symbol: "arrow.triangle.branch", tint: .orange, size: .page)
                    .padding()
                Spacer()
            } else {
                LoadingStateView(message: nil, symbol: "arrow.triangle.branch", size: .page)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .accentWashedBackground()
        .toolbar {
            // Only a tree with narrations of similar wording has a choice to offer.
            if !similar.isEmpty {
                ToolbarItem(placement: .primaryAction) { optionsMenu }
            }
        }
        .pushDestination(item: $pushedNarrator) { narratorID in
            HadithNarratorView(narratorID: narratorID)
        }
        .pushDestination(item: $pushedLeaf) { leaf in
            HadithIsnadLeafView(slug: leaf.slug, ids: leaf.ids)
        }
        .navigationTitle(String(localized: "Tree of Narrators"))
        .navigationBarTitleDisplayMode(.inline)
        .sheetNowPlayingBar()
        .task { await load() }
        .onChange(of: scope) { _ in redraw() }
    }

    /// The sentence, the counts, the share and the fold-out note, in a card above the canvas: a tree
    /// can run a dozen generations deep, so the share stays within reach.
    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(String(localized: "Every chain of \(reference) and of the narrations that carry its text, merged from the Prophet ﷺ down to each compiler."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let drawn {
                // The counts of the tree as drawn: the pack's while it is whole, the pruned tree's
                // own once the similar wording is left out (the roads always were).
                let pruned = scope == .sameText && !similar.isEmpty ? drawn.tree.refs : nil
                let narrations = pruned?.count ?? summary.narrations
                let books = pruned.map { Set($0.map(\.slug)).count } ?? summary.books
                HStack(alignment: .firstTextBaseline) {
                    Text([String(localized: "\(narrations) hadiths"), String(localized: "\(books) books"),
                          String(localized: "\(drawn.layout.roads) roads")].joined(separator: JoinSeparator.dot))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(appearance.accent)
                    Spacer()
                    if #available(iOS 16.0, *), mode == .tree {
                        let width = HadithIsnadTreeShareCard.width(for: drawn.layout)
                        IsnadShareButton(label: String(localized: "Share"),
                                         title: String(localized: "Tree of Narrators") + " · " + reference,
                                         salt: scope.rawValue + "en", width: width,
                                         // A tree too wide for 2x is rendered smaller, never past 8,192 px a side.
                                         scale: min(2, 8192 / max(width, drawn.layout.height + 140)),
                                         debugArgument: "-shareIsnadTree") {
                            HadithIsnadTreeShareCard(title: reference, subtitle: HadithTashkeel.name("شَجَرَةُ الإِسنَادِ"), layout: drawn.layout, labels: labels)
                        }
                        .fixedSize()
                    }
                }
            }
            if let drawn {
                // The tree, or the hadiths it reaches: the count is the drawing's.
                let count = (scope == .sameText && !similar.isEmpty ? drawn.tree.refs.count : summary.narrations)
                Picker("Show", selection: Binding(get: { mode }, set: { pick in
                    settings.hapticFeedback()
                    mode = pick
                })) {
                    Text("Tree").tag(Mode.tree)
                    Text(String(localized: "\(count) Hadiths")).tag(Mode.hadiths)
                }
                .pickerStyle(.segmented)
                .padding(.top, 2)
            }
            if let name = summary.narrowness, mode == .tree {
                // What the scholars of hadith call it by its narrowest point, and by what measure.
                // The Arabic word beside a transliteration; an Arabic-script interface already writes it.
                QuotedArabicText((AppLanguage.isArabicScript ? HadithReachLine.named(name, summary.narrowest)
                                  : name.title + " (" + name.arabic + "): " + name.meaning(summary.narrowest)) + ".",
                                 .caption, weight: .medium)
                    .foregroundColor(.primary.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                // Which narrations it was counted over, so a tree that draws two Companions beside a
                // count of one says why (2026-11-30). How the counting works is in the fold below: said
                // here too, the note ran past the room it has and ended in "...".
                if summary.counted > 0 {
                    Text(verbatim: HadithTermCard.countedNote(summary))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if mode == .tree {
            FoldOut(spacing: 4) {
                if let name = summary.narrowness {
                    Text(verbatim: (name.isAaHaad
                        ? String(localized: "Counted from the chains in this app's books: a count of narrators, not a grade. Every name short of mutawaatir is aaHaad, and most of the Sunnah is aaHaad and Sahih.")
                        : String(localized: "Counted from the chains in this app's books: ten or more at every level, as-Suyuti's measure for mutawaatir. A count of narrators, not a grade."))
                        + " " + String(localized: "The numbers beside the middle road count the narrators on each level of the tree."))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                }
                Text("Drawn ahead of time from the chains the app can read. Narrators are matched by their names as the narrations write them, the written forms of one man joined where a title, a case ending or a shorter form of his name tells them apart and nothing else does; one man may still stand twice, and one written name may be two men. A dashed line marks a narration whose chain, as written, does not name the Prophet ﷺ. Tap a narrator for every narration naming him, a compiler for the narrations his road reaches. Pinch to zoom, drag to move; a double tap steps in and out.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            } label: {
                Text("How this tree is drawn")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func canvas(_ drawn: Drawn) -> some View {
        typealias Links = HadithIsnadTreeLayout.Links
        let accent = UIColor(appearance.accent)
        let faint = accent.withAlphaComponent(Links.faintOpacity), strong = accent.withAlphaComponent(Links.strongOpacity)
        let layout = drawn.layout
        return HadithZoomableCanvas(
            contentSize: layout.size,
            focusX: layout.spineX,
            key: CanvasKey(serial: drawn.serial, appearance: appearance, colorScheme: colorScheme),
            zoom: zoom,
            strokes: [HadithCanvasStroke(path: drawn.links.faint, color: faint, width: Links.faintWidth),
                      HadithCanvasStroke(path: drawn.links.faintDashed, color: faint, width: Links.faintWidth, dash: Links.dash),
                      HadithCanvasStroke(path: drawn.links.strong, color: strong, width: Links.strongWidth),
                      HadithCanvasStroke(path: drawn.links.strongDashed, color: strong, width: Links.strongWidth, dash: Links.dash)],
            target: { point in target(at: point, in: layout) }
        ) {
            // The chips alone: the links are the canvas's strokes, and the taps the canvas's own.
            // The two closures are what VoiceOver's activation calls.
            HadithIsnadTreeDiagram(layout: layout, labels: labels, drawsLinks: false,
                                   onNarratorTap: { pushedNarrator = $0 },
                                   onLeafTap: { pushedLeaf = Leaf(slug: $0, ids: $1) })
                .environment(\.injectedAppearance, appearance)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // A narrator's card, its arrow at his chip where it stands on the canvas when tapped.
        .popover(isPresented: $showsCard, attachmentAnchor: .rect(.rect(carded?.anchor ?? .zero))) {
            if let carded {
                HadithNarratorCardPopover(narratorID: carded.id) {
                    showsCard = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { pushedNarrator = carded.id }
                }
            }
        }
        .overlay(alignment: .bottomTrailing) { HadithTreeZoomControls(zoom: zoom) }
        .overlay(alignment: .top) { Divider() }
    }

    /// What a tap at a point of the tree opens: a narrator's page, or the narrations a compiler's
    /// road reaches. Nothing on the root, on a relation ("his father", no one's page) or between.
    private func target(at point: CGPoint, in layout: HadithIsnadTreeLayout) -> HadithCanvasTarget? {
        guard let placed = layout.chip(at: point) else { return nil }
        let node = placed.node
        let open: () -> Void
        var anchored: ((CGRect) -> Void)?
        switch node.kind {
        case .root:
            return nil
        case .narrator:
            guard let narratorID = node.narratorID else { return nil }
            open = { pushedNarrator = narratorID }
            // His card first, his page from it.
            anchored = { anchor in
                settings.hapticFeedback()
                carded = (narratorID, anchor)
                showsCard = true
            }
        case .compiler:
            open = { pushedLeaf = Leaf(slug: node.slug, ids: node.refs.map(\.idInBook)) }
        }
        return HadithCanvasTarget(frame: layout.chipFrame(placed), cornerRadius: HadithIsnadTreeLayout.chipCorner, open: {
            settings.hapticFeedback()
            open()
        }, anchored: anchored)
    }

    /// The scope, in the slider menu every list of these pages carries. (The English names were a
    /// switch here too until 2026-11-15; they are always drawn now.)
    private var optionsMenu: some View {
        Menu {
            MenuChoiceRows(String(localized: "Narrations"), choices: Scope.allCases.map {
                MenuChoice($0, $0.title, systemImage: $0 == .all ? "square.stack.3d.up" : "equal.circle")
            }, selection: scope) { scope = $0 }
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .fixedMenuOrder()
        .tint(appearance.accent)
        .accessibilityLabel("Tree options")
    }

    /// The tree and what its chips say, read off the main thread: the narrators' names from their
    /// index (Arabic and English), the compilers' from the chains pack, the numbers from the books themselves.
    private func load() async {
        let id = summary.tree
        let slug = book.slug
        let idInBook = hadith.idInBook
        let loaded = await Task.detached(priority: .userInitiated) { () -> (HadithIsnadTree?, HadithIsnadTreeLabels, Set<String>) in
            guard let tree = HadithIsnadTreeStore.shared.tree(id: id) else { return (nil, HadithIsnadTreeLabels(), []) }
            var labels = HadithIsnadTreeLabels()
            for node in tree.nodes {
                for narrator in node.narratorIDs where labels.names[narrator] == nil {
                    let profile = HadithNarratorStore.shared.profile(id: narrator)
                    labels.names[narrator] = profile?.name ?? ""
                    labels.english[narrator] = profile?.english ?? ""
                }
                if node.kind == .compiler, labels.compilers[node.slug] == nil {
                    labels.compilers[node.slug] = HadithChainStore.shared.pack?.books[node.slug]?.compilerArabic
                        ?? HadithCatalogBook.bySlug[node.slug]?.arabicTitle ?? node.slug
                }
            }
            let similar = Set(SimilarHadithsStore.shared.matches(slug: slug, idInBook: idInBook)
                                .filter { $0.tier == .similar }.map { "\($0.slug):\($0.idInBook)" })
            return (tree, labels, similar)
        }.value
        guard let tree = loaded.0 else {
            missing = true
            return
        }
        var opened: [String: HadithBookData] = [:]
        for ref in tree.refs where opened[ref.slug] == nil {
            guard let catalog = HadithCatalogBook.bySlug[ref.slug] else { continue }
            if let data = await HadithStore.shared.openOffMain(catalog) { opened[ref.slug] = data }
        }
        let books = opened
        let refs = tree.refs
        let numbers = await Task.detached(priority: .userInitiated) { () -> [String: String] in
            var out: [String: String] = [:]
            for ref in refs {
                if let number = books[ref.slug]?.hadith(numbered: ref.idInBook)?.displayNumber {
                    out["\(ref.slug):\(ref.idInBook)"] = number
                }
            }
            return out
        }.value
        var labels = loaded.1
        labels.numbers = numbers
        self.labels = labels
        similar = loaded.2
        self.tree = tree
        redraw()
        #if DEBUG
        // "-openIsnadTreeLeaf" (with -openIsnadTree): this narration's own compiler, pushed. Headless
        // verification only.
        if ProcessInfo.processInfo.arguments.contains("-openIsnadTreeLeaf"),
           let leaf = tree.nodes.first(where: { $0.kind == .compiler && $0.slug == slug && $0.refs.contains { $0.idInBook == idInBook } }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { pushedLeaf = Leaf(slug: leaf.slug, ids: leaf.refs.map(\.idInBook)) }
        }
        #endif
    }
}

/// The tree page as a sheet of its own, for a reading row's counts: the chain sheet's container, so a
/// narrator's page and a listed hadith push inside it and Open in Book closes it first.
struct HadithIsnadTreeSheet: View {
    @Environment(\.dismiss) private var dismiss

    let book: HadithCatalogBook
    let hadith: HadithBookData.Hadith
    let summary: HadithIsnadTreesPack.Summary

    var body: some View {
        SheetNavigationContainer {
            HadithIsnadTreeView(book: book, hadith: hadith, summary: summary)
                .sheetDismissToolbar()
        }
        // A pushed list carries a search bar at its foot: the sheet's screens end above it.
        .environment(\.nowPlayingInSheet, true)
        .hadithOpenInBook(dismiss: dismiss)
    }
}

/// Step in, step out, the whole tree: for a Mac, an iPad with a mouse, and a reader who prefers
/// buttons to a pinch. A view of its own, so a zoom that reaches an end redraws these three buttons
/// and not the page behind them.
struct HadithTreeZoomControls: View {
    @Environment(\.appearance) private var appearance
    private let settings = Settings.shared

    @ObservedObject var zoom: HadithTreeZoom

    var body: some View {
        VStack(spacing: 0) {
            button("plus", label: "Zoom in", disabled: !zoom.canZoomIn) { zoom.zoomIn() }
            Divider().frame(width: 28)
            button("minus", label: "Zoom out", disabled: !zoom.canZoomOut) { zoom.zoomOut() }
            Divider().frame(width: 28)
            // At the whole tree already, there is nothing for it to do.
            button(NewerSymbol.named("arrow.down.left.and.arrow.up.right"), label: "Show the whole tree", disabled: !zoom.canZoomOut) { zoom.showWhole() }
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.thinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
        .padding(14)
    }

    private func button(_ symbol: String, label: LocalizedStringKey, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .frame(width: 36, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundColor(disabled ? Color.secondary.opacity(0.5) : appearance.accent)
        .disabled(disabled)
        .accessibilityLabel(label)
    }
}

/// The narrations one road of the tree reaches in a compiler's book.
struct HadithIsnadLeafView: View {
    let slug: String

    /// The rows by their keys, made with the page: nothing to wait for (`HadithListEntry.make`).
    @StateObject private var list: HadithListModel

    init(slug: String, ids: [Int]) {
        self.slug = slug
        _list = StateObject(wrappedValue: HadithListModel(requests: ids.map { HadithListEntry.Request(slug: slug, idInBook: $0) }))
    }

    private var title: String { HadithCatalogBook.bySlug[slug]?.displayTitle ?? slug }

    var body: some View {
        HadithResolvedList(
            model: list,
            emptyText: String(localized: "No narration of this road could be read."),
            footnote: String(localized: "The narrations this road of the tree reaches in \(title).")
        ) {
            EmptyView()
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - The hadiths with the most chains

// Abu, 2026-11-23: "would be fire to see/filter Hadiths with the most amount of chains whether in
// narrators or add as a filter thing or as another navigation link like most overlap most chains".
// A page of its own, behind a door on the Hadith tab and one at the foot of each book: the hadiths
// that come down by the most chains, most first, each one's count the door to the tree of all of
// them. Nothing is counted or ranked here: Scripts/build_isnad_trees.py did both (`rank`) and the
// pack ships the lists (`HadithIsnadTreesPack.mostChains`). The same order is on offer in every
// list of narrations (`HadithListModel.Sort.chains`).

/// The page's list, made with the page: the pack's rows in the pack's order (`HadithListEntry.make`
/// reads no text), so the page is whole on the frame it opens. One book's own list stands in for the
/// shelf's when a chip asks for it (Abu, 2026-11-28: "allow me to check within a book alone"): the
/// pack ranked each book on its own, so a book's list holds every hadith of it with three chains or
/// more, not only those the shelf's list chose it for.
@MainActor
final class HadithMostChainsPage: ObservableObject {
    /// The book whose hadiths these are; nil lists the whole shelf's.
    @Published private(set) var book: HadithCatalogBook?
    @Published private(set) var list: HadithListModel
    /// The books with a list of their own, in the shelf's order, with how many hadiths each holds.
    let books: [(book: HadithCatalogBook, count: Int)]

    init(book: HadithCatalogBook?) {
        self.book = book
        list = Self.model(book: book)
        let store = HadithIsnadTreeStore.shared
        books = HadithCatalogBook.all.compactMap { catalog in
            let count = store.mostChains(slug: catalog.slug).count
            return count > 0 ? (catalog, count) : nil
        }
    }

    private static func model(book: HadithCatalogBook?, sort: HadithListModel.Sort = .chains,
                              grouping: HadithListModel.Grouping = .none) -> HadithListModel {
        let rows = HadithIsnadTreeStore.shared.mostChains(slug: book?.slug)
        return HadithListModel(requests: rows.map { HadithListEntry.Request(slug: $0.slug, idInBook: $0.idInBook) },
                               sort: sort, grouping: grouping)
    }

    /// The list of one book, or with nil the shelf's, in the order and groups the list was in, its
    /// search and its filter by the narrowest point carried over.
    func show(_ next: HadithCatalogBook?) {
        guard next?.slug != book?.slug else { return }
        let old = list
        let made = Self.model(book: next, sort: old.sort, grouping: old.grouping)
        made.narrowness = old.narrowness
        made.attribution = old.attribution
        made.query = old.query
        book = next
        list = made
    }
}

/// The hadiths with the most chains, the shelf's or one book's: the hero, the books (a chip shows one
/// book's own list), then the narrations in the list every study screen shares, sorted by the most
/// chains, hadiths or books and narrowed from the bar at its foot.
struct HadithMostChainsView: View {
    private let settings = Settings.shared
    @StateObject private var page: HadithMostChainsPage

    init(book: HadithCatalogBook? = nil) {
        _page = StateObject(wrappedValue: HadithMostChainsPage(book: book))
    }

    var body: some View {
        HadithResolvedList(
            model: page.list,
            emptyText: String(localized: "No hadith here has enough chains to be listed."),
            footnote: String(localized: "A chain is the narrators as written, from the top down to one compiler, counted once however many narrations repeat it. The narrations counted with a hadith carry its text or similar wording, and each hadith is listed once. A narration whose text only points at another one is left out. The counts describe this shelf of books; they are not a ruling on any hadith."),
            opensTrees: true
        ) {
            ResourceHeroSection(ResourceHero(
                eyebrow: (page.book?.displayTitle ?? String(localized: "Hadiths With the Most Chains")).localizedUppercase,
                systemImage: "arrow.triangle.branch",
                headline: String(localized: "The Most Widely Carried"),
                message: String(localized: "Ordered by how many chains carry each hadith on this shelf. Tap a count to see every chain as one tree.")
            ).folding(.message))

            if page.books.count > 1 {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            chip(nil, title: String(localized: "All Books"), count: HadithIsnadTreeStore.shared.mostChainsCount)
                            ForEach(page.books, id: \.book.slug) { entry in
                                chip(entry.book, title: entry.book.displayTitle, count: entry.count)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    // Edge to edge inside the card, so a chip slides out under the card's own edge.
                    .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 10, trailing: 0))
                } header: {
                    SectionPillHeader(title: String(localized: "Books").localizedUppercase, count: page.books.count)
                } footer: {
                    Text("All Books lists each hadith once, in the book that carries it best. A book on its own lists every hadith of it with three chains or more.")
                }
            }
        }
        .navigationTitle(String(localized: "Most Chains"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func chip(_ book: HadithCatalogBook?, title: String, count: Int) -> some View {
        let chosen = page.book?.slug == book?.slug
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { page.show(book) }
        } label: {
            Text(verbatim: "\(title) \(count.formatted())")
                .monospacedDigit()
        }
        .buttonStyle(.accentChip(filled: chosen))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// The door to the page, as the app's door row: at the foot of a book (its own list), and in the
/// Hadith tab's NARRATORS section (the shelf's). Shown only where the list holds something.
struct HadithMostChainsDoor: View {
    private let settings = Settings.shared

    /// The book the door stands in, whose list it opens; nil opens the shelf's.
    let book: HadithCatalogBook?
    /// How many hadiths the list behind the door holds.
    let count: Int
    let open: () -> Void

    var body: some View {
        Button {
            settings.hapticFeedback()
            open()
        } label: {
            let caption = String(localized: "\(count) hadiths, the most chains first")
            if book == nil {
                HadithPictureDoorLabel(title: String(localized: "Hadiths With the Most Chains"), caption: caption, art: .mostChains)
            } else {
                SettingsRowLabel(title: String(localized: "Most Chains in This Book"),
                                 systemImage: "arrow.triangle.branch", subtitle: caption, showsChevron: true)
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        // The list and the counts its order reads, inflated off the main thread while the door is
        // on screen, so the page behind it is whole on its first frame.
        .task(id: book?.slug) {
            let slug = book?.slug
            await Task.detached(priority: .utility) { Self.prewarm(slug: slug) }.value
        }
    }

    /// Reads the list behind a door and one count from each book it names: the pack's blocks the
    /// page will sort by are then in the cache.
    nonisolated static func prewarm(slug: String?) {
        let store = HadithIsnadTreeStore.shared
        for book in Set(store.mostChains(slug: slug).map(\.slug)) {
            _ = store.summary(slug: book, idInBook: 1)
        }
    }
}
/// The door under Hadiths With the Most Chains to every kind of hadith the app names (Abu,
/// 2026-11-29: "add another thing like this underneath most amount of chains"): the kinds a search
/// could open one at a time ("mutawaatir", "mawqoof"), all on one page with how many of each.
struct HadithKindsDoor: View {
    private let settings = Settings.shared
    let open: () -> Void

    var body: some View {
        Button {
            settings.hapticFeedback()
            open()
        } label: {
            HadithPictureDoorLabel(title: String(localized: "Kinds of Hadith"),
                                   caption: String(localized: "Mutawaatir, Ghareeb, Agreed Upon and more"), art: .kinds)
        }
        .buttonStyle(.plain)
        // The page's counts, a pass over the whole shelf, made off the main thread while the door is
        // on screen, so the page is whole on its first frame.
        .task {
            await Task.detached(priority: .utility) { _ = HadithKindCounts.shelf() }.value
        }
    }
}

/// The door to the shortest chains, under Hadiths With the Most Chains on the Narrators & Chains page
/// (Abu, 2026-12-06): the list of `HadithClass.shortestChains`, the kind the Kinds of Hadith page also
/// lists. Its count is the shelf's pass, made off the main thread while the door is on screen, so the
/// page behind it is whole on its first frame.
struct HadithShortestChainsDoor: View {
    private let settings = Settings.shared
    let open: () -> Void

    @State private var count: Int?

    var body: some View {
        Button {
            settings.hapticFeedback()
            open()
        } label: {
            // The Most Chains door's grammar ("4,636 hadiths, the most chains first"), so the twins read as a pair.
            HadithPictureDoorLabel(title: String(localized: "Hadiths With the Shortest Chains"),
                                   caption: count.map { String(localized: "\($0) hadiths, the fewest narrators first") }
                                       ?? String(localized: "The fewest narrators to the Prophet ﷺ first"),
                                   art: .shortest)
        }
        .buttonStyle(.plain)
        .task {
            let found = await Task.detached(priority: .utility) { HadithKindCounts.shelf().count(.shortestChains) }.value
            if found > 0 { count = found }
        }
    }
}

/// Every kind of hadith the app names, with how many of each the shelf holds, each opening its page
/// (`HadithClassView`): by the narrowest point of the chains, then by whose words the report ends with.
/// The first two groups open on the drawing Hadith Stats has of them (2026-12-30), which says what the
/// footers used to; what is left of those says what is left out and why, the unplaced rows' reasons included
/// (Abu, 2026-11-29, of the 5,874 without an attribution: "Why no label?").
struct HadithKindsView: View {
    @Environment(\.appearance) private var appearance
    private let counts = HadithKindCounts.shelf()
    /// The kind a tap on a drawing opens.
    @State private var opened: HadithClass?

    var body: some View {
        List {
            Section {
                DataChartBlock(title: String(localized: "Hadiths by their narrowest point"),
                               note: String(localized: "Each chain runs down from the Prophet ﷺ, a layer of narrators for each generation, its narrowest point lit.")) {
                    HadithKindPicture(columns: HadithNarrowness.allCases.map { HadithKindColumn($0, count: counts.count(HadithClass($0))) },
                                      accent: appearance.accent) { opened = $0 }
                }
                .themedListRowBackground()
                ForEach([HadithNarrowness.mutawaatir, .mashhoor, .azeez, .ghareeb]) { name in
                    kindRow(HadithClass(name))
                }
                kindRow(.aaHaad)
            } header: {
                Text("BY THE NARROWEST POINT")
            } footer: {
                Text("A count of narrators, not a grade. \(counts.notCounted) of the app's \(counts.total) hadiths have no chains to count.")
            }

            // The shortest chains (Abu, 2026-12-06: "have another navigation link which is like
            // shortest chain/link"), the other measure the chains give beside the narrowest point.
            Section {
                kindRow(.shortestChains)
            } header: {
                Text("BY THE LENGTH OF THE CHAIN")
            } footer: {
                Text("Counted from each narration's own chain, by its shortest road.")
            }

            Section {
                DataChartBlock(title: String(localized: "Hadiths by whose words they are"),
                               note: String(localized: "Each chain rises from the compiler to the one whose words the report ends with.")) {
                    HadithKindPicture(columns: HadithAttribution.allCases.map { HadithKindColumn($0, count: counts.count(HadithClass($0))) },
                                      accent: appearance.accent, rungs: HadithKindColumn.rungNames) { opened = $0 }
                }
                .themedListRowBackground()
                ForEach(HadithAttribution.allCases) { kind in
                    kindRow(HadithClass(kind))
                }
            } header: {
                Text("BY WHOSE WORDS")
            } footer: {
                // Largest reason first (Scripts/build_hadith_attribution.py's tally, 2026-11-29: 4,769
                // without a chain or a word of the Prophet, then 286, 277, 202, 181 and 159).
                Text("\(counts.unplaced) hadiths are left unplaced rather than guessed. Most have no chain the app could read and no word of the Prophet ﷺ; the rest have a chain that stops short, or are a Companion's \"the Sunnah is\" or \"we used to\", which most scholars count as marfoo‘.")
            }

            // Agreed upon, a section of its own (Abu, 2026-11-30: "put agreed upon there too as its own
            // section"), and the qudsi hadiths, which the page did not list until then.
            Section {
                kindRow(HadithClass(.agreed))
                agreedByBook.themedListRowBackground()
            } header: {
                Text("IN BOTH SAHIHS")
            } footer: {
                // How each was found is at the foot of the kind's own page.
                Text("Every book's copy of such a hadith is counted.")
            }

            Section {
                kindRow(HadithClass(.qudsi))
            } header: {
                Text("RELATED FROM ALLAH")
            }
        }
        .applyConditionalListStyle()
        .navigationTitle("Kinds of Hadith")
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $opened) { HadithClassView(kind: $0) }
    }

    /// The agreed-upon hadiths as one bar: the two Sahihs' copies, then those of the books that carry them too.
    private var agreedByBook: some View {
        let byBook = counts.marks[.agreed] ?? [:]
        let sahihs = ["bukhari", "muslim"]
        let others = byBook.filter { !sahihs.contains($0.key) }.values.reduce(0, +)
        let parts = sahihs.map { (HadithCatalogBook.bySlug[$0]?.displayTitle ?? $0, byBook[$0] ?? 0) }
            + [(String(localized: "Other books"), others)]
        let inks: [Color] = [appearance.accent, appearance.accent.opacity(0.55), Color(.systemGray3)]
        return VStack(alignment: .leading, spacing: 10) {
            DataSplitBar(parts: parts.indices.map { index in
                DataSplitBar.Part(id: parts[index].0, value: Double(parts[index].1), color: inks[index],
                                  spoken: String(localized: "\(parts[index].1) hadiths"), heading: parts[index].0)
            })
            FlowLegend(items: parts.indices.map { (parts[$0].0, inks[$0], parts[$0].1) })
        }
        .padding(.vertical, 6)
    }

    private func kindRow(_ kind: HadithClass) -> some View {
        NavigationLink {
            LazyDestination { HadithClassView(kind: kind) }
        } label: {
            SettingsRowLabel(title: kind.title,
                             systemImage: kind.systemImage,
                             subtitle: kind.definition,
                             // An accessory, held at its size: as the row's value it gave way to the
                             // two-line definition and read "4:" or "3,...".
                             accessory: AnyView(
                                Text(counts.count(kind).formatted())
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .fixedSize()
                             ),
                             subtitleLineLimit: 3)
        }
        .themedListRowBackground()
    }
}

/// The hadiths of one kind across the shelf (`HadithClass`): every mutawaatir hadith, every mawqoof
/// one, and so on, opened from a search that names the kind. A kind of more than `wholeShelfLimit`
/// rows (ghareeb, marfoo‘) lists one book at a time, the book chips choosing which, so the page is
/// whole on its first frame; a smaller one starts on All Books. The shortest chains list a length at a
/// time, the length chips choosing which (Abu, 2026-12-06: "have different groupings ... 3 4 5 6 7 and
/// the highest we have"), each length by the same rule: three narrators' 1,053 on All Books, five's
/// 23,070 a book at a time.
@MainActor
final class HadithClassPage: ObservableObject {
    static let wholeShelfLimit = 8_000

    let kind: HadithClass
    /// The shortest chains' lengths, fewest narrators first, with how many hadiths each holds; empty
    /// for every other kind.
    let lengths: [(length: Int, count: Int)]
    /// The length shown, among `lengths`; nil for every other kind.
    @Published private(set) var length: Int?
    @Published private(set) var book: HadithCatalogBook?
    @Published private(set) var list: HadithListModel
    /// Every book holding the kind (at the length shown), in the shelf's order, with its rows by
    /// `idInBook`.
    @Published private(set) var books: [(book: HadithCatalogBook, rows: [Int])]
    /// Every hadith of the kind on the shelf, the hero's count.
    let total: Int
    /// The hadiths the book chips share: the kind's, or the length's.
    private(set) var shown: Int

    var allowsWholeShelf: Bool { shown <= Self.wholeShelfLimit }

    /// `length` opens the shortest chains on that length (Hadith Stats' chart); nil, or one the
    /// shelf lacks, opens on the fewest.
    init(kind: HadithClass, length wanted: Int? = nil) {
        self.kind = kind
        let lengths = kind.shortest ? HadithKindCounts.shelf().lengths : []
        let length = lengths.first { $0.length == wanted }?.length ?? lengths.first?.length
        let found = Self.books(kind: kind, length: length)
        let shown = found.reduce(0) { $0 + $1.rows.count }
        self.lengths = lengths
        self.length = length
        books = found
        self.shown = shown
        total = kind.shortest ? lengths.reduce(0) { $0 + $1.count } : shown
        let start = shown <= Self.wholeShelfLimit ? nil : found.first?.book
        book = start
        // The shortest chains open on the fewest narrators, the most chains first, by book; a label in
        // the books' order, grouped by book; a name by the narrowest point by the most chains.
        list = Self.model(books: found, book: start,
                          sort: kind.shortest ? .shortest : kind.isLabel ? .book : .chains,
                          grouping: start == nil && (kind.isLabel || kind.shortest) ? .book : .none)
        #if DEBUG
        // Screenshots: "-launchShortestLength 10" opens the page on that length.
        let args = ProcessInfo.processInfo.arguments
        if kind.shortest, let at = args.firstIndex(of: "-launchShortestLength"), args.indices.contains(at + 1),
           let wanted = Int(args[at + 1]) {
            show(length: wanted)
        }
        #endif
    }

    /// The books holding the kind, at one length for the shortest chains.
    private static func books(kind: HadithClass, length: Int?) -> [(book: HadithCatalogBook, rows: [Int])] {
        let byLength = length.map { HadithKindCounts.shelf().lengthRows[$0] ?? [:] }
        return HadithCatalogBook.all.compactMap { catalog -> (book: HadithCatalogBook, rows: [Int])? in
            let rows = byLength.map { $0[catalog.slug] ?? [] } ?? kind.rows(in: catalog)
            return rows.isEmpty ? nil : (catalog, rows)
        }
    }

    private static func model(books: [(book: HadithCatalogBook, rows: [Int])], book: HadithCatalogBook?,
                              sort: HadithListModel.Sort, grouping: HadithListModel.Grouping) -> HadithListModel {
        let chosen = books.filter { book == nil || $0.book.slug == book?.slug }
        let requests = chosen.flatMap { entry in
            entry.rows.map { HadithListEntry.Request(slug: entry.book.slug, idInBook: $0) }
        }
        return HadithListModel(requests: requests, sort: sort, grouping: grouping)
    }

    /// The old list's filters and search, carried into the new one.
    private func carry(from old: HadithListModel, into made: HadithListModel) {
        made.narrowness = old.narrowness
        made.attribution = old.attribution
        made.query = old.query
    }

    /// One book's list, or with nil the shelf's, its order, groups, filters and search carried over.
    func show(_ next: HadithCatalogBook?) {
        guard next?.slug != book?.slug, next != nil || allowsWholeShelf else { return }
        let old = list
        let made = Self.model(books: books, book: next, sort: old.sort, grouping: old.grouping)
        carry(from: old, into: made)
        book = next
        list = made
    }

    /// The shortest chains of another length: on All Books where they are few enough, otherwise the
    /// book shown kept where the length has it. The order, filters and search carry over; the groups
    /// are by book on All Books and none for one book, unless another was chosen.
    func show(length next: Int) {
        guard kind.shortest, next != length else { return }
        let old = list
        let found = Self.books(kind: kind, length: next)
        let count = found.reduce(0) { $0 + $1.rows.count }
        let start = count <= Self.wholeShelfLimit ? nil
            : (found.first { $0.book.slug == book?.slug } ?? found.first)?.book
        let grouping: HadithListModel.Grouping = old.grouping == .book || old.grouping == .none
            ? (start == nil ? .book : .none) : old.grouping
        let made = Self.model(books: found, book: start, sort: old.sort, grouping: grouping)
        carry(from: old, into: made)
        length = next
        books = found
        shown = count
        book = start
        list = made
    }
}

/// The page a search for a kind opens: what the kind means, the books holding it, then its hadiths in
/// the list every study screen shares, sorted by the most chains, hadiths or books and narrowed from
/// the bar at its foot.
struct HadithClassView: View {
    private let settings = Settings.shared
    @StateObject private var page: HadithClassPage

    init(kind: HadithClass, length: Int? = nil) {
        _page = StateObject(wrappedValue: HadithClassPage(kind: kind, length: length))
    }

    var body: some View {
        let kind = page.kind
        HadithResolvedList(
            model: page.list,
            emptyText: String(localized: "No hadith on this shelf is of this kind."),
            footnote: kind.footnote,
            opensTrees: true
        ) {
            ResourceHeroSection(ResourceHero(
                eyebrow: ([String(localized: "\(page.total) hadiths")]
                    + (page.books.count > 1 ? [SearchResultCount.text(page.books.count, .book)] : []))
                    .joined(separator: " • ").localizedUppercase,
                systemImage: kind.systemImage,
                headline: kind.title,
                arabic: kind.arabic,
                // Where the kind has a drawing, its meaning stands beside that.
                message: HadithKindLesson.draws(kind) ? "" : kind.explanation
            ) {
                HadithKindLesson(kind: kind)
            }.folding(.message))

            if let first = page.lengths.first, let last = page.lengths.last {
                Section {
                    // The lengths as columns (Abu, 2026-12-06: "would be nice to have diagrams and
                    // histograms"): the one shown in full ink, a tap on another shows it.
                    DataColumnChart(
                        bars: page.lengths.map { entry in
                            DataBar(id: "\(entry.length)", label: "\(entry.length)", value: Double(entry.count),
                                    spoken: String(localized: "\(entry.count) hadiths"))
                        },
                        selected: page.length.map { "\($0)" },
                        height: 130,
                        select: { bar in
                            guard let length = Int(bar.id) else { return }
                            settings.hapticFeedback()
                            withAnimation(.easeInOut) { page.show(length: length) }
                        }
                    )
                    .padding(.vertical, 6)
                    .accessibilityLabel(Text("Hadiths by narrators to the Prophet ﷺ"))

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(page.lengths, id: \.length) { entry in
                                lengthChip(entry.length, count: entry.count)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 10, trailing: 0))
                } header: {
                    // "3–10": the fewest narrators the shelf's chains have and the most.
                    SectionPillHeader(title: String(localized: "Narrators to the Prophet ﷺ").localizedUppercase,
                                      count: page.lengths.count,
                                      countText: first.length == last.length ? nil : "\(first.length)\u{2013}\(last.length)")
                }
            }

            if page.books.count > 1 || !page.allowsWholeShelf {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            if page.allowsWholeShelf {
                                chip(nil, title: String(localized: "All Books"), count: page.shown)
                            }
                            ForEach(page.books, id: \.book.slug) { entry in
                                chip(entry.book, title: entry.book.displayTitle, count: entry.rows.count)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 10, trailing: 0))
                } header: {
                    SectionPillHeader(title: String(localized: "Books").localizedUppercase, count: page.books.count)
                } footer: {
                    if !page.allowsWholeShelf {
                        Text("So many hadiths are listed one book at a time. The filters at the foot narrow the book shown.")
                    }
                }
            }
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// "3 narrators · 1,053": a length of the shortest chains and how many hadiths have it.
    private func lengthChip(_ length: Int, count: Int) -> some View {
        let chosen = page.length == length
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { page.show(length: length) }
        } label: {
            Text(verbatim: "\(HadithReachLine.lengthWords(length)) \u{00B7} \(count.formatted())")
                .monospacedDigit()
        }
        .buttonStyle(.accentChip(filled: chosen))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func chip(_ book: HadithCatalogBook?, title: String, count: Int) -> some View {
        let chosen = page.book?.slug == book?.slug
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { page.show(book) }
        } label: {
            Text(verbatim: "\(title) \(count.formatted())")
                .monospacedDigit()
        }
        .buttonStyle(.accentChip(filled: chosen))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
#endif
