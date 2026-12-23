#if os(iOS)
import SwiftUI
import Adhan

// Flight Mode's globe: the whole Earth from far away, turned so the aircraft is in the middle.
//
// Abu, 2026-12-12: "would be cool if u can download Apple Maps on the zoomed out see the whole
// globe and I can see where I am on the plane. How much storage? Just from far away not zoomed in".
// An app cannot download Apple's maps: MapKit offers no offline download to third-party apps, and
// in airplane mode over an ocean it draws an empty grid. So the globe is drawn here, from the
// world's coastlines shipped in the bundle (WorldLand.bin, 68 KB packed; Scripts/build_world_land.py,
// from Natural Earth, public domain). It needs no network, which is the point in the air.
//
//   WorldLand          the coastlines, read once
//   FlightGlobeScene   what one drawing shows: where the middle is, the route, the sun
//   FlightGlobe        the drawing (an orthographic view: the Earth as seen from far above the plane)
//
// North is up, as on a map. The night side is shaded from where the sun really is, so the line a
// passenger is flying toward (sunset, Maghrib) or away from can be seen coming.

/// The world's land, as outlines on the unit sphere.
enum WorldLand {
    struct Ring {
        /// A sea inside the land around it (the Caspian): filled as a gap.
        let isHole: Bool
        let points: [SIMD3<Float>]
    }

    /// Read on first use (a few milliseconds), and kept: about 17,000 points.
    static let rings: [Ring] = load()

    /// The unit vector of a place: x toward 0 N 0 E, y toward 0 N 90 E, z toward the north pole.
    static func unit(latitude: Double, longitude: Double) -> SIMD3<Float> {
        let lat = latitude * .pi / 180, lon = longitude * .pi / 180
        return SIMD3(Float(cos(lat) * cos(lon)), Float(cos(lat) * sin(lon)), Float(sin(lat)))
    }

    static func unit(_ point: FlightCoordinate) -> SIMD3<Float> {
        unit(latitude: point.latitude, longitude: point.longitude)
    }

    /// The file's layout is the builder's (Scripts/build_world_land.py): "WLND", a version, a ring
    /// count, then each ring's point count, a flag and its points in hundredths of a degree.
    private static func load() -> [Ring] {
        guard let url = ShippedFile.url("WorldLand", "bin", subdirectories: ["Data/Islam", "Islam", nil]),
              let data = ShippedFile.data(at: url) else { return [] }
        return parse([UInt8](data))
    }

    static func parse(_ bytes: [UInt8]) -> [Ring] {
        decode(bytes).map { ring in
            Ring(isHole: ring.isHole, points: ring.points.map { unit(latitude: Double($0.y), longitude: Double($0.x)) })
        }
    }

    /// One outline as the file holds it: longitude and latitude in degrees (x and y).
    struct DegreeRing {
        let isHole: Bool
        let points: [SIMD2<Float>]
    }

    /// The outlines in degrees, read afresh: the Earth viewer paints its map from them once per
    /// opening (`EarthTexture`). A unit vector loses the longitude of a point on a pole, and
    /// Antarctica's outline closes along the south pole, so the map is painted from these.
    static func degreeRings() -> [DegreeRing] {
        guard let url = ShippedFile.url("WorldLand", "bin", subdirectories: ["Data/Islam", "Islam", nil]),
              let data = ShippedFile.data(at: url) else { return [] }
        return decode([UInt8](data))
    }

    private static func decode(_ bytes: [UInt8]) -> [DegreeRing] {
        guard bytes.count >= 8, Array(bytes[0..<4]) == Array("WLND".utf8) else { return [] }
        func u16(_ offset: Int) -> Int { Int(bytes[offset]) | Int(bytes[offset + 1]) << 8 }
        func i16(_ offset: Int) -> Int {
            let value = u16(offset)
            return value >= 0x8000 ? value - 0x10000 : value
        }
        guard u16(4) == 1 else { return [] }
        let count = u16(6)
        var rings: [DegreeRing] = []
        rings.reserveCapacity(count)
        var offset = 8
        for _ in 0..<count {
            guard offset + 4 <= bytes.count else { break }
            let points = u16(offset)
            let isHole = bytes[offset + 2] & 1 == 1
            offset += 4
            guard offset + points * 4 <= bytes.count else { break }
            var ring: [SIMD2<Float>] = []
            ring.reserveCapacity(points)
            for index in 0..<points {
                let at = offset + index * 4
                ring.append(SIMD2(Float(i16(at)) / 100, Float(i16(at + 2)) / 100))
            }
            offset += points * 4
            if ring.count >= 3 { rings.append(DegreeRing(isHole: isHole, points: ring)) }
        }
        return rings
    }
}

