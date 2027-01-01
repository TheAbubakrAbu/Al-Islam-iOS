import SwiftUI

#if os(iOS)
// The maps of the articles: real coastlines (`WorldLand`), rivers and lakes (`FigureWaters`), drawn as an old
// atlas would, with the places a page names and the roads between them. A map is data: a window onto the
// Earth, its places and its routes. North is up, and distances are true.

struct FigureMap: Equatable {
    struct Place: Equatable, Identifiable {
        enum Side { case left, right, above, below }
        /// How it is marked: a town, a mountain, a place whose site is only thought to be there, the Kaaba.
        enum Mark { case town, peak, unsure, kaabah, battle }
        let name: String
        let latitude: Double
        let longitude: Double
        var side: Side = .right
        /// What a finger on it reads.
        var note = ""
        var mark: Mark = .town
        /// The place's own name for the Atlas, where this map labels it with who or what was there ("Caesar", at
        /// Jerusalem); empty for a spot that is no place of its own.
        var atlas: String
        var id: String { name }

        init(_ name: String, _ latitude: Double, _ longitude: Double, _ side: Side = .right, _ note: String = "", mark: Mark = .town, atlas: String? = nil) {
            self.name = name; self.latitude = latitude; self.longitude = longitude; self.side = side; self.note = note; self.mark = mark; self.atlas = atlas ?? name
        }
    }

    struct Route: Equatable {
        /// Latitude, longitude, latitude, longitude ...
        let points: [Double]
        var paint = 0
        var name = ""
        var dashed = false
        /// How far it is, written beside the line on `side`. Such a line is a distance, not a journey:
        /// it has no arrow heads.
        var apart = ""
        var side: Place.Side = .right
        /// How far along the line the distance stands: off the middle where the map has a name of its own there.
        var along = 0.5
    }

    /// A land shaded as a soft round of colour, for a people whose borders nobody knows.
    struct Region: Equatable {
        let name: String
        let latitude: Double
        let longitude: Double
        /// Its reach in degrees.
        let reach: Double
        var paint = 0
        /// What a finger on its name reads.
        var note = ""
    }

    let west: Double, east: Double, north: Double, south: Double
    var places: [Place] = []
    var routes: [Route] = []
    var regions: [Region] = []
    /// A window of a few miles, with no coast in it: the ground alone.
    var isLocal = false
    /// The scale's length in kilometres.
    var scale = 500.0

    private var squeeze: Double { cos((north + south) / 2 * .pi / 180) }
    var aspect: CGFloat { CGFloat((east - west) * squeeze / (north - south)) }

    func point(_ latitude: Double, _ longitude: Double, _ width: CGFloat) -> CGPoint {
        let step = width / CGFloat((east - west) * squeeze)
        return CGPoint(x: CGFloat((longitude - west) * squeeze) * step, y: CGFloat(north - latitude) * step)
    }

    func kilometres(_ length: Double, _ width: CGFloat) -> CGFloat {
        CGFloat(length / 111.32) * width / CGFloat((east - west) * squeeze)
    }
}

/// The paints a figure tells its parts apart by, one fixed order. Each reads on a light card and a dark one.
enum FigurePaint {
    static let hexes: [UInt32] = [0xd0643f, 0x2a8f86, 0xd9962e, 0x3f78c9, 0x9a5fb5, 0x5a9a48, 0xc9527a, 0x7d8a99]
    static func hex(_ index: Int) -> UInt32 { hexes[((index % hexes.count) + hexes.count) % hexes.count] }
    static func color(_ index: Int) -> Color { .paint(hex(index)) }
}

struct FigureMapInk: View, Equatable {
    let map: FigureMap
    let land: [WorldLand.DegreeRing]

    static func == (a: Self, b: Self) -> Bool { a.map == b.map && a.land.count == b.land.count }

