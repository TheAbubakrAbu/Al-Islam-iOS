// The sky for the AR view: where the sun goes today, with a mark where it stands at each prayer, where the
// moon goes, where both are now, and the compass round the horizon.
//
// It is a shell of lines round the eye, 60 metres out, that the stage keeps centred on the camera, so it
// behaves like the real sky: walk about and nothing in it shifts. Everything is placed by azimuth and
// altitude in the north frame (ARMath.swift). What lies under the horizon is drawn too, fainter: through
// the camera it is seen through the floor, which is where the sun is at night.
//
// The moon is a ball lit from where the sun is, so its phase and the tilt of its bright edge come out as
// they are in the real sky without being worked out.
//
// The same shell draws one evening on its own for the New Crescent view (`rebuildEvening`): the sun going
// down, the young moon following it, and nothing else. There the moon is a drawn crescent and not the ball: a
// day-old edge is a hundredth of the disc, which is less than a line on the screen and dimmer than the dusk
// behind it. How it lies is worked out from where the sun is, so its tilt is the real one.
import Foundation
import SceneKit
import simd

/// A place in a scene that a label is tied to. The stage finds where it falls on the screen every frame and
/// puts the words there, so words keep one size at any distance and can be read out by VoiceOver.
struct ARMark {
    let id: String
    /// The node whose coordinates `local` is in. Weak: a rebuilt scene drops its old marks.
    weak var node: SCNNode?
    var local: simd_float3
    /// Which labels give way when two would overlap: lower stays.
    var rank: Int
    /// The way the marked thing faces, in the node's coordinates, when it is on the side of something solid:
    /// its label is put away while that side is turned from the eye. Nil for a thing seen from anywhere.
    var facing: simd_float3? = nil
    /// The cosine of how far round from `facing` the eye may stand and still see it: 0 for a flat wall.
    var facingLimit: Float = 0
}

final class ARSkyScene {
    /// A moment in the day to mark on the sun's path: a prayer, or sunrise.
    struct Stop: Equatable {
        let id: String
        let date: Date
    }

    /// The moon coming up or going down today.
    struct MoonEvent: Equatable {
        let id: String
        let date: Date
        let azimuth: Double
    }

    /// A day of the year laid beside today's: the longest, or the shortest.
    struct YearDay: Equatable {
        let id: String
        /// When the sun is highest on it.
        let noon: Date
        /// Nil where the sun stays up, or down, all that day.
        let rise: Date?
        let set: Date?
        let isLongest: Bool
    }

    let root = SCNNode()
    /// The lines of the dome, for when there is no camera behind them.
    let grid = SCNNode()
    let radius: Float

    private(set) var marks: [ARMark] = []
    private(set) var moonEvents: [MoonEvent] = []
    private(set) var sunNow = CelestialPoint(azimuth: 0, altitude: 0, distance: 0)
    private(set) var moonNow = CelestialPoint(azimuth: 0, altitude: 0, distance: 0)

    private let sunNode = SCNNode()
    private let moonNode = SCNNode()
    private let moonRing = SCNNode()
    private let moonLight = SCNNode()
    /// The evening's crescent, in place of the ball.
    private let crescent = SCNNode()
    private var latitude = 0.0, longitude = 0.0
    /// The bright stars, out once the sun is well down.
    private let stars: ARStarField
    /// Whether the stars are wanted at all. Takes hold at the next moment set.
    var showsStars = true {
        didSet { stars.isWanted = showsStars }
    }
    /// The named stars to be seen at the moment shown.
    var starsShown: Set<String> { showsStars ? stars.shown : [] }

    /// Lights that fall on the moon alone.
    static let moonCategory = 1 << 4

    init(radius: Float = 60, moonTexture: URL? = nil) {
        self.radius = radius
        stars = ARStarField(radius: radius)
        root.name = "sky"
        grid.name = "skyGrid"
        buildBodies(moonTexture: moonTexture)
        root.addChildNode(stars.root)
    }