/// What one drawing of the globe shows.
struct FlightGlobeScene: Equatable {
    /// The middle of the view: where the aircraft is.
    var center: FlightCoordinate
    /// The way the aircraft is heading, degrees from true north; nil draws no aircraft.
    var course: Double?
    /// The two ends of the route, where they are known, and the letters printed beside them.
    var origin: FlightCoordinate?
    var originLabel: String?
    var destination: FlightCoordinate?
    var destinationLabel: String?
    /// The route already flown and the route ahead, as points along each.
    var flown: [FlightCoordinate] = []
    var ahead: [FlightCoordinate] = []
    /// Where the sun is straight overhead.
    var sun: FlightCoordinate
    /// Home, when it is somewhere else (At a Glance's Earth, `EarthGlobe.home`): a house in a white
    /// ring, named.
    var home: FlightCoordinate? = nil
    var homeLabel: String? = nil
    /// A flight's globe full screen (`FlightGlobeViewer`): Makkah, and the shortest way to it from the
    /// plane, whose first step is the Qiblah.
    var makkah: FlightCoordinate? = nil
    var makkahLabel: String? = nil
    var qibla: [FlightCoordinate] = []

    /// How far ahead the course is drawn for a flight with nowhere to land: far enough to show past
    /// the aircraft's own symbol which way it is heading, not the six hours the times are worked out for.
    private static let courseShown: TimeInterval = 2 * 60 * 60

    /// A flight as it stands at `now`, turned to the aircraft: the way it came drawn solid, the way
    /// ahead dotted. `detailed` names the two ends and adds Makkah, where there is room for them.
    static func flight(_ timeline: FlightTimeline, reading: FlightReading, at now: Date, detailed: Bool = false) -> FlightGlobeScene {
        let plan = timeline.plan
        let path = plan.path
        func route(from start: Date, to end: Date) -> [FlightCoordinate] {
            let span = end.timeIntervalSince(start)
            guard span > 0 else { return [] }
            return (0...40).compactMap { path.state(at: start.addingTimeInterval(span * Double($0) / 40))?.coordinate }
        }
        let aheadUntil = plan.hasDestination ? timeline.landing
                                             : min(timeline.landing, now.addingTimeInterval(courseShown))
        var scene = FlightGlobeScene(
            center: reading.coordinate, course: reading.course ?? 0,
            origin: plan.origin?.coordinate, destination: plan.destination?.coordinate,
            flown: route(from: timeline.takeoff, to: now), ahead: route(from: now, to: aheadUntil),
            sun: subsolarPoint(at: now))
        guard detailed else {
            scene.course = reading.course
            return scene
        }
        func letters(_ place: FlightPlace?) -> String? {
            place.map { $0.isAirport ? $0.code : $0.spokenCity.cityDisplay }
        }
        scene.originLabel = letters(plan.origin)
        scene.destinationLabel = letters(plan.destination)
        let kaaba = FlightGeometry.kaaba
        scene.qibla = (0...48).map { FlightGeometry.interpolate(from: reading.coordinate, to: kaaba, fraction: Double($0) / 48) }
        // A flight landing in Jeddah ends on the mark itself.
        if plan.destination.map({ FlightGeometry.distance(from: $0.coordinate, to: kaaba) > 200_000 }) ?? true {
            scene.makkah = kaaba
            scene.makkahLabel = String(localized: "Makkah")
        }
        return scene
    }