    /// The ranges and the sands, marked as an atlas marks them.
    private static let ranges: [[Double]] = [
        [28.6, 35.4, 25.5, 38, 21.6, 40.3, 18.2, 42.3, 15.2, 44], [37.6, 44.8, 34.4, 46.8, 31, 50.6, 28.4, 54, 27.4, 56.6], [36.8, 30.4, 37.2, 34.4, 38, 38.4, 38.4, 42.4],
        [37.4, 48.9, 36, 52, 36.6, 55.4], [43.4, 40.4, 42.6, 44.4, 41.4, 47.6], [34.4, 36.1, 33.4, 35.9], [28.9, 33.6, 28.3, 34.1], [31.4, -6, 34, -1, 35.6, 5], [23.2, 57.4, 22.8, 58.6], [36.2, 69, 35.4, 71], [15, 38.6, 12, 38.4, 9, 39.6],
    ]
    private static let sands: [[Double]] = [[19.6, 50.4, 3.6, 1.6], [28.2, 41, 1.8, 0.9], [23.6, 45.6, 0.7, 2.2], [26, 27, 3, 2.4], [28, 14, 5, 2.4], [27, 3, 5, 2.4], [33.6, 55, 1.6, 1.2]]
    private static let seas: [(String, Double, Double, Double, Double)] = [
        ("Red Sea", 21.4, 37.7, 62, 12), ("Mediterranean Sea", 34.4, 27.6, 4, 24), ("The Gulf", 27.2, 51.1, 38, 9), ("Arabian Sea", 17, 62.4, 0, 14), ("Black Sea", 43.2, 34, 0, 14), ("Caspian Sea", 40.6, 51, 72, 10), ("Red Sea", 26.2, 35.3, 58, 5),
    ]