    /// The size on the shell of something this many degrees across.
    private func span(_ degrees: Double) -> CGFloat {
        CGFloat(2 * Double(radius) * tan(ARMath.radians(degrees) / 2))
    }

    private func place(azimuth: Double, altitude: Double, out: Float = 1) -> simd_float3 {
        let d: simd_float3 = ARMath.direction(azimuth: azimuth, altitude: altitude)
        return d * radius * out
    }

    // MARK: Building

    /// Takes down what the last day or evening drew. The sun, the moon and the stars stay: they only move.
    private func clear() {
        for child in root.childNodes where child !== sunNode && child !== moonNode && child !== moonRing && child !== crown && child !== moonLight
            && child !== crescent && child !== stars.root {
            child.removeFromParentNode()
        }
        grid.childNodes.forEach { $0.removeFromParentNode() }
        marks = []
        moonEvents = []
    }

    /// Draws the day: `dayStart` is the local midnight it begins at. `yearDays` are laid beside it.
    func rebuild(dayStart: Date, latitude: Double, longitude: Double, stops: [Stop], qiblaAzimuth: Double?, yearDays: [YearDay] = []) {
        self.latitude = latitude
        self.longitude = longitude
        clear()

        buildHorizon(qiblaAzimuth: qiblaAzimuth)
        buildGrid()
        root.addChildNode(grid)
        // Under today's own path, so that near a solstice, when they all but meet, today's is the one seen.
        for day in yearDays { addYearDay(day) }

        let dayEnd = dayStart.addingTimeInterval(86_400)
        let sunPath = Celestial.path(from: dayStart, to: dayEnd, step: 300) { Celestial.sun(at: $0, latitude: latitude, longitude: longitude) }
        addPath(sunPath.map(\.point), width: span(0.5), color: Self.sunColor, name: "sunPath")
        // A bead at every hour the sun is up, to give the path its pace.
        let bead = ARDraw.glow(ARColor(1, 0.97, 0.85), core: 0.5, pixels: 64)
        for (date, point) in sunPath where point.altitude > 1 && Int(date.timeIntervalSince(dayStart).rounded()) % 3_600 == 0 {
            let node = ARDraw.billboard(bead, width: span(1.1), height: span(1.1))
            root.adding(node, at: place(azimuth: point.azimuth, altitude: point.altitude, out: 0.995))
        }

        let ring = Self.ringPicture(ARColor(1, 1, 1))
        for stop in stops {
            let point = Celestial.sun(at: stop.date, latitude: latitude, longitude: longitude)
            let node = ARDraw.billboard(ring, width: span(2.6), height: span(2.6))
            node.name = "stop.\(stop.id)"
            root.adding(node, at: place(azimuth: point.azimuth, altitude: point.altitude, out: 0.99))
            marks.append(ARMark(id: "stop.\(stop.id)", node: root, local: place(azimuth: point.azimuth, altitude: point.altitude), rank: 10))
        }

        let moonPath = Celestial.path(from: dayStart, to: dayEnd, step: 600) { Celestial.moon(at: $0, latitude: latitude, longitude: longitude) }
        addPath(moonPath.map(\.point), width: span(0.4), color: Self.moonColor, name: "moonPath")
        moonEvents = Self.crossings(moonPath)
        for event in moonEvents {
            marks.append(ARMark(id: event.id, node: root, local: place(azimuth: event.azimuth, altitude: 0), rank: 30))
        }

        marks.append(ARMark(id: "sun", node: sunNode, local: simd_float3(0, 0, 0), rank: 0))
        marks.append(ARMark(id: "moon", node: moonNode, local: simd_float3(0, 0, 0), rank: 1))
        marks.append(contentsOf: stars.marks)
    }