    /// The point on the Earth the sun is over at an instant.
    static func subsolarPoint(at date: Date) -> FlightCoordinate {
        let solar = SolarPosition(date: date)
        var longitude = -solar.greenwichHourAngle
        if longitude < -180 { longitude += 360 }
        return FlightCoordinate(latitude: solar.declination, longitude: longitude)
    }
}

/// The view a scene is seen from: the Earth from far above `center`, north up. A point's `x` and
/// `y` are in Earth radii from the middle of the disc (y up), and `depth` is positive on the half
/// of the Earth that faces the viewer.
struct FlightGlobeView {
    let toward: SIMD3<Float>
    let east: SIMD3<Float>
    let north: SIMD3<Float>

    init(center: FlightCoordinate) {
        let lat = center.latitude * .pi / 180, lon = center.longitude * .pi / 180
        toward = WorldLand.unit(center)
        east = SIMD3(Float(-sin(lon)), Float(cos(lon)), 0)
        north = SIMD3(Float(-sin(lat) * cos(lon)), Float(-sin(lat) * sin(lon)), Float(cos(lat)))
    }

    func project(_ point: SIMD3<Float>) -> (x: CGFloat, y: CGFloat, depth: Float) {
        (CGFloat((point * east).sum()), CGFloat((point * north).sum()), (point * toward).sum())
    }

    /// An outline as a closed path on a disc of `radius` around `middle`, or nil when all of it is
    /// on the far side. A stretch that goes over the edge of the Earth runs along the edge until
    /// the outline comes back, so the land that shows is filled and nothing leaks across the disc.
    func outline(_ ring: [SIMD3<Float>], middle: CGPoint, radius: CGFloat) -> Path? {
        var points: [CGPoint] = []
        points.reserveCapacity(ring.count + 8)
        var anyFacing = false
        var previous = ring[ring.count - 1]
        var previousDepth = (previous * toward).sum()
        for point in ring {
            let projected = project(point)
            if (projected.depth >= 0) != (previousDepth >= 0) {
                // Where this step crosses the edge of the Earth.
                let t = previousDepth / (previousDepth - projected.depth)
                let crossing = project(previous + (point - previous) * t)
                points.append(Self.onEdge(crossing.x, crossing.y, middle: middle, radius: radius))
            }
            if projected.depth >= 0 {
                anyFacing = true
                points.append(CGPoint(x: middle.x + projected.x * radius, y: middle.y - projected.y * radius))
            } else {
                points.append(Self.onEdge(projected.x, projected.y, middle: middle, radius: radius))
            }
            previous = point
            previousDepth = projected.depth
        }
        guard anyFacing, points.count >= 3 else { return nil }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    private static func onEdge(_ x: CGFloat, _ y: CGFloat, middle: CGPoint, radius: CGFloat) -> CGPoint {
        let length = max((x * x + y * y).squareRoot(), 0.000_001)
        return CGPoint(x: middle.x + x / length * radius, y: middle.y - y / length * radius)
    }

    /// A line across the Earth (a route, a parallel), only where it faces the viewer.
    func line(_ coordinates: [SIMD3<Float>], middle: CGPoint, radius: CGFloat) -> Path {
        var path = Path()
        var drawing = false
        for point in coordinates {
            let projected = project(point)
            guard projected.depth >= 0 else {
                drawing = false
                continue
            }
            let at = CGPoint(x: middle.x + projected.x * radius, y: middle.y - projected.y * radius)
            if drawing { path.addLine(to: at) } else { path.move(to: at) }
            drawing = true
        }
        return path
    }

    /// Where a place is on the disc, or nil on the far side.
    func place(_ coordinate: FlightCoordinate, middle: CGPoint, radius: CGFloat) -> CGPoint? {
        let projected = project(WorldLand.unit(coordinate))
        guard projected.depth > 0.02 else { return nil }
        return CGPoint(x: middle.x + projected.x * radius, y: middle.y - projected.y * radius)
    }

    /// The part of the disc where it is night: between the line the sun is setting or rising on
    /// and the edge of the Earth on the side away from the sun. Nil when the whole face is in day.
    func night(sun: FlightCoordinate, middle: CGPoint, radius: CGFloat) -> Path? {
        let s = WorldLand.unit(sun)
        let facing = (s * toward).sum()
        let disc = Path(ellipseIn: CGRect(x: middle.x - radius, y: middle.y - radius, width: radius * 2, height: radius * 2))
        if facing > 0.9995 { return nil }
        if facing < -0.9995 { return disc }
        // The line's point nearest the viewer, and the direction along the line from there.
        var u = toward - s * facing
        u /= (u * u).sum().squareRoot()
        let v = SIMD3<Float>(s.y * u.z - s.z * u.y, s.z * u.x - s.x * u.z, s.x * u.y - s.y * u.x)
        var points: [CGPoint] = []
        let steps = 48
        for step in 0...steps {
            let t = -Float.pi / 2 + Float.pi * Float(step) / Float(steps)
            let projected = project(u * cos(t) + v * sin(t))
            points.append(CGPoint(x: middle.x + projected.x * radius, y: middle.y - projected.y * radius))
        }
        // Back along the edge of the Earth, round the side away from the sun.
        let end = project(v)
        let away = project(s * -1)
        let from = atan2(end.y, end.x)
        let cross = end.x * away.y - end.y * away.x
        let turn: CGFloat = cross >= 0 ? 1 : -1
        for step in 1..<steps {
            let angle = from + turn * .pi * CGFloat(step) / CGFloat(steps)
            points.append(CGPoint(x: middle.x + cos(angle) * radius, y: middle.y - sin(angle) * radius))
        }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }
}

/// The globe. A square view: give it a frame. Equatable, so a host that redraws for another
/// reason (a countdown beside it) does not project seventeen thousand points again.
struct FlightGlobe: View, Equatable {
    let scene: FlightGlobeScene
    /// How many times the frame's disc the Earth is drawn: past 1 it overflows the frame, which
    /// clips it. The same coastlines at every zoom (Abu, 2026-12-13: "let me zoom in just don't
    /// increase the detail"), so a close look shows the outline's corners.
    var zoom: CGFloat = 1
    /// Draws the route's start as a place you are (a tinted dot in a white ring, the Maps way)
    /// rather than an airport: At a Glance's Earth (`EarthGlobe`).
    var hereTint: Color? = nil
    /// Where the Earth sits at zoom 1, in the view's own points; nil fills the frame. The full-screen
    /// viewer draws over the whole screen and keeps the Earth in the space its panels leave, so a
    /// zoomed-in Earth runs on under them instead of stopping at a hard edge.
    var disc: CGRect? = nil

