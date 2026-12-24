import SwiftUI

#if os(iOS)
// What the pictures on the Islam tab's pages share (Abu, 2026-12-16: "go one by one section by section ...
// do as much as u can artwork graphics diagrams charts"): the finger on a picture made of tiles, beads or
// points, the door row that leads to a page of them, and the section that holds that door. Charts with
// axes keep the kit in DataCharts.swift; the callout, the haptic and the recognizers are that kit's too.

// MARK: - The finger

extension View {
    /// Words that stand inside a drawn shape (a letter on a stone, a name in a ring). The shape is as wide as
    /// the screen lets it be, so they stop growing a little past the standard size; the same words are said in
    /// full, at any size, in the rows and the callout beside the picture.
    func insidePicture() -> some View { dynamicTypeSize(...DynamicTypeSize.xLarge) }

    /// Arabic turned on its side. An Urdu interface sets the system's Arabic in Nastaliq, which slants down a
    /// line and loses strokes when it is turned, so a word on a wheel asks for the upright hand.
    @ViewBuilder func uprightArabic() -> some View {
        if #available(iOS 17.0, *) { typesettingLanguage(Locale.Language(identifier: "ar")) } else { self }
    }
}

/// One thing in a picture a finger can rest on: which it is, and the box it fills.
struct PictureSpot<ID: Hashable>: Equatable, Identifiable {
    let id: ID
    let frame: CGRect
    /// The ring's corner: half the box for something round.
    var corner: CGFloat = 4
}

/// The finger over a picture: a ring round the spot under it and that spot's words above it. Laid over the
/// drawing, so the drawing itself is never made again while the finger moves. Places are the view's own,
/// left to right in every language: a picture that runs from the right mirrors its own frames.
struct PictureScrub<ID: Hashable>: View {
    let find: (CGPoint) -> PictureSpot<ID>?
    let callout: (ID) -> DataCallout?
    var tap: ((ID) -> Void)? = nil
    /// Told each spot the finger reaches, for a picture whose words stand beside it rather than over it.
    var reached: ((ID) -> Void)? = nil
    var ringed = true
    /// A round picture's ring, where a drag may start in any direction (`DataScrubSurface.turns`).
    var turns: ((CGPoint) -> Bool)? = nil

    @Environment(\.layoutDirection) private var direction
    @State private var shown: PictureSpot<ID>?