    /// Draws one evening: the sun's last hour and its going down, and the young moon after it, from `start`
    /// to `end`. `best` is ringed on the moon's path when there is anything to look for.
    func rebuildEvening(from start: Date, to end: Date, sunset: Date, moonset: Date, best: Date?, latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
        clear()

        buildHorizon(qiblaAzimuth: nil)
        buildGrid()
        root.addChildNode(grid)

        let sun: (Date) -> CelestialPoint = { Celestial.sun(at: $0, latitude: latitude, longitude: longitude) }
        let moon: (Date) -> CelestialPoint = { Celestial.moon(at: $0, latitude: latitude, longitude: longitude) }
        let down = sun(sunset)
        // The glow the sun leaves behind it. In the drawing alone: outside, the sky has its own.
        let glow = ARDraw.billboard(ARDraw.glow(ARColor(1, 0.55, 0.28, 0.55), core: 0.02), width: span(110), height: span(46))
        glow.renderingOrder = -50
        grid.adding(glow, at: place(azimuth: down.azimuth, altitude: 0, out: 1.02))

        // An hour of both before the evening begins, so each is seen to come down to where it goes.
        let before = start.addingTimeInterval(-3_600)
        addPath(Celestial.path(from: before, to: end, step: 180, of: sun).map(\.point), width: span(0.5), color: Self.sunColor, name: "sunPath")
        let moonPath = Celestial.path(from: before, to: end.addingTimeInterval(1_200), step: 180, of: moon)
        addPath(moonPath.map(\.point), width: span(0.32), color: Self.moonColor, name: "moonPath")

        // A bead every ten minutes from sunset to moonset: how long there is, counted out.
        let bead = ARDraw.glow(ARColor(0.93, 0.96, 1), core: 0.5, pixels: 64)
        for (_, point) in Celestial.path(from: sunset, to: max(sunset, moonset), step: 600, of: moon) where point.altitude > 0.3 {
            let node = ARDraw.billboard(bead, width: span(0.8), height: span(0.8))
            root.adding(node, at: place(azimuth: point.azimuth, altitude: point.altitude, out: 0.995))
        }
        if let best {
            let point = moon(best)
            let node = ARDraw.billboard(bead, width: span(1.9), height: span(1.9))
            root.adding(node, at: place(azimuth: point.azimuth, altitude: point.altitude, out: 0.99), named: "best")
            bestNode = node
            marks.append(ARMark(id: "best", node: root, local: place(azimuth: point.azimuth, altitude: point.altitude), rank: 10))
        }
        // The two often go down at nearly the same place: the sun's name stands under the line, the moon's over it.
        marks.append(ARMark(id: "sunset", node: root, local: place(azimuth: down.azimuth, altitude: -4.5), rank: 3))
        // Beside the place and not over it, on the side the moon is not coming from, so that it never covers the
        // lit edge.
        let gone = moon(moonset).azimuth
        let onward: Double = ARMath.turn(from: moon(moonset.addingTimeInterval(-1_200)).azimuth, to: gone) >= 0 ? 1 : -1
        marks.append(ARMark(id: "moonset", node: root, local: place(azimuth: gone + 6 * onward, altitude: 0), rank: 4))
        // Its name stands over it and not on it.
        if crown.parent == nil { root.addChildNode(crown) }
        marks.append(ARMark(id: "moon", node: crown, local: simd_float3(0, 0, 0), rank: 0))
        if crescent.parent == nil {
            let plane = SCNPlane(width: span(Self.eveningSize), height: span(Self.eveningSize))
            plane.materials = [ARDraw.flat(Self.crescentPicture() as Any)]
            crescent.geometry = plane
            crescent.name = "crescent"
            crescent.renderingOrder = 22
            root.addChildNode(crescent)
        }
        moonNode.isHidden = true
        moonRing.simdScale = simd_float3(repeating: 1.2)
    }

    /// How large the evening's moon is drawn, in degrees: the real one is half a degree.
    private static let eveningSize = 5.4
    private weak var bestNode: SCNNode?
    /// The top of the ring round the evening's moon.
    private let crown = SCNNode()