    private static let ocean = Gradient(colors: [
        Color(red: 0.20, green: 0.47, blue: 0.78),
        Color(red: 0.07, green: 0.22, blue: 0.50),
        Color(red: 0.03, green: 0.10, blue: 0.28),
    ])
    private static let land = Color(red: 0.56, green: 0.82, blue: 0.62)
    private static let landEdge = Color(red: 0.80, green: 0.95, blue: 0.82)

    var body: some View {
        if let disc {
            GeometryReader { frame in
                globe(offset: CGSize(width: disc.midX - frame.size.width / 2, height: disc.midY - frame.size.height / 2))
            }
        } else {
            globe(offset: .zero)
        }
    }

    private func globe(offset: CGSize) -> some View {
        ZStack {
            Canvas(rendersAsynchronously: false) { context, size in
                draw(in: &context, size: size)
            }
            if let course = scene.course {
                // The symbol points east as drawn, so north is a quarter turn back.
                Image(systemName: "airplane")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(.white)
                    .rotationEffect(.degrees(course - 90))
                    .shadow(color: .black.opacity(0.55), radius: 3, y: 1)
                    // In the middle of the Earth, wherever in the view the Earth sits.
                    .offset(x: offset.width, y: offset.height)
            }
        }
        // A map never mirrors: east stays on the right in a right-to-left language.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let frame = disc ?? CGRect(origin: .zero, size: size)
        let middle = CGPoint(x: frame.midX, y: frame.midY)
        let radius = max(min(frame.width, frame.height) / 2 - 7, 10) * max(zoom, 0.1)
        let disc = Path(ellipseIn: CGRect(x: middle.x - radius, y: middle.y - radius, width: radius * 2, height: radius * 2))
        let view = FlightGlobeView(center: scene.center)

        // The air around it: a thin glow past the edge.
        let glow = Path(ellipseIn: CGRect(x: middle.x - radius - 7, y: middle.y - radius - 7,
                                          width: (radius + 7) * 2, height: (radius + 7) * 2))
        context.fill(glow, with: .radialGradient(
            Gradient(stops: [.init(color: .white.opacity(0.30), location: 0),
                             .init(color: .white.opacity(0.10), location: 0.5),
                             .init(color: .clear, location: 1)]),
            center: middle, startRadius: radius - 1, endRadius: radius + 7))

        // The sea, lit from the upper left so the disc reads as a ball.
        context.fill(disc, with: .radialGradient(
            Self.ocean, center: CGPoint(x: middle.x - radius * 0.35, y: middle.y - radius * 0.4),
            startRadius: 0, endRadius: radius * 1.55))

        var globe = context
        globe.clip(to: disc)

        // Parallels and meridians every thirty degrees, barely there.
        var grid = Path()
        for longitude in stride(from: -180.0, to: 180.0, by: 30.0) {
            let meridian = stride(from: -90.0, through: 90.0, by: 5.0).map { WorldLand.unit(latitude: $0, longitude: longitude) }
            grid.addPath(view.line(meridian, middle: middle, radius: radius))
        }
        for latitude in stride(from: -60.0, through: 60.0, by: 30.0) {
            let parallel = stride(from: -180.0, through: 180.0, by: 5.0).map { WorldLand.unit(latitude: latitude, longitude: $0) }
            grid.addPath(view.line(parallel, middle: middle, radius: radius))
        }
        globe.stroke(grid, with: .color(.white.opacity(0.09)), lineWidth: 0.5)

        // The land, with its seas cut out of it.
        var land = Path()
        for ring in WorldLand.rings {
            if let outline = view.outline(ring.points, middle: middle, radius: radius) { land.addPath(outline) }
        }
        globe.fill(land, with: .color(Self.land), style: FillStyle(eoFill: true))
        globe.stroke(land, with: .color(Self.landEdge.opacity(0.55)), lineWidth: 0.5)

        // The night, soft at its edge as dusk is.
        if let night = view.night(sun: scene.sun, middle: middle, radius: radius) {
            globe.drawLayer { layer in
                // Capped: a zoomed-in Earth would otherwise blur a layer far larger than the screen.
                layer.addFilter(.blur(radius: min(radius * 0.07, 26)))
                layer.fill(night, with: .color(Color(red: 0.01, green: 0.02, blue: 0.10).opacity(0.62)))
            }
        }

        // The ball's own shade toward its edge.
        globe.fill(disc, with: .radialGradient(
            Gradient(stops: [.init(color: .clear, location: 0.72), .init(color: .black.opacity(0.34), location: 1)]),
            center: middle, startRadius: 0, endRadius: radius))

        // The route: flown, and still to fly.
        let ahead = view.line(scene.ahead.map(WorldLand.unit), middle: middle, radius: radius)
        globe.stroke(ahead, with: .color(.white.opacity(0.9)),
                     style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [0.5, 4.5]))
        let flown = view.line(scene.flown.map(WorldLand.unit), middle: middle, radius: radius)
        globe.stroke(flown, with: .color(.white), style: StrokeStyle(lineWidth: 2, lineCap: .round))