    var body: some View {
        Canvas { context, size in
            let width = size.width
            let unit = width / 360
            draw(ground: context, size: size, unit: unit)
            for region in map.regions {
                let at = map.point(region.latitude, region.longitude, width), reach = map.kilometres(region.reach * 111.32, width)
                let hue = FigurePaint.color(region.paint)
                context.fill(Path(ellipseIn: CGRect(x: at.x - reach, y: at.y - reach, width: reach * 2, height: reach * 2)),
                             with: .radialGradient(Gradient(stops: [.init(color: hue.opacity(0.62), location: 0), .init(color: hue.opacity(0.4), location: 0.55), .init(color: hue.opacity(0), location: 1)]), center: at, startRadius: 0, endRadius: reach))
                if !region.name.isEmpty { label(context, region.name, at: at, size: 10.5 * unit.clamped(1, 1.5), hex: 0x33180c, weight: .heavy, spaced: true) }
            }
            for route in map.routes { draw(route: route, context, width: width, unit: unit) }
            for place in map.places { draw(place: place, context, size: size, unit: unit) }
            draw(scale: context, size: size, unit: unit)
        }
        .aspectRatio(map.aspect, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func smooth(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for index in 1 ..< max(points.count, 1) {
            let before = points[max(index - 2, 0)], a = points[index - 1], b = points[index], after = points[min(index + 1, points.count - 1)]
            path.addCurve(to: b, control1: CGPoint(x: a.x + (b.x - before.x) / 6, y: a.y + (b.y - before.y) / 6), control2: CGPoint(x: b.x - (after.x - a.x) / 6, y: b.y - (after.y - a.y) / 6))
        }
        return path
    }

    private func path(_ line: [Double], latitudeFirst: Bool, width: CGFloat) -> [CGPoint] {
        stride(from: 0, to: line.count - 1, by: 2).map { latitudeFirst ? map.point(line[$0], line[$0 + 1], width) : map.point(line[$0 + 1], line[$0], width) }
    }

    private func draw(ground context: GraphicsContext, size: CGSize, unit: CGFloat) {
        let width = size.width, box = CGRect(origin: .zero, size: size)
        let sand = GraphicsContext.Shading.linearGradient(Gradient(colors: [.paint(0xf0ddb2), .paint(0xe0c48c), .paint(0xd3b178)]), startPoint: .zero, endPoint: CGPoint(x: size.width * 0.4, y: size.height))
        if map.isLocal {
            context.fill(Path(box), with: sand)
            var dice = SceneDice(7)
            for _ in 0 ..< 46 { hill(context, at: CGPoint(x: dice.next(0...Double(size.width)), y: dice.next(0...Double(size.height))), size: CGFloat(dice.next(5...12)) * unit, fade: 0.5) }
            return
        }
        context.fill(Path(box), with: .linearGradient(Gradient(colors: [.paint(0x5d9aa3), .paint(0x2f6c7c)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        var ground = Path()
        for ring in land where ring.points.contains(where: { Double($0.x) > map.west - 14 && Double($0.x) < map.east + 14 && Double($0.y) > map.south - 14 && Double($0.y) < map.north + 14 }) {
            guard let first = ring.points.first else { continue }
            ground.move(to: map.point(Double(first.y), Double(first.x), width))
            for next in ring.points.dropFirst() { ground.addLine(to: map.point(Double(next.y), Double(next.x), width)) }
            ground.closeSubpath()
        }
        // The sea lightens toward the shore, line within line.
        for (line, alpha) in [(15.0, 0.12), (9.5, 0.15), (5, 0.2)] { context.stroke(ground, with: .color(.paint(0xd6ebe4, alpha)), style: StrokeStyle(lineWidth: CGFloat(line) * unit, lineJoin: .round)) }
        context.fill(ground, with: sand, style: FillStyle(eoFill: true))
        var inland = context
        inland.clip(to: ground, style: FillStyle(eoFill: true))
        var dice = SceneDice(11)
        for sand in Self.sands {
            let at = map.point(sand[0], sand[1], width), rx = map.kilometres(sand[2] * 100, width), ry = map.kilometres(sand[3] * 100, width)
            for _ in 0 ..< Int(min(150, rx * ry / 26)) {
                let turn = dice.next(0...(2 * .pi)), far = CGFloat(dice.next().squareRoot())
                let spot = CGPoint(x: at.x + CGFloat(cos(turn)) * rx * far, y: at.y + CGFloat(sin(turn)) * ry * far)
                inland.fill(Path(ellipseIn: CGRect(x: spot.x, y: spot.y, width: 1.1 * unit, height: 1.1 * unit)), with: .color(.paint(0x9a7340, 0.5)))
            }
        }
        // A closer map has larger hills, or its ranges thin to a line of specks.
        let bold = CGFloat(min(2, max(1, 22 / (map.east - map.west))))
        for range in Self.ranges {
            let points = path(range, latitudeFirst: true, width: width)
            for index in 1 ..< points.count {
                let a = points[index - 1], b = points[index], steps = max(1, Int(hypot(b.x - a.x, b.y - a.y) / (8.5 * unit * bold)))
                for step in 0 ..< steps {
                    let t = CGFloat(step) / CGFloat(steps)
                    hill(inland, at: CGPoint(x: a.x + (b.x - a.x) * t + CGFloat(dice.next(-2.5...2.5)) * unit * bold * bold, y: a.y + (b.y - a.y) * t + CGFloat(dice.next(-2.5...2.5)) * unit * bold), size: CGFloat(dice.next(4.6...7.6)) * unit * bold, fade: 0.75)
                }
            }
        }
        for lake in FigureWaters.lakes {
            var shape = smooth(path(lake, latitudeFirst: false, width: width)); shape.closeSubpath()
            context.fill(shape, with: .color(.paint(0x4c8b97)))
        }
        for river in FigureWaters.rivers { inland.stroke(smooth(path(river, latitudeFirst: false, width: width)), with: .color(.paint(0x4c8b97)), style: StrokeStyle(lineWidth: 1.3 * unit, lineCap: .round, lineJoin: .round)) }
        context.stroke(ground, with: .color(.paint(0x5b3d22, 0.75)), lineWidth: 0.7 * unit)
        let span = map.east - map.west
        for sea in Self.seas where sea.1 < map.north && sea.1 > map.south && sea.2 > map.west && sea.2 < map.east && sea.4 > span * 0.15 && sea.4 < span * 1.2 {
            var turned = context
            let at = map.point(sea.1, sea.2, width)
            turned.translateBy(x: at.x, y: at.y); turned.rotate(by: .degrees(sea.3))
            turned.draw(Text(verbatim: sea.0).font(.system(size: 9 * unit.clamped(1, 1.4), weight: .medium, design: .serif)).italic().foregroundColor(.paint(0xe6f3ee, 0.92)), at: .zero)
        }
    }

    private func hill(_ context: GraphicsContext, at: CGPoint, size: CGFloat, fade: Double) {
        var lit = Path(); lit.move(to: CGPoint(x: at.x - size * 0.6, y: at.y)); lit.addLine(to: CGPoint(x: at.x, y: at.y - size)); lit.addLine(to: CGPoint(x: at.x + size * 0.12, y: at.y)); lit.closeSubpath()
        var dark = Path(); dark.move(to: CGPoint(x: at.x, y: at.y - size)); dark.addLine(to: CGPoint(x: at.x + size * 0.62, y: at.y)); dark.addLine(to: CGPoint(x: at.x + size * 0.12, y: at.y)); dark.closeSubpath()
        context.fill(lit, with: .color(.paint(0xd9b987, fade))); context.fill(dark, with: .color(.paint(0x8f6a41, fade)))
    }

    private func draw(route: FigureMap.Route, _ context: GraphicsContext, width: CGFloat, unit: CGFloat) {
        let points = path(route.points, latitudeFirst: true, width: width), line = smooth(points), hue = FigurePaint.color(route.paint)
        context.stroke(line, with: .color(.paint(0xfff6df, 0.85)), style: StrokeStyle(lineWidth: 4.6 * unit, lineCap: .round, lineJoin: .round))
        context.stroke(line, with: .color(hue), style: StrokeStyle(lineWidth: 2.5 * unit, lineCap: .round, lineJoin: .round, dash: route.dashed ? [1 * unit, 5 * unit] : []))
        guard route.apart.isEmpty else {
            guard let spot = line.trimmedPath(from: 0, to: route.along).currentPoint else { return }
            let left = route.side == .left
            label(context, route.apart, at: CGPoint(x: spot.x + (left ? -8 : 8) * unit, y: spot.y), size: 10.5 * unit.clamped(1, 1.35),
                  hex: 0x33180c, weight: .heavy, anchor: left ? .trailing : .leading)
            return
        }
        // Which way: a head at the end, and one half way.
        for (from, to) in [(0.42, 0.45), (0.93, 0.97)] {
            guard let a = line.trimmedPath(from: 0, to: from).currentPoint, let b = line.trimmedPath(from: 0, to: to).currentPoint else { continue }
            let turn = atan2(b.y - a.y, b.x - a.x), size = 5.4 * unit
            var head = Path(); head.move(to: CGPoint(x: b.x + cos(turn) * size, y: b.y + sin(turn) * size))
            for side in [2.5, -2.5] { head.addLine(to: CGPoint(x: b.x + cos(turn + side) * size, y: b.y + sin(turn + side) * size)) }
            head.closeSubpath()
            context.fill(head, with: .color(hue)); context.stroke(head, with: .color(.paint(0xfff6df)), lineWidth: 0.7 * unit)
        }
    }

    private func label(_ context: GraphicsContext, _ text: String, at: CGPoint, size: CGFloat, hex: UInt32, weight: Font.Weight, spaced: Bool = false, anchor: UnitPoint = .center) {
        let words = Text(verbatim: spaced ? text.uppercased() : text).font(.system(size: size, weight: weight)).tracking(spaced ? 1.2 : 0)
        let halo = context.resolve(words.foregroundColor(.paint(0xfff4d8, 0.95)))
        for (dx, dy) in [(-1.1, 0.0), (1.1, 0), (0, -1.1), (0, 1.1), (-0.8, -0.8), (0.8, 0.8), (-0.8, 0.8), (0.8, -0.8)] { context.draw(halo, at: CGPoint(x: at.x + dx * size / 9, y: at.y + dy * size / 9), anchor: anchor) }
        context.draw(words.foregroundColor(.paint(hex)), at: at, anchor: anchor)
    }

    private func draw(place: FigureMap.Place, _ context: GraphicsContext, size: CGSize, unit: CGFloat) {
        let at = map.point(place.latitude, place.longitude, size.width), r = 3.6 * unit
        switch place.mark {
        case .town:
            context.fill(Path(ellipseIn: CGRect(x: at.x - r - 1.2 * unit, y: at.y - r - 1.2 * unit, width: (r + 1.2 * unit) * 2, height: (r + 1.2 * unit) * 2)), with: .color(.paint(0xfff6df)))
            context.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .color(.paint(0x7a2d17)))
        case .unsure:
            context.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .color(.paint(0xfff6df)))
            context.stroke(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .color(.paint(0x7a2d17)), style: StrokeStyle(lineWidth: 1.5 * unit, dash: [2 * unit, 1.6 * unit]))
        case .peak: hill(context, at: CGPoint(x: at.x, y: at.y + r), size: 13 * unit, fade: 1)
        case .kaabah:
            let w = 10 * unit, box = CGRect(x: at.x - w / 2, y: at.y - w / 2, width: w, height: w)
            context.fill(Path(roundedRect: box.insetBy(dx: -1.4 * unit, dy: -1.4 * unit), cornerRadius: 1.5 * unit), with: .color(.paint(0xfff6df)))
            context.fill(Path(box), with: .color(.paint(0x17130f))); context.fill(Path(CGRect(x: box.minX, y: box.minY + w * 0.22, width: w, height: w * 0.17)), with: .color(.paint(0xe5bf62)))
        case .battle:
            for turn in [CGFloat.pi / 4, 3 * .pi / 4] {
                var blade = Path(); blade.move(to: CGPoint(x: at.x - cos(turn) * r * 1.7, y: at.y - sin(turn) * r * 1.7)); blade.addLine(to: CGPoint(x: at.x + cos(turn) * r * 1.7, y: at.y + sin(turn) * r * 1.7))
                context.stroke(blade, with: .color(.paint(0xfff6df)), style: StrokeStyle(lineWidth: 4.4 * unit, lineCap: .round)); context.stroke(blade, with: .color(.paint(0x7a2d17)), style: StrokeStyle(lineWidth: 2.2 * unit, lineCap: .round))
            }
        }
        let gap = (place.mark == .kaabah || place.mark == .peak ? 9 : 6.5) * unit, text = 10.5 * unit.clamped(1, 1.35)
        let words = context.resolve(Text(verbatim: place.name).font(.system(size: text, weight: .bold))).measure(in: CGSize(width: 400, height: 60))
        switch place.side {
        case .right: label(context, place.name, at: CGPoint(x: min(at.x + gap, size.width - words.width - 3), y: at.y), size: text, hex: 0x33180c, weight: .bold, anchor: .leading)
        case .left: label(context, place.name, at: CGPoint(x: max(at.x - gap, words.width + 3), y: at.y), size: text, hex: 0x33180c, weight: .bold, anchor: .trailing)
        case .above: label(context, place.name, at: CGPoint(x: min(max(at.x, words.width / 2 + 3), size.width - words.width / 2 - 3), y: at.y - gap), size: text, hex: 0x33180c, weight: .bold, anchor: .bottom)
        case .below: label(context, place.name, at: CGPoint(x: min(max(at.x, words.width / 2 + 3), size.width - words.width / 2 - 3), y: at.y + gap), size: text, hex: 0x33180c, weight: .bold, anchor: .top)
        }
    }

    private func draw(scale context: GraphicsContext, size: CGSize, unit: CGFloat) {
        let long = map.kilometres(map.scale, size.width), y = size.height - 9 * unit, x = 10 * unit
        for (hex, line) in [(UInt32(0xfff6df), 4.0), (0x33180c, 1.4)] {
            var bar = Path(); bar.move(to: CGPoint(x: x, y: y - 3 * unit)); bar.addLine(to: CGPoint(x: x, y: y)); bar.addLine(to: CGPoint(x: x + long, y: y)); bar.addLine(to: CGPoint(x: x + long, y: y - 3 * unit))
            context.stroke(bar, with: .color(.paint(hex)), style: StrokeStyle(lineWidth: CGFloat(line) * unit, lineCap: .round, lineJoin: .round))
        }
        label(context, "\(Int(map.scale)) km", at: CGPoint(x: x + long + 5 * unit, y: y), size: 8 * unit.clamped(1, 1.3), hex: 0x33180c, weight: .semibold, anchor: .leading)
    }
}

private extension CGFloat {
    func clamped(_ low: CGFloat, _ high: CGFloat) -> CGFloat { self <= 1 ? self : Swift.min(Swift.max(self, low), high) }
}
#endif