    /// Whether the moon itself is drawn, or only the circle round its place. Through the camera, on the
    /// evening itself, the drawn moon would sit exactly over the real one.
    var showsMoonBody = true {
        didSet {
            if crescent.parent == nil { moonNode.isHidden = !showsMoonBody } else { crescent.isHidden = !showsMoonBody }
        }
    }

    /// The sun's path on the longest or the shortest day: the part of it above the horizon, thinner than
    /// today's and in one colour, warm for the one and cool for the other.
    private func addYearDay(_ day: YearDay) {
        let start = day.rise ?? day.noon.addingTimeInterval(-43_200), end = day.set ?? day.noon.addingTimeInterval(43_200)
        let shade = day.isLongest ? ARColor(1, 0.72, 0.30, 0.8) : ARColor(0.55, 0.80, 1, 0.8)
        let path = Celestial.path(from: start, to: end, step: 300) { Celestial.sun(at: $0, latitude: latitude, longitude: longitude) }
            .map(\.point).filter { $0.altitude >= -0.5 }
        addPath(path.map { CelestialPoint(azimuth: $0.azimuth, altitude: max(0, $0.altitude), distance: $0.distance) },
                width: span(0.3), color: { _ in shade }, name: day.id)
        // Its name stands halfway up the morning, where no prayer's name is. A day the sun never comes up on
        // is named at noon, just over the horizon it stays under.
        let named = day.rise.map { $0.addingTimeInterval(day.noon.timeIntervalSince($0) / 2) } ?? day.noon
        let point = Celestial.sun(at: named, latitude: latitude, longitude: longitude)
        marks.append(ARMark(id: day.id, node: root, local: place(azimuth: point.azimuth, altitude: max(1, point.altitude)), rank: 15))
    }

    /// Moves the sun, the moon and the stars to where they are at `date`.
    func setMoment(_ date: Date) {
        let sun = Celestial.sun(at: date, latitude: latitude, longitude: longitude)
        let moon = Celestial.moon(at: date, latitude: latitude, longitude: longitude)
        sunNow = sun
        moonNow = moon
        stars.setMoment(julianDay: Celestial.julianDay(date), latitude: latitude, longitude: longitude, sunAltitude: sun.altitude)
        sunNode.simdPosition = place(azimuth: sun.azimuth, altitude: sun.altitude, out: 0.98)
        sunNode.opacity = sun.altitude > -0.8 ? 1 : 0.55

        let toMoon: simd_float3 = ARMath.direction(azimuth: moon.azimuth, altitude: moon.altitude)
        moonNode.simdPosition = toMoon * radius * 0.97
        moonRing.simdPosition = toMoon * radius * 0.965
        // The face we always see looks back at us (the ball's +z), its north toward the sky's pole.
        let back = -toMoon
        let pole: simd_float3 = ARMath.direction(azimuth: 0, altitude: latitude)
        var up = pole - simd_dot(pole, back) * back
        up = simd_length(up) < 1e-4 ? simd_float3(0, 1, 0) : simd_normalize(up)
        let right = simd_normalize(simd_cross(up, back))
        moonNode.simdOrientation = simd_quatf(simd_float3x3(columns: (right, up, back)))
        moonNode.opacity = moon.altitude > -0.8 ? 1 : 0.5

        // Sunlight comes from where the sun is: a light at the middle looking away from it.
        let fromSun: simd_float3 = ARMath.direction(azimuth: sun.azimuth, altitude: sun.altitude)
        moonLight.simdPosition = simd_float3(0, 0, 0)
        moonLight.simdLook(at: -fromSun * 10, up: simd_float3(0, 1, 0), localFront: simd_float3(0, 0, -1))

        guard crescent.parent != nil else { return }
        crown.simdPosition = place(azimuth: moon.azimuth, altitude: moon.altitude + 2.4)
        crescent.simdPosition = toMoon * radius * 0.968
        // The picture is lit on its right: turned until that is the side the sun is on.
        let side = fromSun - simd_dot(fromSun, toMoon) * toMoon
        if simd_length(side) > 1e-5 {
            let right = simd_normalize(side)
            crescent.simdOrientation = simd_quatf(simd_float3x3(columns: (right, simd_cross(back, right), back)))
        }
        crescent.opacity = moon.altitude > -0.8 ? 1 : 0.5
        // The bead at the best moment steps aside while the moon is on it.
        if let bestNode {
            let away = ARMath.degrees(Double(acos(min(1, max(-1, simd_dot(simd_normalize(bestNode.simdPosition), toMoon))))))
            bestNode.opacity = CGFloat(min(1, max(0, (away - 2.2) / 1.2)))
        }
    }