        // Its two ends (and home, on the Earth at a Glance), named when they are clear of the
        // aircraft in the middle. Drawn last to first, so you sit on top.
        enum End { case origin, destination, home }
        let ends: [(FlightCoordinate?, String?, End)] = [(scene.home, scene.homeLabel, .home),
                                                         (scene.destination, scene.destinationLabel, .destination),
                                                         (scene.origin, scene.originLabel, .origin)]
        var marks: [CGPoint] = []
        var names: [(text: GraphicsContext.ResolvedText, width: CGFloat, at: CGPoint, below: Bool)] = []
        for (end, label, kind) in ends {
            guard let end, let at = view.place(end, middle: middle, radius: radius) else { continue }
            marks.append(at)
            let dot = Path(ellipseIn: CGRect(x: at.x - 3.5, y: at.y - 3.5, width: 7, height: 7))
            switch kind {
            case .origin:
                if let hereTint {
                    var ringed = context
                    ringed.addFilter(.shadow(color: .black.opacity(0.45), radius: 2))
                    ringed.fill(Path(ellipseIn: CGRect(x: at.x - 6, y: at.y - 6, width: 12, height: 12)), with: .color(.white))
                    context.fill(Path(ellipseIn: CGRect(x: at.x - 4.2, y: at.y - 4.2, width: 8.4, height: 8.4)), with: .color(hereTint))
                } else {
                    context.fill(dot, with: .color(.white))
                }
            case .destination:
                context.fill(dot, with: .color(Color(red: 0.03, green: 0.10, blue: 0.28)))
                context.stroke(dot, with: .color(.white), lineWidth: 1.8)
            case .home:
                var ringed = context
                ringed.addFilter(.shadow(color: .black.opacity(0.45), radius: 2))
                ringed.fill(Path(ellipseIn: CGRect(x: at.x - 7, y: at.y - 7, width: 14, height: 14)), with: .color(.white))
                var house = context.resolve(Image(systemName: "house.fill"))
                house.shading = .color(hereTint ?? Color(red: 0.03, green: 0.10, blue: 0.28))
                context.draw(house, in: CGRect(x: at.x - 4.5, y: at.y - 4.2, width: 9, height: 8))
            }
            let offset = hypot(at.x - middle.x, at.y - middle.y)
            if let label, !label.isEmpty, offset > 30 || scene.course == nil {
                // Toward the middle of the disc when the end is near its edge, so it stays inside.
                let text = context.resolve(Text(verbatim: label).font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundColor(.white))
                names.append((text, text.measure(in: size).width, at, at.y < middle.y - radius * 0.55))
            }
        }