    var body: some View {
        ZStack(alignment: .topLeading) {
            DataScrubSurface(track: { location in
                let next = location.flatMap(find)
                DataScrubFeedback.step(from: shown.map { AnyHashable($0.id) }, to: next.map { AnyHashable($0.id) })
                if next != shown {
                    shown = next
                    if let next { reached?(next.id) }
                }
            }, tap: tap.map { tap -> (CGPoint) -> Void in
                { location in
                    guard let spot = find(location) else { return }
                    Settings.shared.hapticFeedback()
                    tap(spot.id)
                }
            }, turns: turns)
            if let shown {
                if ringed {
                    RoundedRectangle(cornerRadius: shown.corner + 2, style: .continuous)
                        .strokeBorder(Color.primary, lineWidth: 1.5)
                        .frame(width: shown.frame.width + 4, height: shown.frame.height + 4)
                        .position(x: shown.frame.midX, y: shown.frame.midY)
                        .allowsHitTesting(false)
                }
                if let said = callout(shown.id) {
                    DataCalloutPlacement(x: shown.frame.midX, top: shown.frame.minY - 2, ceiling: 0) {
                        DataCalloutView(callout: said).environment(\.layoutDirection, direction)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// The spot nearest a finger, for a picture of points: nil when none lies within `reach`.
func nearestSpot<ID: Hashable>(_ spots: [PictureSpot<ID>], to point: CGPoint, reach: CGFloat) -> PictureSpot<ID>? {
    var best: (spot: PictureSpot<ID>, distance: CGFloat)?
    for spot in spots {
        let distance = max(0, hypot(spot.frame.midX - point.x, spot.frame.midY - point.y) - spot.frame.width / 2)
        if distance <= reach, distance < (best?.distance ?? .infinity) { best = (spot, distance) }
    }
    return best?.spot
}

// MARK: - The surahs as columns

/// A figure for each of the 114 surahs as thin columns, al-Fatihah at the right.
struct SurahColumns: View {
    let values: [Double]
    let color: Color
    var height: CGFloat = 120
    let label: String
    /// A tap on a column, by its index, where a surah leads somewhere.
    var tap: ((Int) -> Void)? = nil
    let callout: (Int) -> DataCallout?

    var body: some View {
        let top = max(values.max() ?? 0, 0.000001)
        VStack(spacing: 4) {
            HeightFromWidth(height: { _ in height }) {
                GeometryReader { geometry in
                    let size = geometry.size, step = size.width / CGFloat(max(values.count, 1))
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            for (index, value) in values.enumerated() {
                                let tall = max(size.height * CGFloat(value / top), value > 0 ? 1.5 : 0.6)
                                context.fill(Path(roundedRect: CGRect(x: size.width - step * CGFloat(index + 1) + 0.35, y: size.height - tall, width: step - 0.7, height: tall), cornerRadius: 0.8),
                                             with: .color(color.opacity(0.85)))
                            }
                        }
                        PictureScrub<Int>(find: { point in
                            let index = Int((size.width - point.x) / step)
                            guard values.indices.contains(index) else { return nil }
                            let tall = max(size.height * CGFloat(values[index] / top), 2)
                            return PictureSpot(id: index, frame: CGRect(x: size.width - step * CGFloat(index + 1), y: size.height - tall, width: step, height: tall), corner: 1)
                        }, callout: callout, tap: tap)
                    }
                }
            }
            // Its two ends numbered: in a left-to-right language nothing else says it starts at the right.
            HStack {
                Text(verbatim: values.count.formatted())
                Spacer(minLength: 0)
                Text(verbatim: 1.formatted())
            }
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

// MARK: - The picker

/// What a picture is showing, as a pill that opens the others: one look on every page of pictures.
struct PicturePicker<ID: Hashable>: View {
    @Environment(\.appearance) private var appearance
    let title: String
    var color: Color? = nil
    let options: [(id: ID, name: String)]
    @Binding var selection: ID

    var body: some View {
        Menu {
            Picker(title, selection: $selection) {
                ForEach(options, id: \.id) { Text($0.name).tag($0.id) }
            }
        } label: {
            HStack(spacing: 7) {
                if let color { Circle().fill(color).frame(width: 10, height: 10) }
                Text(title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.bold))
            }
            .foregroundStyle(appearance.accent)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(ChipShape(.caption2).fill(appearance.accent.opacity(0.13)))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - The legend

/// What a picture's colors are, with how much each holds: as many to a line as fit.
struct FlowLegend: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let items: [(name: String, color: Color, count: Int?)]

    init(items: [(String, Color, Int)]) { self.items = items.map { ($0.0, $0.1, $0.2) } }
    init(names: [(String, Color)]) { items = names.map { ($0.0, $0.1, nil) } }

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .topLeading), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
        LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
            ForEach(items, id: \.name) { item in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    RoundedRectangle(cornerRadius: 2.5).fill(item.color).frame(width: 9, height: 9)
                    Text(item.name).fixedSize(horizontal: false, vertical: true)
                    if let count = item.count {
                        Spacer(minLength: 4)
                        Text(verbatim: count.formatted()).monospacedDigit()
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

// MARK: - The door

/// The door to a page of pictures: a small drawing of what is behind it on a plate, the page's name and
/// one line. The plate is the size of Arabic Practice's (`ArabicTopicLinkLabel(wideSpecimen:)`), so a door
/// to pictures and a door to a drill read as one family.
struct PictureDoorLabel<Art: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var grown: CGFloat = 1

    let title: String
    let caption: String
    @ViewBuilder let art: Art

    var body: some View {
        let scale = min(max(grown, 1), 1.25)
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                             : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        layout {
            art
                .padding(7)
                .frame(width: 88 * scale, height: 56 * scale)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(appearance.accent.opacity(0.12))
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// IN PICTURES: the one door to a resource's page of pictures, in the same place on every resource, after
/// START HERE and before its content. `warm` counts what the page draws while its door is on the screen,
/// so the page opens on its pictures: they used to be counted once it was open, and came in one by one
/// (Abu, 2026-12-23: "some pics from the charts like for dua take a second to load").
struct InPicturesSection<Door: View>: View {
    var warm: () async -> Void = {}
    @ViewBuilder let door: Door

    var body: some View {
        Section {
            door.task { await warm() }
        } header: {
            ResourceSectionHeader(String(localized: "IN PICTURES"), icon: "chart.bar.xaxis")
        }
    }
}

// MARK: - Sizes

/// As wide as it is offered and as tall as its own picture needs at that width, for a picture whose
/// height follows the names beside it rather than a fixed shape.
struct HeightFromWidth: Layout {
    let height: (CGFloat) -> CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offered = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 320)).width
        let width = offered.isFinite ? offered : 480
        return CGSize(width: width, height: height(width))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews { subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size)) }
    }
}

/// A row of buttons that share its width by how long their words are: each gets its own width and an even part
/// of what is left, so a long one ("Überrasch mich") is whole while a short one gives up only air. A row too
/// narrow for them all takes the same part from each. Every button is as tall as the tallest.
struct WordShareRow: Layout {
    var spacing: CGFloat = 10

    private func widths(_ width: CGFloat, _ subviews: Subviews) -> [CGFloat] {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }, total = ideal.reduce(0, +)
        let room = max(0, width - spacing * CGFloat(max(0, subviews.count - 1)))
        guard total > 0 else { return ideal }
        if room < total { return ideal.map { $0 * room / total } }
        let spare = (room - total) / CGFloat(subviews.count)
        return ideal.map { $0 + spare }
    }

    private func height(_ widths: [CGFloat], _ subviews: Subviews) -> CGFloat {
        zip(subviews, widths).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }.max() ?? 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }.reduce(0, +) + spacing * CGFloat(max(0, subviews.count - 1))
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? ideal
        return CGSize(width: width, height: height(widths(width, subviews), subviews))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(bounds.width, subviews)) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }
}

/// The type size at which a name's longest word stands whole on one line of a small box. Text that only shrinks
/// to fit breaks a long word in two first ("Verstorbe n"), because a broken word still counts as fitting.
enum WordFit {
    static func size(_ text: String, from size: CGFloat, down floor: CGFloat = 7.5, weight: UIFont.Weight, width: CGFloat) -> CGFloat {
        let words = text.split { $0 == " " || $0 == "-" || $0 == "\u{AD}" }.map(String.init)
        let longest = DataTextWidth.widest(words, size: size, weight: weight)
        guard longest > width, longest > 0 else { return size }
        return max(floor, (size * width / longest * 10).rounded(.down) / 10)
    }
}

// MARK: - Small shapes

/// A slice of a ring, or of a disc where `hole` is zero. Angles in turns from the top, clockwise.
struct RingSlice: Shape {
    var from: Double
    var to: Double
    var hole: CGFloat = 0

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(from, to) }
        set { from = newValue.first; to = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY), radius = min(rect.width, rect.height) / 2
        let start = Angle.radians((from - 0.25) * 2 * .pi), end = Angle.radians((to - 0.25) * 2 * .pi)
        var path = Path()
        guard to > from else { return path }
        path.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: false)
        if hole > 0 {
            path.addArc(center: center, radius: radius * hole, startAngle: end, endAngle: start, clockwise: true)
        } else {
            path.addLine(to: center)
        }
        path.closeSubpath()
        return path
    }
}