    private func buildBodies(moonTexture: URL?) {
        let sun = ARDraw.billboard(Self.sunPicture(), width: span(9), height: span(9))
        sun.name = "sunDisc"
        sunNode.addChildNode(sun)
        sunNode.name = "sun"
        sunNode.renderingOrder = 20
        root.addChildNode(sunNode)

        let ball = SCNSphere(radius: span(3.4) / 2)
        ball.segmentCount = 48
        let material = SCNMaterial()
        material.lightingModel = .lambert
        material.diffuse.contents = moonTexture ?? ARColor(0.82, 0.82, 0.80).platform as Any
        // The scene's ambient light reaches every node, whatever category it is in, and would fill the
        // moon's dark side in until a crescent looked full. The moon answers it with nothing; the scene's
        // other lights are kept off it by category (KaabaModel.studioLights).
        material.locksAmbientWithDiffuse = false
        material.ambient.contents = ARColor(0, 0, 0).platform
        // The side the sun does not reach is not black in the sky: it is the sky. So the dark side is let go
        // clear, and the lit side kept, which is also how the moon looks by day.
        material.shaderModifiers = [.fragment: """
            #pragma transparent
            #pragma body
            float light = dot(_output.color.rgb, vec3(0.30, 0.59, 0.11));
            float keep = clamp(light * 5.0 + 0.10, 0.0, 1.0);
            _output.color = vec4(_output.color.rgb * keep, keep);
            """]
        material.blendMode = .alpha
        material.writesToDepthBuffer = false
        ball.materials = [material]
        moonNode.geometry = ball
        moonNode.name = "moon"
        moonNode.categoryBitMask = Self.moonCategory
        moonNode.renderingOrder = 21
        root.addChildNode(moonNode)

        // A thin circle round it, so a new moon, which shows nothing, can still be found.
        let ring = ARDraw.billboard(Self.ringPicture(ARColor(0.90, 0.93, 1), thin: true), width: span(4.6), height: span(4.6))
        moonRing.addChildNode(ring)
        moonRing.renderingOrder = 19
        root.addChildNode(moonRing)

        let light = SCNLight()
        light.type = .directional
        light.intensity = 1_500
        light.categoryBitMask = Self.moonCategory
        moonLight.light = light
        root.addChildNode(moonLight)
    }

    private func buildHorizon(qiblaAzimuth: Double?) {
        // The horizon itself.
        var points: [simd_float3] = [], colors: [simd_float4] = []
        for step in 0 ... 180 {
            points.append(place(azimuth: Double(step) * 2, altitude: 0))
            colors.append(ARColor(1, 1, 1, 0.55).vector)
        }
        if let line = ARDraw.ribbon(points, colors: colors, width: Float(span(0.18)), side: ARDraw.skySide) {
            root.adding(SCNNode(geometry: line), named: "horizon")
        }
        // A tick every 15 degrees, longer at the eight winds.
        for step in 0 ..< 24 {
            let azimuth = Double(step) * 15
            let tall = step % 3 == 0 ? 2.4 : 1.1
            let tick = [place(azimuth: azimuth, altitude: 0), place(azimuth: azimuth, altitude: tall)]
            let shade = ARColor(1, 1, 1, step % 6 == 0 ? 0.9 : 0.5).vector
            if let geometry = ARDraw.ribbon(tick, colors: [shade, shade], width: Float(span(step % 6 == 0 ? 0.3 : 0.18)), side: ARDraw.skySide) {
                root.addChildNode(SCNNode(geometry: geometry))
            }
        }
        let winds = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        for (index, wind) in winds.enumerated() {
            marks.append(ARMark(id: "wind.\(wind)", node: root, local: place(azimuth: Double(index) * 45, altitude: 4.2),
                                rank: index % 2 == 0 ? 20 : 40))
        }
        // The Qiblah: a gold line standing on the horizon.
        if let qiblaAzimuth {
            let post = [place(azimuth: qiblaAzimuth, altitude: 0), place(azimuth: qiblaAzimuth, altitude: 9)]
            if let geometry = ARDraw.ribbon(post, colors: [ARColor.gold.vector, ARColor.gold.opacity(0).vector], width: Float(span(0.5)), side: ARDraw.skySide) {
                root.adding(SCNNode(geometry: geometry), named: "qiblaPost")
            }
            marks.append(ARMark(id: "qibla", node: root, local: place(azimuth: qiblaAzimuth, altitude: 10.5), rank: 5))
        }
    }