        // You first, so of two names that meet it is the other that gives way.
        names.reverse()
        let spots = Self.nameSpots(names.map { ($0.at, $0.width, $0.below) }, marks: marks, in: size)
        var shadowed = context
        shadowed.addFilter(.shadow(color: .black.opacity(0.7), radius: 2))
        for (name, spot) in zip(names, spots) {
            if let spot { shadowed.draw(name.text, at: CGPoint(x: spot.midX, y: spot.midY), anchor: .center) }
        }
    }

    /// Where each name goes: over or under its own mark, whichever it asks for, and across the mark when
    /// another name or mark is there already ("New York, NY" was printed over "Irvine, CA" for anyone
    /// away from home on their own coast). With both taken it is left out, and its mark still says what
    /// it is; the first name always has its place. Never past the frame's sides, which cut "Makkah" to
    /// "Makkal" on a small globe.
    static func nameSpots(_ names: [(at: CGPoint, width: CGFloat, below: Bool)], marks: [CGPoint], in size: CGSize) -> [CGRect?] {
        var taken: [CGRect] = []
        return names.enumerated().map { index, name in
            let x = min(max(name.at.x, name.width / 2 + 2), max(size.width - name.width / 2 - 2, name.width / 2 + 2))
            func spot(below: Bool) -> CGRect {
                CGRect(x: x - name.width / 2, y: name.at.y + (below ? 12 : -12) - 6, width: name.width, height: 12)
            }
            let others = marks.filter { $0 != name.at }.map { CGRect(x: $0.x - 5, y: $0.y - 5, width: 10, height: 10) }
            let sides = [spot(below: name.below), spot(below: !name.below)]
            let free = sides.first { side in
                side.minY >= 0 && side.maxY <= size.height && !(taken + others).contains { $0.intersects(side) }
            }
            guard let chosen = free ?? (index == 0 ? sides[0] : nil) else { return nil }
            taken.append(chosen)
            return chosen
        }
    }
}
#endif