/// A star of `points` points, its inner corners at `inner` of the outer radius: the eight-pointed star of
/// Islamic geometry at `points: 8, inner: 0.765` (two squares, one turned an eighth).
struct PointedStar: Shape {
    var points = 8
    var inner: CGFloat = 0.765
    var turn: Double = 0

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY), radius = min(rect.width, rect.height) / 2
        var path = Path()
        for step in 0 ..< points * 2 {
            let angle = (Double(step) / Double(points * 2) + turn - 0.25) * 2 * .pi
            let reach = step.isMultiple(of: 2) ? radius : radius * inner
            let point = CGPoint(x: center.x + cos(angle) * reach, y: center.y + sin(angle) * reach)
            step == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}

/// A squarified treemap: boxes whose areas follow `values` (largest first), filling `rect`, each as near a
/// square as it can be. Laid from the right, as Arabic is read.
func treemap(_ values: [Double], in rect: CGRect) -> [CGRect] {
    let total = values.reduce(0, +)
    guard total > 0, rect.width > 0, rect.height > 0 else { return values.map { _ in .zero } }
    let scale = Double(rect.width * rect.height) / total
    let areas = values.map { $0 * scale }
    var boxes: [CGRect] = []
    var free = rect
    var index = 0

    func worst(_ row: ArraySlice<Double>, side: Double) -> Double {
        let sum = row.reduce(0, +)
        guard sum > 0, let top = row.max(), let low = row.min() else { return .infinity }
        return max(side * side * top / (sum * sum), sum * sum / (side * side * max(low, 0.0001)))
    }

    while index < areas.count {
        let side = Double(min(free.width, free.height))
        guard side > 0 else { boxes.append(contentsOf: areas[index...].map { _ in .zero }); break }
        var end = index + 1
        while end < areas.count, worst(areas[index ... end], side: side) <= worst(areas[index ..< end], side: side) { end += 1 }
        let sum = areas[index ..< end].reduce(0, +)
        if free.width >= free.height {
            let depth = CGFloat(sum) / free.height
            var y = free.minY
            for area in areas[index ..< end] {
                let length = CGFloat(area) / max(depth, 0.0001)
                boxes.append(CGRect(x: free.minX, y: y, width: depth, height: length))
                y += length
            }
            free = CGRect(x: free.minX + depth, y: free.minY, width: max(free.width - depth, 0), height: free.height)
        } else {
            let depth = CGFloat(sum) / free.width
            var x = free.minX
            for area in areas[index ..< end] {
                let length = CGFloat(area) / max(depth, 0.0001)
                boxes.append(CGRect(x: x, y: free.minY, width: length, height: depth))
                x += length
            }
            free = CGRect(x: free.minX, y: free.minY + depth, width: free.width, height: max(free.height - depth, 0))
        }
        index = end
    }
    // Mirrored: the largest box at the right.
    return boxes.map { CGRect(x: rect.minX + rect.maxX - $0.maxX, y: $0.minY, width: $0.width, height: $0.height) }
}
#endif