    /// The dome's own lines: circles of height at 30 and 60 degrees, and a line up from each of the eight winds.
    private func buildGrid() {
        let faint = ARColor(1, 1, 1, 0.13).vector
        for altitude in [30.0, 60.0, -30.0, -60.0] {
            var points: [simd_float3] = []
            for step in 0 ... 90 { points.append(place(azimuth: Double(step) * 4, altitude: altitude)) }
            if let geometry = ARDraw.ribbon(points, colors: Array(repeating: faint, count: points.count), width: Float(span(0.12)), side: ARDraw.skySide) {
                grid.addChildNode(SCNNode(geometry: geometry))
            }
        }
        for wind in 0 ..< 8 {
            var points: [simd_float3] = []
            for step in 0 ... 34 { points.append(place(azimuth: Double(wind) * 45, altitude: -85 + Double(step) * 5)) }
            if let geometry = ARDraw.ribbon(points, colors: Array(repeating: faint, count: points.count), width: Float(span(0.12)), side: ARDraw.skySide) {
                grid.addChildNode(SCNNode(geometry: geometry))
            }
        }
    }

    /// A body's path as a band: whole above the horizon, broken into dashes below it.
    private func addPath(_ path: [CelestialPoint], width: CGFloat, color: (Double) -> ARColor, name: String) {
        var run: [CelestialPoint] = []
        var below = 0
        func flush() {
            guard run.count >= 2 else { run = []; return }
            let points = run.map { place(azimuth: $0.azimuth, altitude: $0.altitude) }
            let colors = run.map { color($0.altitude).vector }
            if let geometry = ARDraw.ribbon(points, colors: colors, width: Float(width), side: ARDraw.skySide) {
                root.adding(SCNNode(geometry: geometry), named: name)
            }
            run = []
        }
        for point in path {
            if point.altitude >= 0 {
                below = 0
                run.append(point)
            } else {
                // Three samples drawn, two left out.
                let phase = below % 5
                below += 1
                if phase < 3 {
                    run.append(point)
                } else {
                    // The dash ends ON its last sample, so a dash that began above the horizon is closed.
                    flush()
                }
            }
        }
        flush()
    }

    // MARK: Colours and pictures

    /// The sun's path takes the colour of the light at that height: white gold high up, orange low, then the
    /// pink and violet of twilight, then the blue of night.
    static func sunColor(_ altitude: Double) -> ARColor {
        let high = ARColor(1.0, 0.93, 0.62, 0.95), low = ARColor(1.0, 0.62, 0.25, 0.95)
        let pink = ARColor(0.98, 0.47, 0.40, 0.75), violet = ARColor(0.60, 0.52, 0.90, 0.65), night = ARColor(0.42, 0.50, 0.78, 0.5)
        switch altitude {
        case 12...: return high
        case 0 ..< 12: return low.mixed(with: high, CGFloat(altitude / 12))
        case -6 ..< 0: return pink.mixed(with: low, CGFloat((altitude + 6) / 6))
        case -18 ..< -6: return violet.mixed(with: pink, CGFloat((altitude + 18) / 12))
        default: return night
        }
    }

    static func moonColor(_ altitude: Double) -> ARColor {
        altitude >= 0 ? ARColor(0.86, 0.90, 1.0, 0.62) : ARColor(0.70, 0.76, 0.92, 0.32)
    }

    /// The sun: a glow, a solid disc, and a rim that still shows against a white sky.
    private static func sunPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 256, height: 256), scale: 1) { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
            let glow = [ARColor(1, 0.86, 0.40, 0.75).cg, ARColor(1, 0.78, 0.30, 0.28).cg, ARColor(1, 0.75, 0.25, 0).cg] as CFArray
            if let gradient = CGGradient(colorsSpace: space, colors: glow, locations: [0, 0.35, 1]) {
                context.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: size.width / 2, options: [])
            }
            let disc = CGRect(x: centre.x - 30, y: centre.y - 30, width: 60, height: 60)
            context.setFillColor(ARColor(1, 0.95, 0.72).cg)
            context.fillEllipse(in: disc)
            context.setStrokeColor(ARColor(0.96, 0.60, 0.12).cg)
            context.setLineWidth(4)
            context.strokeEllipse(in: disc)
        }
    }

    /// The young moon, lit on its right: a clean edge of light with a little glow, and the rest of the disc
    /// just told apart from the sky, as the Earth's own light shows it.
    private static func crescentPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 256, height: 256), scale: 1) { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2), reach: CGFloat = 104
            let disc = CGRect(x: centre.x - reach, y: centre.y - reach, width: reach * 2, height: reach * 2)
            context.setFillColor(ARColor(0.34, 0.32, 0.42, 0.86).cg)
            context.fillEllipse(in: disc)
            // The outer edge is half the disc; the inner is half an ellipse, as a ball lit from behind its side
            // shows it.
            let inner: CGFloat = 0.74
            let lit = CGMutablePath()
            for step in 0 ... 60 {
                let t = CGFloat.pi * (CGFloat(step) / 60 - 0.5)
                let point = CGPoint(x: centre.x + reach * cos(t), y: centre.y + reach * sin(t))
                if step == 0 { lit.move(to: point) } else { lit.addLine(to: point) }
            }
            for step in 0 ... 60 {
                let t = CGFloat.pi * (0.5 - CGFloat(step) / 60)
                lit.addLine(to: CGPoint(x: centre.x + reach * inner * cos(t), y: centre.y + reach * sin(t)))
            }
            lit.closeSubpath()
            context.saveGState()
            context.setShadow(offset: .zero, blur: 18, color: ARColor(1, 0.97, 0.86, 0.9).cg)
            context.setFillColor(ARColor(1, 0.985, 0.93).cg)
            context.addPath(lit)
            context.fillPath()
            context.restoreGState()
        }
    }

    private static func ringPicture(_ color: ARColor, thin: Bool = false) -> CGImage? {
        ARDraw.image(CGSize(width: 96, height: 96), scale: 1) { context, size in
            let inset: CGFloat = thin ? 4 : 14
            if !thin {
                context.setFillColor(ARColor(0, 0, 0, 0.35).cg)
                context.fillEllipse(in: CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset))
            }
            context.setStrokeColor(color.opacity(thin ? 0.55 : 1).cg)
            context.setLineWidth(thin ? 2.5 : 9)
            context.strokeEllipse(in: CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset))
        }
    }

    /// When a path crosses the horizon, and where along it.
    static func crossings(_ path: [(date: Date, point: CelestialPoint)]) -> [MoonEvent] {
        var out: [MoonEvent] = []
        for (a, b) in zip(path, path.dropFirst()) where (a.point.altitude < 0) != (b.point.altitude < 0) {
            let t = a.point.altitude / (a.point.altitude - b.point.altitude)
            let date = a.date.addingTimeInterval(b.date.timeIntervalSince(a.date) * t)
            let azimuth = ARMath.wrapped(a.point.azimuth + ARMath.turn(from: a.point.azimuth, to: b.point.azimuth) * t)
            out.append(MoonEvent(id: b.point.altitude >= 0 ? "moonrise" : "moonset", date: date, azimuth: azimuth))
        }
        return out
    }
}

// MARK: - When there is no camera

/// What stands behind the scenes when the camera is not used: a sky in the colours of the hour, and ground.
enum ARBackdrop {
    /// A great ball seen from inside, painted with the sky above the horizon and the ground below it.
    static func make(sunAltitude: Double, radius: CGFloat = 900) -> SCNNode {
        let sphere = SCNSphere(radius: radius)
        sphere.segmentCount = 48
        let material = ARDraw.flat(picture(sunAltitude: sunAltitude) as Any, doubleSided: false)
        material.cullMode = .front
        material.writesToDepthBuffer = false
        material.readsFromDepthBuffer = false
        sphere.materials = [material]
        let node = SCNNode(geometry: sphere)
        node.name = "backdrop"
        node.renderingOrder = -100
        return node
    }

    /// Top of the picture is straight up, the middle the horizon, the bottom straight down.
    static func picture(sunAltitude h: Double) -> CGImage? {
        let (zenith, horizon, ground) = colors(sunAltitude: h)
        return ARDraw.image(CGSize(width: 8, height: 512), scale: 1, opaque: true) { context, size in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let sky = CGGradient(colorsSpace: space, colors: [zenith.cg, zenith.mixed(with: horizon, 0.45).cg, horizon.cg] as CFArray, locations: [0, 0.6, 1]),
                  let land = CGGradient(colorsSpace: space, colors: [ground.mixed(with: horizon, 0.35).cg, ground.cg, ground.mixed(with: .black, 0.5).cg] as CFArray, locations: [0, 0.12, 1])
            else { return }
            let middle = size.height / 2
            context.saveGState()
            context.clip(to: CGRect(x: 0, y: 0, width: size.width, height: middle))
            context.drawLinearGradient(sky, start: .zero, end: CGPoint(x: 0, y: middle), options: [])
            context.restoreGState()
            context.clip(to: CGRect(x: 0, y: middle, width: size.width, height: middle))
            context.drawLinearGradient(land, start: CGPoint(x: 0, y: middle), end: CGPoint(x: 0, y: size.height), options: [])
        }
    }

    /// The sky overhead, the sky at the horizon and the ground, for the sun at this height.
    static func colors(sunAltitude h: Double) -> (zenith: ARColor, horizon: ARColor, ground: ARColor) {
        let day = (ARColor(0.16, 0.42, 0.80), ARColor(0.62, 0.80, 0.95), ARColor(0.16, 0.20, 0.22))
        let golden = (ARColor(0.20, 0.36, 0.66), ARColor(0.98, 0.72, 0.45), ARColor(0.14, 0.14, 0.16))
        let dusk = (ARColor(0.10, 0.13, 0.33), ARColor(0.80, 0.42, 0.36), ARColor(0.08, 0.08, 0.11))
        let night = (ARColor(0.02, 0.03, 0.09), ARColor(0.07, 0.10, 0.22), ARColor(0.03, 0.035, 0.05))
        func mix(_ a: (ARColor, ARColor, ARColor), _ b: (ARColor, ARColor, ARColor), _ t: Double) -> (ARColor, ARColor, ARColor) {
            (a.0.mixed(with: b.0, CGFloat(t)), a.1.mixed(with: b.1, CGFloat(t)), a.2.mixed(with: b.2, CGFloat(t)))
        }
        switch h {
        case 14...: return day
        case 2 ..< 14: return mix(golden, day, (h - 2) / 12)
        case -5 ..< 2: return mix(dusk, golden, (h + 5) / 7)
        case -16 ..< -5: return mix(night, dusk, (h + 16) / 11)
        default: return night
        }
    }
}
