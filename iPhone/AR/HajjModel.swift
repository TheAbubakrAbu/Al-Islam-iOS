// The places of the Hajj, from Makkah to Arafah, as a relief map to stand on a table: the real ground, with
// al-Masjid al-Haram, the tents of Mina, the Jamarat bridge, Muzdalifah and the plain of Arafah on it, and the
// way between them as five ribbons of gold. No file is loaded: the ground comes packed in HajjTerrain.swift and
// everything on it is built here.
//
// One unit is 500 metres, +x is east and +z is south. The heights are the survey's own, drawn twice as tall as
// life, as relief maps are: at their true height these mountains would be a wrinkle on a map this wide.
//
// Where things are is real: the borders of Mina and Arafah, the mosques and the bridge stand on their true
// places. How big they are is not. A mosque at its true size is a speck here, so al-Masjid al-Haram, the Kaaba
// in it, the bridge, the small mosques, the tents and Jabal ar-Rahmah are all drawn larger than life, and the
// ground under the buildings is levelled to carry them.
//
// Made up: which block of the city, which tent, camp and tree stands where. They show the kind of place it is.
//
// The way follows the valley floors and not any one road. Going out it keeps to one side of the valley and
// coming back to the other, so the two never lie on top of each other or cross.
//
// Left out: roads, railways, the towers round al-Masjid al-Haram, and the city past Mina. Muzdalifah has no
// border here because its border is not in the data: a pale wash says where it is and no more. Nothing is
// written on the map, the band of the Kaaba is plain gold, and there are no people on it.
import Foundation
import SceneKit
import CoreGraphics
import simd

enum HajjModel {
    /// One unit of the node `make()` gives back is this many metres.
    static let metresPerUnit: Float = 500
    /// How many times taller than life the ground is drawn.
    private static let tallness: Float = 2
    /// The survey's lowest ground, in metres above the sea, and how high over the table it is drawn.
    private static let lowest: Float = 208
    private static let slabTop: Float = 0.95
    /// The dark frame the slab of ground sits in: how high it stands and how far out it reaches.
    private static let frameTop: Float = 0.5, frameOut: Float = 0.5

    // MARK: Where things are

    private static let kaaba = simd_float2(-16.334, -8.311)
    private static let minaMiddle = simd_float2(-3.01, -6.09)
    private static let muzdalifah = simd_float2(2.09, -0.29)
    private static let mashar = simd_float2(1.555, -0.266)
    private static let namirah = simd_float2(12.72, 7.09)
    private static let khayf = simd_float2(-5.597, -6.667)
    private static let rahmah = simd_float2(16.40, 6.69)
    /// The three jamarat, from the one nearest Mina to the one nearest Makkah.
    private static let jamarat = [simd_float2(-6.390, -7.732), simd_float2(-6.634, -7.916), simd_float2(-7.061, -8.118)]

    private static let minaOutline = outline([
        -1.36, -3.19, -0.91, -3.56, -0.61, -4.0, -0.5, -4.25, -0.48, -4.64, 0.39, -4.87, -0.18, -7.54, -0.08, -9.34, -0.81, -9.91, -1.45, -10.24,
        -3.21, -9.29, -2.74, -7.63, -3.14, -7.45, -2.98, -7.11, -3.1, -7.02, -3.61, -7.38, -3.87, -8.01, -4.85, -8.28, -4.98, -8.0, -5.71, -8.26,
        -5.93, -8.88, -6.68, -9.42, -6.9, -9.14, -7.35, -9.41, -8.07, -8.3, -6.4, -7.13, -6.15, -6.8, -5.32, -6.11, -5.16, -6.04, -4.67, -6.15,
        -4.42, -6.03, -3.99, -5.36, -3.56, -4.92, -2.08, -3.97,
    ])
    private static let arafahOutline = outline([
        15.01, 3.41, 16.11, 1.96, 16.93, 1.26, 17.89, 1.93, 17.75, 3.89, 17.59, 4.44, 17.24, 4.36, 17.06, 4.52, 17.03, 5.01, 17.25, 5.31, 18.22, 5.99,
        18.69, 6.71, 19.06, 8.36, 19.09, 8.99, 18.93, 9.55, 18.6, 10.13, 17.86, 10.69, 16.29, 10.99, 15.78, 10.92, 14.77, 11.22, 14.22, 11.22,
        13.54, 11.48, 12.77, 11.04, 10.61, 8.71, 11.6, 7.73, 12.29, 7.24, 13.07, 6.84, 14.2, 5.73,
    ])

    private static func outline(_ numbers: [Float]) -> [simd_float2] {
        stride(from: 0, to: numbers.count, by: 2).map { simd_float2(numbers[$0], numbers[$0 + 1]) }
    }

    // MARK: Names and views

    static let parts: [SitePart] = [
        part("makkah", kaaba, 0.75, rank: 0),
        part("arafah", simd_float2(15.1, 7.6), 0.35, rank: 1),
        part("mina", minaMiddle + simd_float2(1.1, -0.5), 0.35, rank: 2),
        part("muzdalifah", muzdalifah + simd_float2(0.45, -0.20), 0.25, rank: 3),
        part("jamarat", jamarat[1], deckHeight + 0.35, rank: 4),
        part("jabalRahmah", rahmah, hillHeight + 0.42, rank: 5),
        part("namirah", namirah, 0.55, rank: 6),
        part("mashar", mashar, 0.45, rank: 7),
        part("khayf", khayf, 0.48, rank: 8),
    ]

    private static func part(_ id: String, _ at: simd_float2, _ rise: Float, rank: Int) -> SitePart {
        SitePart(id: id, position: land.over(at, rise), rank: rank)
    }

    /// The way, leg by leg, in the order it is walked: a node named "leg." and one of these for each.
    static let legs = ["toMina", "toArafah", "toMuzdalifah", "toJamarat", "toMakkah"]

    /// Where an eye rests to see the whole of it: from the west and a little north, looking along the way, with
    /// Makkah near at hand and Arafah at the far end. High enough that the mountains do not hide the valleys.
    static let restTarget = simd_float3(-3, 1, 1.5)
    static let restDistance: Float = 62
    static let restAzimuth: Float = 264
    static let restAltitude: Float = 52
    /// How far to either side of the middle the frame's near corners reach as seen from there, counting that
    /// they are nearer the eye than the middle is.
    static let restHalfWidth: Float = 18.6
    /// The farthest the frame's shadow reaches from the middle.
    static let radius: Float = 27.4

    /// The map standing on y = 0, its middle at the origin.
    static func make() -> SCNNode {
        let root = SCNNode()
        root.name = "hajj"

        // Everything of one surface is one mesh, so the whole map is seven things to draw, and the way five more.
        let kit = Kit()
        slab(kit)
        footShadow(kit)
        alHaram(kit)
        bridge(kit)
        smallMosques(kit)
        jabalRahmah(kit)
        borders(kit)
        let ways = self.ways()
        for way in ways { kit.taken.line(way.points, clear: 0.24) }
        city(kit)
        tents(kit)
        plain(kit)

        root.adding(ground(kit), named: "ground")
        let shadow = kit.shadow.node(shadowSurface())
        shadow.renderingOrder = -10
        root.adding(shadow, named: "shadow")
        root.adding(kit.earth.node(earthSurface()), named: "earth")
        root.adding(kit.wood.node(ARDraw.lit(ARColor.white.platform, roughness: 0.42)), named: "frame")
        root.adding(kit.gold.node(ARDraw.lit(ARColor(0.90, 0.68, 0.30).platform, roughness: 0.3, metalness: 1)), named: "gold")
        root.adding(kit.wall.node(wallSurface()), named: "walls")
        root.adding(kit.paint.node(ARDraw.lit(ARColor.white.platform, roughness: 0.8)), named: "paint")

        let out = waySurface(ARColor(0.86, 0.59, 0.17)), back = waySurface(ARColor(0.60, 0.40, 0.165))
        // The ends first, so that the arrowheads along the way can keep clear of them and of each other.
        var marks = ways.flatMap { [$0.points[0], $0.points[$0.points.count - 1]] }
        for way in ways {
            root.adding(ribbon(way, clearOf: &marks).node(way.isOut ? out : back), named: "leg." + way.id)
        }
        return root
    }

    /// Lights the named legs of the way and lets the others go faint; nil lights all of them evenly. The app
    /// draws copies of the map that share its meshes and surfaces, so only the nodes themselves are touched.
    static func light(_ legs: Set<String>?, in root: SCNNode) {
        for id in Self.legs {
            root.childNode(withName: "leg." + id, recursively: true)?.opacity = legs?.contains(id) ?? true ? 1 : 0.22
        }
    }

    /// The meshes, one for each surface, and what the buildings leave behind for the rest of the map to know.
    private final class Kit {
        /// The cut sides of the slab, its frame, and all that is metal.
        let earth = Mesh(), wood = Mesh(), gold = Mesh()
        /// Walls with a row of arches on them.
        let wall = Mesh()
        /// Plain colours with no picture: roofs, tents, houses, trees, minarets.
        let paint = Mesh()
        /// The soft shadow of the frame on whatever it stands on.
        let shadow = Mesh()
        /// Rocks that belong to the ground and are drawn with it.
        let rock = Mesh()
        /// What stands on the ground, seen from above, and how high: each darkens the ground at its foot.
        var shades: [(outline: [simd_float2], height: Float)] = []
        /// Ground that something already stands on.
        var taken = Taken()
    }
}

// MARK: - The ground

extension HajjModel {
    private static let land = Land()
    private static let pads: [(at: simd_float2, flat: Float, rim: Float)] = [
        (haramMiddle, 1.75, 2.5), (bridgeMiddle, 0.62, 1.1), (namirah, 0.5, 0.9), (khayf, 0.3, 0.55), (mashar, 0.25, 0.5),
    ]

    /// The ground as it is drawn: the survey's heights in the map's units, its flat floors smoothed.
    private struct Land {
        let columns = HajjTerrain.columns, rows = HajjTerrain.rows
        let width = HajjTerrain.width, depth = HajjTerrain.depth
        let step: simd_float2
        private(set) var y: [Float]

        init() {
            step = simd_float2(width / Float(columns - 1), depth / Float(rows - 1))
            let survey = HajjTerrain.heights
            // Heights that would not unpack leave a flat map, not a crash.
            y = survey.count == columns * rows
                ? survey.map { slabTop + ($0 - lowest) * tallness / metresPerUnit }
                : [Float](repeating: slabTop + 0.4, count: columns * rows)
            // The radar saw roofs and its own noise on the valley floors. Sand is smooth, so where the ground
            // is nearly level it is smoothed, and the mountains are left as sharp as the survey has them.
            let soft = blurred(y, 2), steep = slopes(blurred(y, 1))
            for i in y.indices { y[i] = soft[i] + (y[i] - soft[i]) * smooth(0.09, 0.26, steep[i]) }
            for pad in pads { level(pad) }
        }

        /// Cuts a round terrace for a building drawn larger than life: level within `flat` of its middle, and
        /// back to the ground's own height at `rim`.
        private mutating func level(_ pad: (at: simd_float2, flat: Float, rim: Float)) {
            let floor = height(pad.at)
            for i in y.indices {
                let away = simd_length(point(i % columns, i / columns) - pad.at)
                if away < pad.rim { y[i] = floor + (y[i] - floor) * smooth(pad.flat, pad.rim, away) }
            }
        }

        func point(_ column: Int, _ row: Int) -> simd_float2 {
            simd_float2(Float(column) * step.x - width / 2, Float(row) * step.y - depth / 2)
        }

        /// How high the ground is at a place: on the very triangles it is drawn with, so that what is laid on
        /// it neither sinks in nor floats.
        func height(_ p: simd_float2) -> Float {
            let u = max(0, min(Float(columns - 1) - 0.001, (p.x + width / 2) / step.x))
            let v = max(0, min(Float(rows - 1) - 0.001, (p.y + depth / 2) / step.y))
            let c = Int(u), r = Int(v), i = r * columns + c
            let a = u - Float(c), b = v - Float(r)
            let y00 = y[i], y11 = y[i + columns + 1]
            if a > b {
                let y10 = y[i + 1]
                return y00 + a * (y10 - y00) + b * (y11 - y10)
            }
            let y01 = y[i + columns]
            return y00 + b * (y01 - y00) + a * (y11 - y01)
        }

        func over(_ p: simd_float2, _ rise: Float) -> simd_float3 { simd_float3(p.x, height(p) + rise, p.y) }

        /// How steep the ground is at each point: its rise over its run.
        func slopes(_ y: [Float]) -> [Float] {
            var out = [Float](repeating: 0, count: y.count)
            for r in 0 ..< rows {
                for c in 0 ..< columns {
                    let e = min(columns - 1, c + 1), w = max(0, c - 1), s = min(rows - 1, r + 1), n = max(0, r - 1)
                    let dx = (y[r * columns + e] - y[r * columns + w]) / (Float(e - w) * step.x)
                    let dz = (y[s * columns + c] - y[n * columns + c]) / (Float(s - n) * step.y)
                    out[r * columns + c] = (dx * dx + dz * dz).squareRoot()
                }
            }
            return out
        }

        /// The heights averaged over a square of points `reach` to each side, twice, which is close to a soft blur.
        func blurred(_ values: [Float], _ reach: Int) -> [Float] {
            var from = values, to = values
            let size = Float(reach * 2 + 1)
            for _ in 0 ..< 2 {
                for r in 0 ..< rows {
                    let row = r * columns
                    var sum: Float = 0
                    for k in -reach ... reach { sum += from[row + max(0, min(columns - 1, k))] }
                    for c in 0 ..< columns {
                        to[row + c] = sum / size
                        sum += from[row + min(columns - 1, c + reach + 1)] - from[row + max(0, c - reach)]
                    }
                }
                for c in 0 ..< columns {
                    var sum: Float = 0
                    for k in -reach ... reach { sum += to[max(0, min(rows - 1, k)) * columns + c] }
                    for r in 0 ..< rows {
                        from[r * columns + c] = sum / size
                        sum += to[min(rows - 1, r + reach + 1) * columns + c] - to[max(0, r - reach) * columns + c]
                    }
                }
            }
            return from
        }
    }

    private static func smooth(_ a: Float, _ b: Float, _ v: Float) -> Float {
        let t = max(0, min(1, (v - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    /// The whole ground as one smooth mesh, coloured point by point: sand on the floors, brown and then grey
    /// granite as it steepens, paler along the ridges and darker down the gullies.
    private static func ground(_ kit: Kit) -> SCNNode {
        let land = land, columns = land.columns, rows = land.rows
        let steep = land.slopes(land.y)
        let near = land.blurred(land.y, 2), wide = land.blurred(land.y, 9)
        let mesh = kit.rock, first = UInt32(mesh.count)
        let shadow = shadows()
        let dry = streams()
        let washed = colour(0.845, 0.79, 0.675), valley = simd_normalize(simd_float2(0.80, 0.60))
        let sand = colour(0.735, 0.63, 0.485), gravel = colour(0.65, 0.535, 0.40)
        let brown = colour(0.525, 0.415, 0.32), grey = colour(0.46, 0.425, 0.395), ridge = colour(0.69, 0.60, 0.495), bed = colour(0.815, 0.735, 0.60)
        for r in 0 ..< rows {
            for c in 0 ..< columns {
                let i = r * columns + c
                let e = min(columns - 1, c + 1), w = max(0, c - 1), s = min(rows - 1, r + 1), n = max(0, r - 1)
                let dx = (land.y[r * columns + e] - land.y[r * columns + w]) / (Float(e - w) * land.step.x)
                let dz = (land.y[s * columns + c] - land.y[n * columns + c]) / (Float(s - n) * land.step.y)
                let p = land.point(c, r)
                let rise = steep[i], local = land.y[i] - near[i], over = land.y[i] - wide[i]
                let mottle = patches(p * 0.55) - 0.5, tone = patches(p * 0.16 + simd_float2(31, 7)) - 0.5
                var tint = mix(sand, gravel, smooth(0.10, 0.34, rise + mottle * 0.10))
                tint = mix(tint, brown, smooth(0.22, 0.58, rise + mottle * 0.16))
                tint = mix(tint, grey, smooth(0.70, 1.25, rise + tone * 0.7) * 0.8)
                // The beds of the dry streams, washed pale.
                tint = mix(tint, bed, smooth(2.6, 5.6, dry[i]) * 0.55 * (1 - smooth(0.3, 0.7, rise)))
                // Ridges are weathered pale; the foot of a slope and the bed of a gully keep the dark.
                tint = mix(tint, ridge, smooth(0.10, 0.75, over) * 0.55 + smooth(0.01, 0.09, local) * 0.30)
                // Muzdalifah: a pale wash along the valley floor with no edge to it, since where it ends is not known.
                let from = p - muzdalifah, along = simd_dot(from, valley) / 1.75, across = simd_dot(from, simd_float2(-valley.y, valley.x)) / 0.95
                let open = 1 - smooth(0.20, 0.45, rise)
                tint = mix(tint, washed, exp(-(along * along + across * across) * 0.9) * 0.85 * open)
                // Arafah: the same inside its border, strongest just within it.
                if p.x > 10.3, p.y > 1, p.y < 11.8 {
                    let inside = depthInside(arafahOutline, p)
                    if inside > 0 { tint = mix(tint, washed, (0.34 + 0.36 * exp(-inside * 1.6)) * smooth(0, 0.2, inside) * open) }
                }
                let light = shadow[i] * (1 + max(-0.42, min(0.20, local * 4.2)) + max(-0.16, min(0.06, over * 0.22)) + mottle * 0.10)
                mesh.add(simd_float3(p.x, land.y[i], p.y), simd_normalize(simd_float3(-dx, 1, -dz)), p / 2.1, tint.shaded(light), onMap(p))
            }
        }
        for r in 0 ..< UInt32(rows - 1) {
            for c in 0 ..< UInt32(columns - 1) {
                let a = first + r * UInt32(columns) + c, b = a + 1, d = a + UInt32(columns), e = d + 1
                mesh.indices.append(contentsOf: [a, e, b, a, d, e])
            }
        }
        return mesh.node(groundSurface(shadePicture(kit.shades)))
    }

    /// Where a place falls in the picture laid once over the whole map.
    private static func onMap(_ p: simd_float2) -> simd_float2 { simd_float2(p.x / land.width + 0.5, p.y / land.depth + 0.5) }

    /// How much light each point of the ground keeps when the mountains throw their shadows: from the
    /// south-east, where the light over the model stands, but lower than it, as on a map drawn by hand.
    private static func shadows() -> [Float] {
        let land = land, columns = land.columns, rows = land.rows
        var out = [Float](repeating: 1, count: columns * rows)
        let toward = simd_normalize(simd_float2(0.396, 0.425)), climb: Float = 0.62
        for r in 0 ..< rows {
            for c in 0 ..< columns {
                let i = r * columns + c
                var most: Float = 0
                for k in 1 ... 12 {
                    let far = Float(k) * 1.35
                    let x = c + Int((toward.x * far).rounded()), z = r + Int((toward.y * far).rounded())
                    guard x < columns, z < rows else { break }
                    most = max(most, land.y[z * columns + x] - land.y[i] - far * land.step.x * climb)
                }
                out[i] = 1 - 0.42 * smooth(0, 0.22, most)
            }
        }
        // Softened, so an edge of shadow is not a flight of steps.
        return land.blurred(out, 1)
    }

    /// How much ground drains through each point, as a logarithm: rain falls evenly and every point hands what it
    /// has to its lowest neighbour. Where much of it meets are the wadis, dry all year but for a few hours.
    private static func streams() -> [Float] {
        let columns = land.columns, rows = land.rows
        // On softened heights, or each hollow in the survey would swallow the stream that reaches it.
        let y = land.blurred(land.y, 2)
        var water = [Float](repeating: 1, count: y.count)
        for i in y.indices.sorted(by: { y[$0] > y[$1] }) {
            let c = i % columns, r = i / columns
            guard c > 0, c < columns - 1, r > 0, r < rows - 1 else { continue }
            var lowest = i, drop: Float = 0
            for (step, far) in [(1, Float(1)), (-1, 1), (columns, 1), (-columns, 1), (columns + 1, 1.41), (columns - 1, 1.41), (-columns + 1, 1.41), (-columns - 1, 1.41)] {
                let fall = (y[i] - y[i + step]) / far
                if fall > drop { drop = fall; lowest = i + step }
            }
            if lowest != i { water[lowest] += water[i] }
        }
        return land.blurred(water.map { log($0) }, 1)
    }

    /// How far inside an outline a place is, from its nearest edge; nothing or less when it is outside.
    private static func depthInside(_ outline: [simd_float2], _ p: simd_float2) -> Float {
        var nearest = Float.greatestFiniteMagnitude, inside = false
        var a = outline[outline.count - 1]
        for b in outline {
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
            let d = b - a, t = max(0, min(1, simd_dot(p - a, d) / max(1e-6, simd_dot(d, d))))
            nearest = min(nearest, simd_length_squared(p - a - d * t))
            a = b
        }
        return inside ? nearest.squareRoot() : -nearest.squareRoot()
    }

    /// The ground seen from above with only the shade that falls on it: a soft darkness round the foot of
    /// everything that stands there, and the shadow each throws away from the light.
    private static func shadePicture(_ shades: [(outline: [simd_float2], height: Float)]) -> CGImage? {
        let size = CGSize(width: CGFloat(land.width), height: CGFloat(land.depth))
        func path(_ outline: [simd_float2], _ shift: simd_float2) -> CGPath {
            let path = CGMutablePath()
            path.addLines(between: outline.map { CGPoint(x: CGFloat($0.x + shift.x + land.width / 2), y: CGFloat($0.y + shift.y + land.depth / 2)) })
            path.closeSubpath()
            return path
        }
        // Drawn small and stretched, which blurs it.
        let soft = ARDraw.image(size, scale: 14) { context, _ in
            context.setFillColor(ARColor(0.12, 0.07, 0.03).cg)
            context.setStrokeColor(ARColor(0.12, 0.07, 0.03).cg)
            context.setLineWidth(0.07)
            for shade in shades {
                context.addPath(path(shade.outline, simd_float2(-0.20, -0.21) * shade.height))
                context.drawPath(using: .fillStroke)
            }
        }
        return ARDraw.image(size, scale: 44, opaque: true) { context, size in
            context.setFillColor(ARColor.white.cg)
            context.fill(CGRect(origin: .zero, size: size))
            if let soft {
                context.saveGState()
                context.translateBy(x: 0, y: size.height)
                context.scaleBy(x: 1, y: -1)
                context.interpolationQuality = .medium
                context.setAlpha(0.42)
                context.draw(soft, in: CGRect(origin: .zero, size: size))
                context.restoreGState()
            }
            context.setFillColor(ARColor(0.12, 0.07, 0.03, 0.40).cg)
            for shade in shades {
                for step in [Float(0.25), 0.5] {
                    context.addPath(path(shade.outline, simd_float2(-0.49, -0.52) * shade.height * step))
                }
                context.fillPath()
            }
        }
    }

    /// Soft patches from 0 to 1, the same every time.
    private static func patches(_ p: simd_float2) -> Float {
        func corner(_ x: Int32, _ y: Int32) -> Float {
            var h = UInt32(bitPattern: x &* 374_761_393 &+ y &* 668_265_263)
            h = (h ^ (h >> 13)) &* 1_274_126_177
            return Float((h ^ (h >> 16)) & 0xFFFF) / 65_535
        }
        func one(_ p: simd_float2) -> Float {
            let f = simd_float2(p.x.rounded(.down), p.y.rounded(.down)), t = p - f
            let x = Int32(f.x), y = Int32(f.y), a = t.x * t.x * (3 - 2 * t.x), b = t.y * t.y * (3 - 2 * t.y)
            let top = corner(x, y) + (corner(x + 1, y) - corner(x, y)) * a
            let low = corner(x, y + 1) + (corner(x + 1, y + 1) - corner(x, y + 1)) * a
            return top + (low - top) * b
        }
        return one(p) * 0.6 + one(p * 2.3) * 0.28 + one(p * 5.1) * 0.12
    }

    /// The grain of the ground from close to: a small picture of broken rock that repeats, and the same rock as
    /// bumps for the light to catch.
    private static func groundSurface(_ shade: CGImage?) -> SCNMaterial {
        let material = ARDraw.lit(shade as Any, roughness: 0.95)
        material.diffuse.mappingChannel = 1
        material.diffuse.mipFilter = .linear
        material.diffuse.maxAnisotropy = 8
        let side = 256
        let bumps = rock(side)
        material.multiply.contents = picture(side) { i in
            let v = UInt8(max(0, min(255, 212 + (bumps[i] - 0.5) * 95)))
            return (v, v, v)
        }
        material.normal.contents = picture(side) { i in
            let x = i % side, y = i / side
            let dx = bumps[y * side + (x + 1) % side] - bumps[y * side + (x + side - 1) % side]
            let dy = bumps[((y + 1) % side) * side + x] - bumps[((y + side - 1) % side) * side + x]
            let n = simd_normalize(simd_float3(-dx * 2.5, dy * 2.5, 1))
            return (UInt8((n.x * 0.5 + 0.5) * 255), UInt8((n.y * 0.5 + 0.5) * 255), UInt8((n.z * 0.5 + 0.5) * 255))
        }
        for property in [material.multiply, material.normal] {
            property.wrapS = .repeat
            property.wrapT = .repeat
            property.mipFilter = .linear
            property.maxAnisotropy = 8
        }
        // Only rock is broken: on the level the grain fades to a trace, or the sand would look like paving.
        material.shaderModifiers = [.surface: """
        float3 upward = normalize((scn_frame.viewTransform * float4(0.0, 1.0, 0.0, 0.0)).xyz);
        float level = smoothstep(0.88, 0.985, dot(normalize(float3(_surface.geometryNormal)), upward));
        _surface.normal = normalize(mix(_surface.normal, _surface.geometryNormal, level * 0.88));
        _surface.multiply.rgb = mix(_surface.multiply.rgb, float3(0.86), level * 0.92);
        """]
        return material
    }

    /// Broken rock as heights from 0 to 1 on a square that meets itself at its edges.
    private static func rock(_ side: Int) -> [Float] {
        var out = [Float](repeating: 0, count: side * side)
        var dice = Dice(17)
        var share: Float = 0.5
        for cells in [5, 11, 23, 47] {
            // A slope thrown for each corner of a grid, and the ground between them that has those slopes.
            let grid = (0 ..< cells * cells).map { _ -> simd_float2 in
                let t = dice.next() * 2 * .pi
                return simd_float2(cos(t), sin(t))
            }
            let scale = Float(cells) / Float(side)
            for y in 0 ..< side {
                let v = Float(y) * scale, r = Int(v), b = v - Float(r), r1 = (r + 1) % cells, tb = b * b * (3 - 2 * b)
                for x in 0 ..< side {
                    let u = Float(x) * scale, c = Int(u), a = u - Float(c), c1 = (c + 1) % cells, ta = a * a * (3 - 2 * a)
                    let g00 = grid[r * cells + c], g10 = grid[r * cells + c1], g01 = grid[r1 * cells + c], g11 = grid[r1 * cells + c1]
                    let n00 = g00.x * a + g00.y * b, n10 = g10.x * (a - 1) + g10.y * b
                    let n01 = g01.x * a + g01.y * (b - 1), n11 = g11.x * (a - 1) + g11.y * (b - 1)
                    let top = n00 + (n10 - n00) * ta, low = n01 + (n11 - n01) * ta
                    // Folded over at the middle, which turns soft hills into sharp creases.
                    out[y * side + x] += min(1, abs(top + (low - top) * tb) * 2.1) * share
                }
            }
            share *= 0.55
        }
        let most = out.max() ?? 1
        return out.map { $0 / most }
    }

    private static func picture(_ side: Int, _ colour: (Int) -> (UInt8, UInt8, UInt8)) -> CGImage? {
        var bytes = [UInt8](repeating: 255, count: side * side * 4)
        for i in 0 ..< side * side { (bytes[i * 4], bytes[i * 4 + 1], bytes[i * 4 + 2]) = colour(i) }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let data = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: data, decode: nil,
                       shouldInterpolate: true, intent: .defaultIntent)
    }

    // MARK: The slab and its frame

    /// The cut sides of the ground, in layers of earth, and the dark frame it stands in, with a thin line of
    /// brass let into it.
    private static func slab(_ kit: Kit) {
        let land = land, c = land.columns - 1, r = land.rows - 1
        let edges: [([(Int, Int)], simd_float3)] = [
            ((0 ... c).map { ($0, r) }, simd_float3(0, 0, 1)), ((0 ... r).map { (c, $0) }, simd_float3(1, 0, 0)),
            ((0 ... c).map { ($0, 0) }, simd_float3(0, 0, -1)), ((0 ... r).map { (0, $0) }, simd_float3(-1, 0, 0)),
        ]
        let white = simd_float4(1, 1, 1, 1), crust = colour(0.735, 0.63, 0.485)
        for (edge, out) in edges {
            for i in 1 ..< edge.count {
                let p = land.point(edge[i - 1].0, edge[i - 1].1), q = land.point(edge[i].0, edge[i].1)
                let a = land.over(p, 0), b = land.over(q, 0)
                let u0 = (p.x + p.y) / 6, u1 = (q.x + q.y) / 6
                func down(_ v: simd_float3, _ y: Float) -> simd_float3 { simd_float3(v.x, y, v.z) }
                func spot(_ u: Float, _ y: Float) -> simd_float2 { simd_float2(u, 0.985 - (y - frameTop) / 3.7) }
                // A thin crust the colour of the sand, then the layers.
                let lip: Float = 0.055
                kit.earth.quad(a, b, down(b, b.y - lip), down(a, a.y - lip), out, uv: [.init(0.5, 0.998), .init(0.5, 0.998), .init(0.5, 0.998), .init(0.5, 0.998)],
                               tints: [crust, crust, crust.shaded(0.8), crust.shaded(0.8)])
                kit.earth.quad(down(a, a.y - lip), down(b, b.y - lip), down(b, frameTop), down(a, frameTop), out,
                               uv: [spot(u0, a.y - lip), spot(u1, b.y - lip), spot(u1, frameTop), spot(u0, frameTop)],
                               tints: [white.shaded(1.35), white.shaded(1.35), white.shaded(0.95), white.shaded(0.95)])
            }
        }
        let half = simd_float2(land.width / 2, land.depth / 2)
        /// A moulding run round the slab: how far out from it and how high, with mitred corners.
        func run(_ mesh: Mesh, _ profile: [(Float, Float)], _ tint: (Int) -> simd_float4) {
            for i in 1 ..< profile.count {
                let (o0, y0) = profile[i - 1], (o1, y1) = profile[i]
                let slope = simd_normalize(simd_float2(y0 - y1, o1 - o0))
                for side in 0 ..< 4 {
                    let t = Float(side) * .pi / 2, out = simd_float3(sin(t), 0, cos(t)), along = simd_float3(cos(t), 0, -sin(t))
                    let reach = side % 2 == 0 ? half.y : half.x, length = side % 2 == 0 ? half.x : half.y
                    func corner(_ o: Float, _ y: Float, _ sign: Float) -> simd_float3 { out * (reach + o) + along * (sign * (length + o)) + simd_float3(0, y, 0) }
                    let normal = simd_normalize(out * slope.x + simd_float3(0, slope.y, 0))
                    mesh.quad(corner(o0, y0, -1), corner(o0, y0, 1), corner(o1, y1, 1), corner(o1, y1, -1), normal, tints: [tint(i - 1), tint(i - 1), tint(i), tint(i)])
                }
            }
        }
        let wood = colour(0.30, 0.20, 0.135)
        run(kit.wood, [(-0.02, frameTop), (0.40, frameTop), (0.47, frameTop - 0.03), (frameOut, frameTop - 0.10), (frameOut, 0.12), (0.44, 0.05), (0.36, 0)]) { wood.shaded([0.55, 1, 1.1, 1, 0.7, 0.4, 0.2][$0]) }
        run(kit.gold, [(0.17, frameTop - 0.01), (0.175, frameTop + 0.012), (0.225, frameTop + 0.012), (0.23, frameTop - 0.01)]) { _ in simd_float4(1, 1, 1, 1) }
        let under = half + simd_float2(repeating: 0.36)
        kit.wood.quad(simd_float3(-under.x, 0, -under.y), simd_float3(under.x, 0, -under.y), simd_float3(under.x, 0, under.y), simd_float3(-under.x, 0, under.y),
                      simd_float3(0, -1, 0), tints: [wood.shaded(0.2), wood.shaded(0.2), wood.shaded(0.2), wood.shaded(0.2)])
    }

    /// The shadow the frame lies in: dark at its foot and gone a little way out, so that on a table the map
    /// rests on it and does not float.
    private static func footShadow(_ kit: Kit) {
        let half = simd_float2(land.width / 2 + 0.2, land.depth / 2 + 0.2)
        var spokes: [(at: simd_float2, out: simd_float2)] = []
        for (corner, sign) in [simd_float2(1, 1), simd_float2(1, -1), simd_float2(-1, -1), simd_float2(-1, 1)].enumerated() {
            for i in 0 ... 5 {
                let t = Float(corner) * .pi / 2 + Float(i) / 5 * .pi / 2
                spokes.append((half * sign, simd_float2(sin(t), cos(t))))
            }
        }
        // The corners are walked from the south-east round by the north, and each spoke turns the same way.
        let first = shadowSteps[0].reach, last = shadowSteps[shadowSteps.count - 1].reach
        let white = simd_float4(repeating: 1)
        for i in spokes.indices {
            let a = spokes[i], b = spokes[(i + 1) % spokes.count]
            func spot(_ s: (at: simd_float2, out: simd_float2), _ d: Float) -> simd_float3 { simd_float3(s.at.x + s.out.x * d, 0.006, s.at.y + s.out.y * d) }
            kit.shadow.quad(spot(a, first), spot(b, first), spot(b, last), spot(a, last), simd_float3(0, 1, 0),
                            uv: [simd_float2(0, 0), simd_float2(1, 0), simd_float2(1, 1), simd_float2(0, 1)], tints: [white, white, white, white])
        }
    }

    /// How dark the foot's shadow is, by how far out from the frame.
    private static let shadowSteps: [(reach: Float, dark: CGFloat)] = [(-0.3, 0.55), (0.35, 0.50), (0.6, 0.26), (0.95, 0.09), (1.4, 0)]

    /// The shadow's fade, as a picture from the frame outwards. Not as tints of its corners: once the phone had been
    /// turned SceneKit drew those without their see-through, and the map lay on a solid black slab (seen 2026-12-29).
    private static func shadowSurface() -> SCNMaterial {
        let first = shadowSteps[0].reach, whole = shadowSteps[shadowSteps.count - 1].reach - first
        let picture = ARDraw.image(CGSize(width: 4, height: 256), scale: 1) { context, size in
            let colors = shadowSteps.map { ARColor(white: 0, $0.dark).cg } as CFArray
            let places = shadowSteps.map { CGFloat(($0.reach - first) / whole) }
            guard let fade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: places) else { return }
            context.drawLinearGradient(fade, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
        let material = ARDraw.flat(picture as Any, doubleSided: false)
        material.diffuse.wrapS = .clamp
        material.diffuse.wrapT = .clamp
        return material
    }

    /// Layers of earth and stone, as a cut through the ground shows them. Its lowest line is plain white, for
    /// the crust, which brings its own colour.
    private static func earthSurface() -> SCNMaterial {
        let picture = ARDraw.image(CGSize(width: 512, height: 512), scale: 1, opaque: true) { context, size in
            let layers: [(ARColor, CGFloat)] = [
                (ARColor(0.60, 0.47, 0.34), 60), (ARColor(0.47, 0.35, 0.25), 34), (ARColor(0.56, 0.43, 0.31), 26), (ARColor(0.40, 0.29, 0.21), 44),
                (ARColor(0.50, 0.38, 0.28), 30), (ARColor(0.36, 0.265, 0.20), 52), (ARColor(0.45, 0.34, 0.255), 22), (ARColor(0.33, 0.245, 0.19), 60),
                (ARColor(0.42, 0.315, 0.24), 26), (ARColor(0.30, 0.225, 0.18), 60), (ARColor(0.385, 0.29, 0.225), 24), (ARColor(0.27, 0.205, 0.165), 80),
            ]
            var top: CGFloat = 0
            for (index, layer) in layers.enumerated() {
                context.setFillColor(layer.0.cg)
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 0, y: size.height))
                for x in stride(from: CGFloat(0), through: size.width, by: 8) {
                    // Waves that fit the picture's width a whole number of times, so it repeats without a seam.
                    let t = x / size.width * 2 * .pi, k = CGFloat(index)
                    let wave = index == 0 ? 0 : sin(t * 2 + k * 1.7) * 5 + sin(t * 5 + k * 2.9) * 2.2
                    path.addLine(to: CGPoint(x: x, y: top + wave))
                }
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.closeSubpath()
                context.addPath(path)
                context.fillPath()
                top += layer.1
            }
            var dice = Dice(5)
            for i in 0 ..< 900 {
                let x = CGFloat(dice.next()) * size.width, y = CGFloat(dice.next()) * size.height, w = CGFloat(2 + dice.next() * 12), h = CGFloat(1 + dice.next() * 2)
                context.setFillColor((i % 2 == 0 ? ARColor(1, 0.9, 0.75, 0.10) : ARColor(0.08, 0.05, 0.03, 0.14)).cg)
                context.fillEllipse(in: CGRect(x: x, y: y, width: w, height: h))
            }
            context.setFillColor(ARColor.white.cg)
            context.fill(CGRect(x: 0, y: size.height - 3, width: size.width, height: 3))
        }
        let material = ARDraw.lit(picture as Any, roughness: 0.95)
        material.diffuse.wrapS = .repeat
        material.diffuse.mipFilter = .linear
        material.diffuse.maxAnisotropy = 8
        return material
    }
}

// MARK: - Makkah

extension HajjModel {
    /// The middle of the ground levelled for al-Masjid al-Haram: a little north of the Kaaba, as the mosque is.
    private static let haramMiddle = kaaba + simd_float2(-0.12, -0.25)

    private static let marble = colour(0.755, 0.735, 0.69), roof = colour(0.68, 0.655, 0.605), dark = colour(0.17, 0.16, 0.16)
    private static let stone = colour(0.52, 0.475, 0.415)

    /// Al-Masjid al-Haram, two to four times its true size: the white court with the Kaaba in it, the ring of
    /// the mosque round the court, the long gallery from as-Safa to al-Marwah on its east, and its wings to the
    /// west and the north. The Kaaba is larger again, or it could not be found.
    private static func alHaram(_ kit: Kit) {
        let y = land.height(kaaba)
        func place(_ x: Float, _ z: Float) -> simd_float2 { kaaba + simd_float2(x, z) }
        func oval(_ x: Float, _ z: Float, _ sides: Int = 28) -> [simd_float2] {
            (0 ..< sides).map { i in
                let t = Float(i) / Float(sides) * 2 * .pi, c = cos(t), s = sin(t)
                // Between an oval and a square with its corners cut, as the ring is.
                return place(x * (c < 0 ? -1 : 1) * pow(abs(c), 0.82), z * (s < 0 ? -1 : 1) * pow(abs(s), 0.82))
            }
        }

        // The white paving round it all.
        let paving = [place(-1.62, -0.35), place(-1.62, 0.62), place(-0.95, 1.18), place(0.25, 1.28), place(1.12, 0.95), place(1.24, 0.1),
                      place(1.22, -1.2), place(0.72, -1.62), place(-0.35, -1.95), place(-1.12, -1.78), place(-1.45, -1.15)]
        kit.paint.slab(paving, y - 0.02 ... y + 0.012, side: marble.shaded(0.6), top: colour(0.665, 0.625, 0.555))
        kit.taken.fill(paving, grow: 0.06)

        // The court: rings of paving, a shade apart.
        let court = oval(0.66, 0.62)
        for i in 0 ..< 9 {
            let a = 1 - Float(i) / 9, b = 1 - Float(i + 1) / 9
            kit.paint.ring(court.map { kaaba + ($0 - kaaba) * a }, court.map { kaaba + ($0 - kaaba) * b }, y: y + 0.02, tint: marble.shaded(i % 2 == 0 ? 0.95 : 0.78))
        }

        // The ring: a low arcade round the court, the higher mosque behind it.
        let low = y + 0.12, high = y + 0.21, middle = oval(0.80, 0.755), outer = oval(1.06, 0.98)
        kit.wall.loop(court, y + 0.02 ... low, storeys: 1, bay: 0.075, inward: true, tint: marble)
        kit.paint.ring(middle, court, y: low, tint: roof.shaded(1.06))
        kit.wall.loop(middle, low ... high, storeys: 1, bay: 0.075, inward: true, tint: marble)
        kit.paint.ring(outer, middle, y: high, tint: roof)
        kit.wall.loop(outer, y ... high, storeys: 2, bay: 0.085, inward: false, tint: marble)
        kit.paint.ring(outer, outer.map { kaaba + ($0 - kaaba) * 0.975 }, y: high + 0.014, tint: marble)
        kit.shades.append((outer, 0.2))

        // From as-Safa to al-Marwah.
        let gallery = Frame(at: place(0.98, -0.32), y: y, along: simd_float2(0.10, -1))
        kit.wall.hall(gallery, x: -0.78 ... 0.82, z: -0.14 ... 0.14, height: 0.25, storeys: 2, bay: 0.085, tint: marble)
        kit.paint.roof(gallery, x: -0.78 ... 0.82, z: -0.14 ... 0.14, y: 0.25, tint: roof, rim: marble)
        kit.shades.append((gallery.outline(x: -0.78 ... 0.82, z: -0.14 ... 0.14), 0.25))

        // The wing to the west, with its three domes.
        let west = Frame(at: place(-1.14, 0.10), y: y, along: simd_float2(1, -0.10))
        kit.wall.hall(west, x: -0.40 ... 0.30, z: -0.36 ... 0.36, height: 0.21, storeys: 2, bay: 0.085, tint: marble)
        kit.paint.roof(west, x: -0.40 ... 0.30, z: -0.36 ... 0.36, y: 0.21, tint: roof, rim: marble)
        kit.shades.append((west.outline(x: -0.40 ... 0.30, z: -0.36 ... 0.36), 0.21))
        for z in [Float(-0.19), 0, 0.19] { dome(kit, west.point(-0.12, 0.21, z), 0.075) }

        // The wing to the north, spreading like a fan toward its great gate.
        let fan = [place(-0.80, -0.80), place(-0.10, -1.02), place(0.42, -1.00), place(0.50, -1.42), place(-0.28, -1.72), place(-0.98, -1.50), place(-1.18, -1.12)]
        kit.wall.loop(fan, y ... y + 0.24, storeys: 2, bay: 0.085, inward: false, tint: marble)
        kit.paint.level(fan, y: y + 0.24, tint: roof)
        let fanMiddle = fan.reduce(.zero, +) / Float(fan.count)
        kit.paint.ring(fan, fan.map { fanMiddle + ($0 - fanMiddle) * 0.965 }, y: y + 0.253, tint: marble)
        kit.shades.append((fan, 0.24))
        dome(kit, simd_float3(place(-0.42, -1.32).x, y + 0.24, place(-0.42, -1.32).y), 0.13)
        for (x, z) in [(Float(-0.78), Float(-1.24)), (-0.06, -1.36), (-0.10, -1.17), (-0.72, -1.05)] {
            dome(kit, simd_float3(place(x, z).x, y + 0.24, place(x, z).y), 0.06)
        }

        // The minarets, in pairs at its gates.
        for (x, z) in [(Float(-1.50), Float(-0.16)), (-1.44, 0.50), (0.30, 0.96), (-0.42, 0.93), (1.02, 0.52), (1.16, -1.10), (0.44, -1.48), (-0.24, -1.76), (-1.02, -1.55)] {
            minaret(kit, simd_float3(place(x, z).x, y, place(x, z).y), height: 0.68, radius: 0.028)
        }

        // The Kaaba, turned as it is: the wall with the door to the north-east. Black, with its band of plain gold.
        let house = Frame(at: kaaba, y: y + 0.02, along: simd_float2(0.866, -0.5))
        let cloth = colour(0.050, 0.048, 0.055)
        kit.paint.block(house, x: -0.152 ... 0.152, y: 0 ... 0.018, z: -0.176 ... 0.176, side: marble.shaded(0.9), top: marble)
        kit.paint.block(house, x: -0.132 ... 0.132, y: 0.018 ... 0.335, z: -0.156 ... 0.156, side: cloth, top: colour(0.30, 0.29, 0.27), foot: 0.8)
        let gold = simd_float4(1, 1, 1, 1)
        kit.gold.belt(house, x: 0.1345, z: 0.1585, y: 0.226 ... 0.258, tint: gold)
        kit.gold.block(house, x: 0.130 ... 0.136, y: 0.07 ... 0.158, z: 0.055 ... 0.105, side: gold, top: gold)
        // The low curved wall of the Hijr, before the wall that faces north-west.
        var before: simd_float3?
        for i in 0 ... 12 {
            let t = Float(i) / 12 * .pi, p = house.point(0.12 * cos(t), 0, -0.21 - 0.15 * sin(t))
            if let q = before {
                let piece = Frame(at: simd_float2((p.x + q.x) / 2, (p.z + q.z) / 2), y: house.origin.y, along: simd_float2(p.x - q.x, p.z - q.z))
                let half = simd_length(p - q) / 2 + 0.004
                kit.paint.block(piece, x: -half ... half, y: 0 ... 0.032, z: -0.011 ... 0.011, side: marble.shaded(0.92), top: marble)
            }
            before = p
        }
    }

    /// The city: low blocks in quarters, each with its streets running its own way, thick round the mosque and
    /// thinning out along the valleys, and none on a steep slope.
    private static func city(_ kit: Kit) {
        var dice = Dice(11)
        let pitch: Float = 0.112
        // The quarters' middles, a loose grid of them. A block belongs to the nearest.
        var quarters: [(at: simd_float2, along: simd_float2, thick: Float)] = []
        for row in 0 ..< 13 {
            for column in 0 ..< 13 {
                let at = simd_float2(-20.6 + (Float(column) + dice.next()) * 1.0, -13.8 + (Float(row) + dice.next()) * 1.0)
                let turn = (patches(at * 0.2 + simd_float2(3, 17)) - 0.5) * 3 + (dice.next() - 0.5) * 0.5
                let away = simd_length(at - kaaba), beyond = simd_length(at - simd_float2(-11.2, -10.7))
                let thick = exp(-away * away / 17) * 1.15 + exp(-beyond * beyond / 3.6) * 0.62
                quarters.append((at, simd_float2(cos(turn), sin(turn)), thick * (0.55 + dice.next() * 0.75)))
            }
        }
        for (number, quarter) in quarters.enumerated() where quarter.thick > 0.10 {
            let across = simd_float2(-quarter.along.y, quarter.along.x)
            for i in -7 ... 7 where (i + 14) % 5 != 0 {
                for j in -7 ... 7 where (j + 14) % 4 != 0 {
                    let chance = dice.next(), size = dice.next(), tall = dice.next(), hue = dice.next()
                    let at = quarter.at + (quarter.along * Float(i) + across * Float(j)) * pitch
                    guard chance < quarter.thick, abs(at.x) < 20.85, abs(at.y) < 13.85, at.x < -8.6, !kit.taken.has(at) else { continue }
                    let own = simd_length_squared(at - quarter.at)
                    guard !quarters.indices.contains(where: { $0 != number && simd_length_squared(at - quarters[$0].at) < own }) else { continue }
                    let e = land.height(at + simd_float2(0.07, 0)), w = land.height(at - simd_float2(0.07, 0))
                    let n = land.height(at - simd_float2(0, 0.07)), s = land.height(at + simd_float2(0, 0.07))
                    guard max(abs(e - w), abs(n - s)) / 0.14 < 0.30 else { continue }
                    let f = Frame(at: at, y: min(e, w, n, s) - 0.015, along: quarter.along)
                    let x = 0.030 + size * 0.018, z = 0.028 + tall * 0.017
                    let height = 0.045 + 0.050 * tall * tall + 0.055 * exp(-simd_length(at - kaaba) * 0.6) * size
                    let top = mix(colour(0.725, 0.64, 0.525), colour(0.64, 0.60, 0.545), hue).shaded(0.88 + size * 0.24)
                    kit.paint.block(f, x: -x ... x, y: 0 ... height, z: -z ... z, side: top.shaded(0.92), top: top, foot: 0.72)
                    kit.shades.append((f.outline(x: -x ... x, z: -z ... z), height * 0.6))
                }
            }
        }
    }
}

// MARK: - Mina, Muzdalifah and Arafah

extension HajjModel {
    /// The bridge of the Jamarat, on its own ground but about three times as wide as life, and a little longer. Its x runs from Makkah's
    /// side to Mina's, along the line of the three.
    private static let bridgeMiddle = simd_float2(-6.73, -7.93)
    private static let bridgeAlong = simd_normalize(simd_float2(0.867, 0.499))
    private static let deckHeight: Float = 0.30, deckHalf: Float = 0.66, deckSide: Float = 0.235, rampEnd: Float = 1.20

    /// How high a walker stands at a place: on the ground, or on the bridge and its ramps.
    private static func surface(_ p: simd_float2) -> Float {
        let ground = land.height(p), from = p - bridgeMiddle
        let x = abs(simd_dot(from, bridgeAlong)), z = abs(simd_dot(from, simd_float2(-bridgeAlong.y, bridgeAlong.x)))
        guard x < rampEnd, z < deckSide + 0.02 else { return ground }
        let deck = land.height(bridgeMiddle) + deckHeight * (x <= deckHalf ? 1 : (rampEnd - x) / (rampEnd - deckHalf))
        return max(ground, deck)
    }

    private static func bridge(_ kit: Kit) {
        let y = land.height(bridgeMiddle), f = Frame(at: bridgeMiddle, y: y, along: bridgeAlong)
        let pale = colour(0.69, 0.67, 0.63), floors = 4
        // Four floors open at the sides, on rows of piers, and the open deck on top.
        kit.paint.block(f, x: -deckHalf + 0.03 ... deckHalf - 0.03, y: 0 ... deckHeight - 0.02, z: -deckSide + 0.045 ... deckSide - 0.045, side: dark, top: dark, foot: 0.7)
        for i in 1 ... floors {
            let top = deckHeight * Float(i) / Float(floors)
            kit.paint.block(f, x: -deckHalf ... deckHalf, y: top - 0.026 ... top, z: -deckSide ... deckSide, side: pale, top: i == floors ? pale.shaded(0.86) : pale, foot: 0.9, under: pale.shaded(0.4))
        }
        for i in 0 ... 12 {
            let x = -deckHalf + 0.03 + Float(i) / 12 * (deckHalf * 2 - 0.06)
            for z in [-deckSide + 0.02, deckSide - 0.02] {
                kit.paint.block(f, x: x - 0.010 ... x + 0.010, y: 0 ... deckHeight - 0.02, z: z - 0.012 ... z + 0.012, side: pale.shaded(0.88), top: pale, foot: 0.7)
            }
        }
        // The ramps up to the deck from both ends, and a low wall along the whole of it.
        for end in [Float(-1), 1] {
            let a = f.point(end * deckHalf, deckHeight, -deckSide), b = f.point(end * deckHalf, deckHeight, deckSide)
            let c = f.point(end * rampEnd, 0.004, deckSide), d = f.point(end * rampEnd, 0.004, -deckSide)
            let slope = simd_normalize(f.right * (end * deckHeight) + simd_float3(0, rampEnd - deckHalf, 0)), shade = pale.shaded(0.86)
            kit.paint.quad(a, b, c, d, slope, tints: [shade, shade, shade, shade])
            for (top, foot, side) in [(b, c, f.out), (a, d, -f.out)] {
                let under = simd_float3(top.x, y - 0.03, top.z), low = simd_float3(foot.x, y - 0.03, foot.z)
                kit.paint.quad(top, foot, low, under, side, tints: [pale, pale, pale.shaded(0.6), pale.shaded(0.6)])
            }
        }
        for z in [-deckSide, deckSide - 0.016] {
            kit.paint.block(f, x: -deckHalf ... deckHalf, y: deckHeight ... deckHeight + 0.022, z: z ... z + 0.016, side: pale, top: marble)
            for end in [Float(-1), 1] {
                let a = f.point(end * deckHalf, deckHeight, z), b = f.point(end * rampEnd, 0.004, z), wide = f.out * 0.016, up = simd_float3(0, 0.022, 0)
                kit.paint.quad(a + up, b + up, b + up + wide, a + up + wide, simd_float3(0, 1, 0), tints: [marble, marble, marble, marble])
                kit.paint.quad(a, b, b + up, a + up, -f.out, tints: [pale, pale, pale, pale])
                kit.paint.quad(a + wide, b + wide, b + up + wide, a + up + wide, f.out, tints: [pale, pale, pale, pale])
            }
        }
        kit.shades.append((f.outline(x: -deckHalf ... deckHalf, z: -deckSide ... deckSide), deckHeight))
        kit.taken.fill(f.outline(x: -rampEnd ... rampEnd, z: -deckSide ... deckSide), grow: 0.09)

        // The three: each a long wall of stone standing up through an oval well in the deck.
        for at in jamarat {
            let x = simd_dot(at - bridgeMiddle, bridgeAlong)
            func oval(_ a: Float, _ b: Float) -> [simd_float2] {
                (0 ..< 18).map { i in
                    let t = Float(i) / 18 * 2 * .pi, p = f.point(x + a * cos(t), 0, -0.080 + b * sin(t))
                    return simd_float2(p.x, p.z)
                }
            }
            let deck = y + deckHeight, well = oval(0.105, 0.072), lip = oval(0.122, 0.089), wall = oval(0.062, 0.022)
            kit.paint.level(well, y: deck + 0.004, tint: dark)
            kit.paint.ring(lip, well, y: deck + 0.03, tint: marble)
            kit.paint.sides(lip, deck ... deck + 0.03, tint: marble, foot: 0.8)
            kit.paint.sides(well.reversed(), deck ... deck + 0.03, tint: marble.shaded(0.6), foot: 0.6)
            kit.paint.slab(wall, deck ... deck + 0.17, side: stone, top: stone.shaded(1.25))
        }
    }

    /// Al-Khayf in Mina, al-Mash'ar al-Haram in Muzdalifah and Namirah at the edge of Arafah, each on its own
    /// outline and somewhat larger than life.
    private static func smallMosques(_ kit: Kit) {
        func mosque(_ at: simd_float2, along: simd_float2, _ half: simd_float2, height: Float, minarets: [simd_float2], tall: Float, domes: [simd_float2]) {
            let f = Frame(at: at, y: land.height(at), along: along)
            let x = -half.x ... half.x, z = -half.y ... half.y
            kit.paint.slab(f.outline(x: -half.x - 0.06 ... half.x + 0.06, z: -half.y - 0.06 ... half.y + 0.06), f.origin.y - 0.03 ... f.origin.y + 0.012, side: marble.shaded(0.6), top: marble.shaded(0.82))
            kit.wall.hall(f, x: x, z: z, height: height, storeys: 1, bay: height * 0.62, tint: marble)
            kit.paint.roof(f, x: x, z: z, y: height, tint: roof, rim: marble)
            // Rows of raised lights on the roof, which let the day in under it.
            let across = Int((half.x * 1.35 / 0.095).rounded()), down = Int((half.y * 1.5 / 0.095).rounded())
            for i in 0 ..< across {
                for j in 0 ..< down {
                    let x = half.x * 0.14 + (Float(i) - Float(across - 1) / 2) * 0.095, z = (Float(j) - Float(down - 1) / 2) * 0.095, r: Float = 0.027
                    kit.paint.block(f, x: x - r ... x + r, y: height ... height + 0.022, z: z - r ... z + r, side: dark.shaded(3), top: marble.shaded(1.05), foot: 0.9)
                }
            }
            for spot in domes { dome(kit, f.point(spot.x * half.x, height, spot.y * half.y), height * 0.42) }
            for spot in minarets { minaret(kit, f.point(spot.x * half.x, 0, spot.y * half.y), height: tall, radius: tall * 0.044) }
            kit.shades.append((f.outline(x: x, z: z), height))
            kit.taken.fill(f.outline(x: x, z: z), grow: 0.14)
        }
        let corners = [simd_float2(-1, -1), simd_float2(1, -1), simd_float2(1, 1), simd_float2(-1, 1)]
        mosque(namirah, along: simd_float2(0.60, 0.32), simd_float2(0.42, 0.27), height: 0.13, minarets: corners + [simd_float2(-1, -0.33), simd_float2(-1, 0.33)], tall: 0.46,
               domes: [simd_float2(-0.8, -0.5), simd_float2(-0.8, 0), simd_float2(-0.8, 0.5)])
        mosque(khayf + simd_float2(0.02, -0.05), along: simd_float2(0.35, 0.18), simd_float2(0.22, 0.155), height: 0.11, minarets: corners, tall: 0.40, domes: [])
        mosque(mashar, along: simd_float2(0.17, 0.07), simd_float2(0.19, 0.13), height: 0.10, minarets: [corners[0], corners[3]], tall: 0.37, domes: [])
    }

    /// Mina's valley floor under its tents, in rows with streets between them. They keep to the floor: the
    /// border runs up over the mountains, and the tents do not.
    private static func tents(_ kit: Kit) {
        let along = simd_normalize(simd_float2(0.77, 0.64)), across = simd_float2(-along.y, along.x)
        let pitch: Float = 0.118
        for row in -45 ... 45 {
            if (row + 100) % 7 == 0 { continue }
            for column in -50 ... 50 {
                if (column + 100) % 11 == 0 { continue }
                let at = simd_float2(-3.2, -6.2) + along * (Float(column) * pitch) + across * (Float(row) * pitch)
                guard at.x > -8, at.x < 0.4, at.y > -10.2, at.y < -3.2, !kit.taken.has(at), depthInside(minaOutline, at) > 0.10 else { continue }
                let a = land.height(at + along * 0.08), b = land.height(at - along * 0.08), c = land.height(at + across * 0.08), d = land.height(at - across * 0.08)
                guard max(abs(a - b), abs(c - d)) / 0.16 < 0.20 else { continue }
                tent(kit, at, along: along, half: 0.046, wall: 0.030, peak: 0.078)
            }
        }
    }

    /// One tent: four low walls and a peak.
    private static func tent(_ kit: Kit, _ at: simd_float2, along: simd_float2, half: Float, wall: Float, peak: Float) {
        let f = Frame(at: at, y: land.height(at), along: along), white = colour(0.765, 0.755, 0.725)
        let corners = [simd_float2(-half, -half), simd_float2(half, -half), simd_float2(half, half), simd_float2(-half, half)]
        let top = f.point(0, peak, 0)
        for i in 0 ..< 4 {
            let p = corners[i], q = corners[(i + 1) % 4], out = simd_normalize(p + q)
            let normal = simd_normalize(f.right * out.x * (peak - wall) + f.out * out.y * (peak - wall) + simd_float3(0, half, 0))
            let a = f.point(p.x, wall, p.y), b = f.point(q.x, wall, q.y)
            kit.paint.quad(f.point(p.x, -0.012, p.y), f.point(q.x, -0.012, q.y), b, a, f.right * out.x + f.out * out.y, tints: [white.shaded(0.55), white.shaded(0.55), white.shaded(0.84), white.shaded(0.84)])
            kit.paint.triangle(a, b, top, normal, [white.shaded(0.88), white.shaded(0.88), white])
        }
        kit.shades.append((f.outline(x: -half ... half, z: -half ... half), peak))
    }

    // MARK: The plain of Arafah

    private static let hillHeight: Float = 0.46, hillReach: Float = 0.66

    /// How much Jabal ar-Rahmah adds to the ground at a place: a low hill of broken granite, drawn nearly
    /// twice as high as life and wider, because the survey, one reading every 30 metres, hardly saw it.
    private static func hill(_ p: simd_float2) -> Float {
        let from = p - rahmah, turn = atan2(from.y, from.x)
        let reach = hillReach * (1 + 0.13 * sin(turn * 2 + 0.6) + 0.07 * sin(turn * 5 + 2) + 0.05 * sin(turn * 9))
        let t = simd_length(from) / reach
        guard t < 1 else { return 0 }
        let body = pow(1 - pow(t, 1.65), 0.92) * hillHeight
        let rough = (patches(p * 5.2) - 0.5) * 0.17 + (patches(p * 13 + simd_float2(5, 5)) - 0.5) * 0.07
        // Level at the top, for the pillar, and let down to nothing at the foot.
        return body + rough * smooth(0.10, 0.35, t) * (1 - smooth(0.80, 1, t))
    }

    private static func jabalRahmah(_ kit: Kit) {
        let rings = 15, sides = 54
        let first = UInt32(kit.rock.count)
        // A corner of the picture of the shadows with none in it: the hill must not wear its own shadow.
        let clear = simd_float2(0.996, 0.004)
        let brown = colour(0.50, 0.395, 0.31), pale = colour(0.66, 0.565, 0.46), deep = colour(0.31, 0.25, 0.205)
        for i in 0 ... rings {
            for j in 0 ... sides {
                let t = Float(j) / Float(sides) * 2 * .pi, r = Float(i) / Float(rings) * hillReach * 1.24
                let p = rahmah + simd_float2(cos(t), sin(t)) * r, e: Float = 0.03
                func height(_ p: simd_float2) -> Float { land.height(p) + hill(p) }
                let normal = simd_normalize(simd_float3(height(p - simd_float2(e, 0)) - height(p + simd_float2(e, 0)), 2 * e, height(p - simd_float2(0, e)) - height(p + simd_float2(0, e))))
                let up = hill(p), bump = up - (hill(p + simd_float2(0.09, 0)) + hill(p - simd_float2(0.09, 0)) + hill(p + simd_float2(0, 0.09)) + hill(p - simd_float2(0, 0.09))) / 4
                var tint = mix(brown, pale, 0.35 + bump * 14)
                tint = mix(tint, deep, max(0, -bump * 13))
                tint = mix(colour(0.785, 0.71, 0.585), tint, smooth(0, 0.10, up))
                // At its rim it runs in under the sand.
                kit.rock.add(simd_float3(p.x, land.height(p) + (i == rings ? -0.03 : up - 0.008), p.y), normal, p / 0.8, tint, clear)
            }
        }
        let row = UInt32(sides + 1)
        for i in 0 ..< UInt32(rings) {
            for j in 0 ..< UInt32(sides) { kit.rock.wind(first + i * row + j, first + i * row + j + 1, first + (i + 1) * row + j + 1, first + (i + 1) * row + j, true) }
        }
        // Boulders lying on it and round its foot.
        var dice = Dice(23)
        for _ in 0 ..< 150 {
            let t = dice.next() * 2 * .pi, r = (0.16 + 0.98 * dice.next().squareRoot()) * hillReach
            let p = rahmah + simd_float2(cos(t), sin(t)) * r, size = (0.016 + 0.030 * dice.next()) * (r > hillReach ? 0.6 : 1)
            let tint = mix(brown, pale, dice.next())
            let radii = simd_float3(size * (0.8 + dice.next() * 0.5), size * 0.72, size * (0.8 + dice.next() * 0.5))
            kit.rock.blob(simd_float3(p.x, land.height(p) + hill(p) + size * 0.2, p.y), radii, low: tint.shaded(0.55), high: tint.shaded(1.15), &dice, spot: clear)
        }
        kit.shades.append(((0 ..< 24).map { rahmah + simd_float2(cos(Float($0) / 12 * .pi), sin(Float($0) / 12 * .pi)) * hillReach * 0.92 }, 0.2))
        kit.taken.disc(rahmah, hillReach * 1.32)

        // The steps up its southern side, and the plain white pillar at the top, both far larger than life.
        let top = land.height(rahmah) + hillHeight
        let foot = rahmah + simd_float2(-0.42, 0.62), bend = rahmah + simd_float2(0.10, 0.36), head = rahmah + simd_float2(0.02, 0.06)
        var before = foot
        for i in 1 ... 22 {
            let t = Float(i) / 22, p = foot * ((1 - t) * (1 - t)) + bend * (2 * t * (1 - t)) + head * t * t
            let y = land.height(p) + hill(p)
            let f = Frame(at: p, y: y, along: p - before)
            kit.paint.block(f, x: -0.020 ... 0.020, y: -0.03 ... 0.014, z: -0.030 ... 0.030, side: marble.shaded(0.62), top: marble.shaded(0.94))
            before = p
        }
        let f = Frame(at: rahmah, y: top, along: simd_float2(1, 0.3))
        kit.paint.block(f, x: -0.10 ... 0.10, y: -0.05 ... 0.022, z: -0.10 ... 0.10, side: marble.shaded(0.8), top: marble.shaded(0.92))
        kit.paint.block(f, x: -0.048 ... 0.048, y: 0.022 ... 0.045, z: -0.048 ... 0.048, side: marble, top: marble)
        let white = colour(0.84, 0.83, 0.81)
        kit.paint.block(f, x: -0.027 ... 0.027, y: 0.045 ... 0.32, z: -0.027 ... 0.027, side: white, top: white, foot: 0.86)
    }

    /// What stands on the plain: small trees in loose rows, and the white camps.
    private static func plain(_ kit: Kit) {
        var dice = Dice(41)
        let camps: [(simd_float2, Int, Int)] = [
            (simd_float2(14.15, 7.75), 8, 5), (simd_float2(14.6, 6.45), 6, 4), (simd_float2(13.2, 9.0), 7, 5), (simd_float2(15.1, 9.0), 9, 5), (simd_float2(16.7, 8.6), 8, 5),
            (simd_float2(14.3, 10.35), 8, 4), (simd_float2(16.3, 10.1), 8, 4), (simd_float2(17.75, 9.5), 5, 5), (simd_float2(12.1, 8.55), 5, 5), (simd_float2(17.9, 7.5), 4, 6),
            (simd_float2(15.55, 5.0), 5, 6), (simd_float2(16.3, 3.5), 5, 6), (simd_float2(12.75, 10.2), 5, 4),
        ]
        let along = simd_normalize(simd_float2(0.88, 0.47)), across = simd_float2(-along.y, along.x)
        for (middle, columns, rows) in camps {
            for i in 0 ..< columns {
                for j in 0 ..< rows {
                    let at = middle + along * ((Float(i) - Float(columns - 1) / 2) * 0.128) + across * ((Float(j) - Float(rows - 1) / 2) * 0.128)
                    guard !kit.taken.has(at), depthInside(arafahOutline, at) > 0.12 else { continue }
                    tent(kit, at, along: along, half: 0.047, wall: 0.032, peak: 0.072)
                }
            }
            kit.taken.disc(middle, Float(max(columns, rows)) * 0.07 + 0.05)
        }
        let deep = colour(0.215, 0.27, 0.15), bright = colour(0.43, 0.48, 0.275)
        for i in 0 ..< 24 {
            for j in 0 ..< 28 {
                let a = dice.next(), b = dice.next(), chance = dice.next(), size = 0.040 + dice.next() * 0.026
                let at = simd_float2(10.6, 1.2) + simd_float2(Float(i) + (a - 0.5) * 0.7, Float(j) + (b - 0.5) * 0.7) * 0.37
                guard chance < 0.66, !kit.taken.has(at), depthInside(arafahOutline, at) > 0.14 else { continue }
                kit.paint.blob(simd_float3(at.x, land.height(at) + size * 0.75, at.y), simd_float3(size, size * 0.9, size), low: deep, high: bright, &dice, fine: true)
                kit.shades.append(((0 ..< 7).map { at + simd_float2(cos(Float($0) / 3.5 * .pi), sin(Float($0) / 3.5 * .pi)) * size }, size * 1.4))
            }
        }
    }

    // MARK: Minarets and domes

    private static func minaret(_ kit: Kit, _ foot: simd_float3, height h: Float, radius r: Float) {
        let profile: [(Float, Float)] = [
            (r * 1.45, -0.02), (r * 1.45, h * 0.17), (r, h * 0.19), (r, h * 0.49), (r * 1.6, h * 0.515), (r * 1.6, h * 0.54), (r * 0.8, h * 0.545), (r * 0.8, h * 0.73),
            (r * 1.3, h * 0.75), (r * 1.3, h * 0.775), (r * 0.56, h * 0.78), (r * 0.56, h * 0.865), (r * 0.74, h * 0.885), (0, h),
        ]
        kit.paint.lathe(foot, sides: 8, profile, tint: marble.shaded(1.08))
        kit.gold.lathe(foot, sides: 5, [(0, h * 0.965), (r * 0.26, h * 1.0), (0, h * 1.07)], tint: simd_float4(1, 1, 1, 1))
        kit.shades.append(((0 ..< 6).map { simd_float2(foot.x, foot.z) + simd_float2(cos(Float($0) / 3 * .pi), sin(Float($0) / 3 * .pi)) * r * 1.45 }, h * 0.4))
    }

    private static func dome(_ kit: Kit, _ foot: simd_float3, _ r: Float) {
        let curve = (0 ... 5).map { i -> (Float, Float) in
            let t = Float(i) / 5 * .pi / 2
            return (r * cos(t), r * (0.22 + 0.86 * sin(t)))
        }
        kit.paint.lathe(foot, sides: 14, [(r * 1.06, 0), (r * 1.06, r * 0.22)], tint: marble)
        kit.paint.lathe(foot, sides: 14, curve, tint: colour(0.74, 0.73, 0.70), smooth: true)
    }
}

// MARK: - The way

extension HajjModel {
    /// One leg of the way, from where it starts to where it ends.
    private struct Way {
        let id: String
        let isOut: Bool
        let points: [simd_float2]
    }

    /// The five legs. Each is given by a few places along the middle of the valley, from west to east, and how
    /// far to the left of that middle it keeps there: going out is on one side and coming back on the other.
    /// They change sides once, at Muzdalifah, where the way back stops for the night and leaves a gap.
    private static func ways() -> [Way] {
        let lane: Float = 0.135
        /// The road between al-Masjid al-Haram and the mouth of Mina, which both ways share.
        let road: [(Float, Float)] = [(-15.42, -9.72), (-15.62, -10.25), (-15.38, -10.85), (-14.80, -11.42), (-14.20, -11.48), (-13.62, -11.02), (-12.95, -10.50),
                                      (-12.25, -10.22), (-11.45, -10.28), (-10.55, -9.92), (-9.60, -9.42), (-8.90, -9.02)]
        /// From the mouth of Mina to Muzdalifah.
        let valley: [(Float, Float)] = [(-1.18, -3.02), (-0.09, -1.98), (0.85, -1.18)]
        /// Through the narrow gap east of Muzdalifah.
        let gap: [(Float, Float)] = [(2.97, 0.66), (3.50, 0.98), (4.06, 1.24), (4.60, 1.49), (5.15, 1.80), (5.72, 2.16)]
        func shared(_ list: [(Float, Float)], _ side: Float) -> [simd_float3] { list.map { simd_float3($0.0, $0.1, side * lane) } }
        func own(_ list: [(Float, Float)]) -> [simd_float3] { list.map { simd_float3($0.0, $0.1, 0) } }
        /// The south side of the bridge's deck, clear of the three.
        func deck(_ x: Float) -> simd_float3 {
            let p = bridgeMiddle + bridgeAlong * x + simd_float2(-bridgeAlong.y, bridgeAlong.x) * 0.112
            return simd_float3(p.x, p.y, 0)
        }
        return [
            Way(id: "toMina", isOut: true, points: curve(shared(road, 1) + own([(-8.05, -8.92), (-7.30, -8.70), (-6.55, -8.32), (-5.70, -7.72), (-4.80, -7.12), (-3.95, -6.66), (-3.20, -6.24)]))),
            Way(id: "toArafah", isOut: true, points: curve(own([(-2.86, -5.86), (-2.38, -5.10), (-1.78, -4.10)]) + shared(valley, 1) + [simd_float3(1.75, -0.52, 0.02)]
                + shared(gap, -1) + own([(6.35, 2.75), (7.50, 3.66), (9.30, 4.58), (11.05, 5.42), (11.82, 6.12), (12.22, 6.62)]))),
            Way(id: "toMuzdalifah", isOut: false, points: curve([simd_float3(2.36, -0.02, lane)] + shared(gap, 1) + own([(6.40, 2.40), (8.10, 3.16), (9.55, 3.66), (11.45, 4.26), (13.60, 5.28), (15.62, 6.24)])).reversed()),
            Way(id: "toJamarat", isOut: false, points: curve([deck(-0.30), deck(0.10), deck(0.62), deck(1.00), deck(1.35)] + own([(-4.98, -6.80), (-4.30, -5.98), (-3.40, -5.02), (-2.42, -4.10)]) + shared(valley, -1) + [simd_float3(1.22, -0.84, -lane)]).reversed()),
            Way(id: "toMakkah", isOut: false, points: curve(shared(road, -1) + [deck(-1.55), deck(-1.25), deck(-0.90), deck(-0.62), deck(-0.46)]).reversed()),
        ]
    }

    /// A smooth line through the places, in even steps. Each place is x, z, and how far to the left it is moved.
    private static func curve(_ places: [simd_float3]) -> [simd_float2] {
        var fine: [simd_float3] = []
        for i in 0 ..< places.count - 1 {
            let p0 = places[max(0, i - 1)], p1 = places[i], p2 = places[i + 1], p3 = places[min(places.count - 1, i + 2)]
            for k in 0 ..< 24 {
                let t = Float(k) / 24, t2 = t * t, t3 = t2 * t
                let a = p1 * 2, b = (p2 - p0) * t, c = (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2, d = (p1 * 3 - p0 - p2 * 3 + p3) * t3
                fine.append((a + b + c + d) * 0.5)
            }
        }
        fine.append(places[places.count - 1])
        var moved: [simd_float2] = []
        for i in fine.indices {
            let along = fine[min(fine.count - 1, i + 1)] - fine[max(0, i - 1)], length = max(1e-5, simd_length(simd_float2(along.x, along.y)))
            moved.append(simd_float2(fine[i].x + along.y / length * fine[i].z, fine[i].y - along.x / length * fine[i].z))
        }
        return even(moved, step: 0.07)
    }

    /// The same line in steps of one length, with its corners eased.
    private static func even(_ line: [simd_float2], step: Float, ease: Int = 6) -> [simd_float2] {
        var lengths: [Float] = [0]
        for i in 1 ..< line.count { lengths.append(lengths[i - 1] + simd_length(line[i] - line[i - 1])) }
        let whole = lengths[lengths.count - 1], count = max(2, Int((whole / step).rounded()))
        var out: [simd_float2] = [], j = 0
        for i in 0 ... count {
            let at = whole * Float(i) / Float(count)
            while j < line.count - 2, lengths[j + 1] < at { j += 1 }
            out.append(line[j] + (line[j + 1] - line[j]) * max(0, min(1, (at - lengths[j]) / max(1e-6, lengths[j + 1] - lengths[j]))))
        }
        for _ in 0 ..< ease {
            let old = out
            for i in 1 ..< out.count - 1 { out[i] = (old[i - 1] + old[i] * 2 + old[i + 1]) / 4 }
        }
        return out
    }

    /// A leg drawn: a raised band with a dark edge on the ground either side of it, a round stud where it
    /// starts, arrowheads along it and a larger one where it ends.
    private static func ribbon(_ way: Way, clearOf marks: inout [simd_float2]) -> Mesh {
        let mesh = Mesh(), half: Float = 0.068
        let bright = simd_float4(1, 1, 1, 1), edge = simd_float4(0.62, 0.58, 0.52, 1), casing = simd_float4(0.135, 0.080, 0.042, 1)
        let head: Float = 0.34
        // The band stops where the last arrowhead begins.
        let line = Array(way.points.dropLast(Int(head * 0.7 / 0.07)))
        let top = band(mesh, line, half: half, rise: 0.036, casing: 0.020, tints: (casing, edge, bright))
        stud(mesh, line[0], y: top[0], radius: 0.098, casing: casing, tint: bright)
        // Arrowheads at even steps, none too near either end.
        let count = max(1, Int((Float(line.count) * 0.07 / 2.0).rounded()))
        for i in 1 ..< max(2, count) where count > 1 {
            // Moved along a little where one lane's arrowhead would sit beside the other's.
            var k = line.count * i / count
            for shift in [0, 4, -4, 8, -8, 12, -12] {
                let at = line[max(0, min(line.count - 1, k + shift))]
                if marks.allSatisfy({ simd_length($0 - at) > 0.46 }) { k += shift; break }
            }
            k = max(0, min(line.count - 1, k))
            marks.append(line[k])
            arrow(mesh, line, at: k, length: 0.27, half: 0.135, y: top, casing: casing, tint: bright)
        }
        let last = way.points.count - 1
        arrow(mesh, way.points, at: last - Int(head * 0.5 / 0.07), length: head * 1.15, half: 0.16, y: top + [Float](repeating: top[top.count - 1], count: way.points.count - line.count), casing: casing, tint: bright)
        return mesh
    }

    /// A raised band along a line on the ground. Gives back how high its top is at each step.
    @discardableResult
    private static func band(_ mesh: Mesh, _ line: [simd_float2], half: Float, rise: Float, casing: Float, tints: (casing: simd_float4, edge: simd_float4, top: simd_float4), closed: Bool = false) -> [Float] {
        let count = line.count
        func side(_ i: Int) -> simd_float2 {
            let a = closed ? line[(i + count - 1) % count] : line[max(0, i - 1)], b = closed ? line[(i + 1) % count] : line[min(count - 1, i + 1)]
            let d = b - a, l = max(1e-6, simd_length(d))
            return simd_float2(d.y, -d.x) / l
        }
        let sides = (0 ..< count).map(side)
        // Each edge as high as the ground under it, so the band leans with a slope as a path does, and both
        // lifted where the ground between them bulges. Then eased along the line, but never under the ground.
        func eased(_ sign: Float) -> [Float] {
            let ground = (0 ..< count).map { i -> Float in
                let own = surface(line[i] + sides[i] * half * sign), other = surface(line[i] - sides[i] * half * sign)
                return own + max(0, surface(line[i]) - (own + other) / 2)
            }
            return (0 ..< count).map { i -> Float in
                var sum: Float = 0
                for k in -2 ... 2 { sum += ground[closed ? (i + k + count) % count : max(0, min(count - 1, i + k))] }
                return max(sum / 5, ground[i]) + rise
            }
        }
        let left = eased(1), right = eased(-1), top = zip(left, right).map { ($0 + $1) / 2 }
        func point(_ i: Int, _ o: Float, _ y: Float) -> simd_float3 {
            let p = line[i] + sides[i] * o
            return simd_float3(p.x, y, p.y)
        }
        let outer = half + casing, inner = half * 0.70
        let section: [(Int) -> simd_float3] = [
            { point($0, outer, surface(line[$0] + sides[$0] * outer) + 0.006) }, { point($0, half, left[$0] - rise * 0.62) }, { point($0, inner, left[$0]) },
            { point($0, -inner, right[$0]) }, { point($0, -half, right[$0] - rise * 0.62) }, { point($0, -outer, surface(line[$0] - sides[$0] * outer) + 0.006) },
        ]
        let tones = [(tints.casing, tints.casing), (tints.edge, tints.edge), (tints.top, tints.top), (tints.edge, tints.edge), (tints.casing, tints.casing)]
        for k in 0 ..< 5 {
            let first = UInt32(mesh.count)
            for i in 0 ..< count {
                let a = section[k](i), b = section[k + 1](i), next = line[min(count - 1, i + 1)] - line[max(0, i - 1)]
                let along = simd_float3(next.x, top[min(count - 1, i + 1)] - top[max(0, i - 1)], next.y)
                let normal = simd_normalize(simd_cross(a - b, along))
                let up = normal.y < 0 ? -normal : normal
                mesh.add(a, up, .zero, tones[k].0)
                mesh.add(b, up, .zero, tones[k].1)
            }
            for i in 0 ..< UInt32(closed ? count : count - 1) {
                let a = first + i * 2, b = first + (i + 1) % UInt32(count) * 2
                mesh.wind(a, a + 1, b + 1, b, true)
            }
        }
        return top
    }

    /// An arrowhead lying on the band, following it over the ground.
    private static func arrow(_ mesh: Mesh, _ line: [simd_float2], at k: Int, length: Float, half: Float, y: [Float], casing: simd_float4, tint: simd_float4) {
        let k = max(2, min(line.count - 3, k)), way = simd_normalize(line[k + 2] - line[k - 2]), left = simd_float2(way.y, -way.x)
        let pitch = (y[k + 2] - y[k - 2]) / max(0.01, simd_length(line[k + 2] - line[k - 2]))
        func point(_ along: Float, _ across: Float, _ rise: Float) -> simd_float3 {
            let p = line[k] + way * along + left * across
            return simd_float3(p.x, y[k] + pitch * along + rise, p.y)
        }
        func shape(_ grow: Float) -> [simd_float2] {
            [simd_float2(length / 2 + grow * 1.5, 0), simd_float2(-length / 2 - grow, half + grow * 1.4), simd_float2(-length * 0.26 - grow, 0), simd_float2(-length / 2 - grow, -half - grow * 1.4)]
        }
        // The dark edge under it, then the head, its sides sloped to catch the light.
        for (outline, from, to, slope, wall, face) in [(shape(0.013), Float(-0.030), Float(0.005), Float(0.0), casing, casing), (shape(0), 0.006, 0.030, 0.030, tint.shaded(0.72), tint)] {
            let foot = outline.map { point($0.x, $0.y, from) }
            let rim = outline.map { point($0.x * (1 - slope * 2.6), $0.y * (1 - slope * 2.6), to) }
            for i in 0 ..< 4 {
                let j = (i + 1) % 4, d = foot[j] - foot[i]
                var out = simd_normalize(simd_cross(d, rim[i] - foot[i]))
                let middle = (outline[i] + outline[j]) / 2 - simd_float2(-length * 0.1, 0)
                let away = simd_float3(way.x * middle.x + left.x * middle.y, 0, way.y * middle.x + left.y * middle.y)
                if simd_dot(out, away) < 0, i != 1, i != 2 { out = -out }
                if i == 1 || i == 2, simd_dot(out, simd_float3(way.x, 0, way.y)) > 0 { out = -out }
                mesh.quad(foot[i], foot[j], rim[j], rim[i], out, tints: [wall, wall, wall, wall])
            }
            let up = simd_normalize(simd_float3(-way.x * pitch, 1, -way.y * pitch))
            mesh.triangle(rim[0], rim[1], rim[2], up, [face, face, face])
            mesh.triangle(rim[0], rim[2], rim[3], up, [face, face, face])
        }
    }

    /// The round stud a leg starts from.
    private static func stud(_ mesh: Mesh, _ at: simd_float2, y: Float, radius r: Float, casing: simd_float4, tint: simd_float4) {
        let foot = simd_float3(at.x, y, at.y)
        mesh.lathe(foot, sides: 22, [(r + 0.020, -0.045), (r + 0.018, -0.018), (r, -0.016)], tint: casing)
        mesh.lathe(foot, sides: 22, [(r, -0.02), (r * 0.97, 0.008), (r * 0.88, 0.022), (r * 0.52, 0.022), (r * 0.44, 0.010), (0, 0.010)], tint: tint)
    }

    private static func waySurface(_ colour: ARColor) -> SCNMaterial {
        // A little light of its own, so it stays gold on the side of a hill the light does not reach.
        ARDraw.lit(colour.platform, roughness: 0.55, metalness: 0.45, emission: ARColor(colour.red * 0.16, colour.green * 0.14, colour.blue * 0.08).platform)
    }

    /// The borders of Mina and Arafah: a thin pale line laid over the ground, up hill and down.
    private static func borders(_ kit: Kit) {
        let ivory = colour(0.85, 0.81, 0.71)
        for outline in [minaOutline, arafahOutline] {
            // Shut into a loop by hand, so that easing the corners does not leave a gap where it starts.
            var line = even(outline + [outline[0], outline[1]], step: 0.07, ease: 2)
            line = Array(line[4 ..< line.count])
            band(kit.paint, line, half: 0.023, rise: 0.020, casing: 0.012, tints: (ivory.shaded(0.42), ivory.shaded(0.85), ivory))
        }
    }
}

// MARK: - Building shapes

extension HajjModel {
    /// A colour for a mesh. What is given to SceneKit with the corners is taken as light, not as a screen
    /// colour, so it is turned into light here.
    private static func colour(_ r: Float, _ g: Float, _ b: Float) -> simd_float4 { simd_float4(pow(r, 2.2), pow(g, 2.2), pow(b, 2.2), 1) }
    private static func mix(_ a: simd_float4, _ b: simd_float4, _ t: Float) -> simd_float4 { a + (b - a) * max(0, min(1, t)) }

    /// Numbers that look thrown but come out the same every time, so the map never changes between two openings.
    private struct Dice {
        private var state: UInt32
        init(_ seed: UInt32) { state = seed &* 2_654_435_761 | 1 }
        /// From 0 up to 1.
        mutating func next() -> Float {
            state ^= state << 13
            state ^= state >> 17
            state ^= state << 5
            return Float(state >> 8) / 16_777_216
        }
    }

    /// A place to build from: x to the right, y up and z out toward whoever is looking at it.
    private struct Frame {
        let origin: simd_float3, right: simd_float3, out: simd_float3

        /// Standing at a place on the map, x running the way `along` points.
        init(at p: simd_float2, y: Float, along: simd_float2) {
            origin = simd_float3(p.x, y, p.y)
            let d = simd_normalize(along)
            right = simd_float3(d.x, 0, d.y)
            out = simd_cross(right, simd_float3(0, 1, 0))
        }

        func point(_ x: Float, _ y: Float, _ z: Float) -> simd_float3 { origin + right * x + simd_float3(0, y, 0) + out * z }

        /// A rectangle seen from above.
        func outline(x: ClosedRange<Float>, z: ClosedRange<Float>) -> [simd_float2] {
            [(x.lowerBound, z.lowerBound), (x.upperBound, z.lowerBound), (x.upperBound, z.upperBound), (x.lowerBound, z.upperBound)].map {
                let p = point($0.0, 0, $0.1)
                return simd_float2(p.x, p.z)
            }
        }
    }

    /// Which ground is already used, on a fine grid over the whole map, so that nothing is built on the way or
    /// through a wall.
    private struct Taken {
        private static let cell: Float = 0.05
        private let columns = Int(land.width / cell) + 1, rows = Int(land.depth / cell) + 1
        private var used: [Bool]

        init() { used = [Bool](repeating: false, count: columns * rows) }

        private func column(_ x: Float) -> Int { max(0, min(columns - 1, Int((x + land.width / 2) / Self.cell))) }
        private func row(_ z: Float) -> Int { max(0, min(rows - 1, Int((z + land.depth / 2) / Self.cell))) }

        func has(_ p: simd_float2) -> Bool { used[row(p.y) * columns + column(p.x)] }

        mutating func disc(_ p: simd_float2, _ radius: Float) {
            for r in row(p.y - radius) ... row(p.y + radius) {
                for c in column(p.x - radius) ... column(p.x + radius) {
                    let q = simd_float2((Float(c) + 0.5) * Self.cell - land.width / 2, (Float(r) + 0.5) * Self.cell - land.depth / 2)
                    if simd_length(q - p) < radius { used[r * columns + c] = true }
                }
            }
        }

        mutating func line(_ points: [simd_float2], clear: Float) {
            for (i, p) in points.enumerated() where i % 2 == 0 { disc(p, clear) }
        }

        mutating func fill(_ outline: [simd_float2], grow: Float) {
            let xs = outline.map(\.x), zs = outline.map(\.y)
            for r in row((zs.min() ?? 0) - grow) ... row((zs.max() ?? 0) + grow) {
                for c in column((xs.min() ?? 0) - grow) ... column((xs.max() ?? 0) + grow) {
                    let q = simd_float2((Float(c) + 0.5) * Self.cell - land.width / 2, (Float(r) + 0.5) * Self.cell - land.depth / 2)
                    if depthInside(outline, q) > -grow { used[r * columns + c] = true }
                }
            }
        }
    }

    /// The corners and triangles of everything that shares one surface. Faces are given with the way they look,
    /// and are wound to suit, so none of them can come out inside out.
    private final class Mesh {
        private var points: [simd_float3] = []
        private var normals: [simd_float3] = []
        private var spots: [simd_float2] = []
        private var tints: [simd_float4] = []
        /// Where each corner falls in the picture of the shadows. Only the ground has one.
        private var second: [simd_float2] = []
        var indices: [UInt32] = []
        var count: Int { points.count }

        func node(_ material: SCNMaterial) -> SCNNode {
            func source<T>(_ values: [T], _ semantic: SCNGeometrySource.Semantic, _ components: Int) -> SCNGeometrySource {
                SCNGeometrySource(data: values.withUnsafeBufferPointer { Data(buffer: $0) }, semantic: semantic, vectorCount: values.count, usesFloatComponents: true,
                                  componentsPerVector: components, bytesPerComponent: MemoryLayout<Float>.size, dataOffset: 0, dataStride: MemoryLayout<T>.stride)
            }
            var sources = [source(points, .vertex, 3), source(normals, .normal, 3), source(tints, .color, 4), source(spots, .texcoord, 2)]
            if !second.isEmpty { sources.append(source(second, .texcoord, 2)) }
            let geometry = SCNGeometry(sources: sources, elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
            geometry.materials = [material]
            return SCNNode(geometry: geometry)
        }

        @discardableResult
        func add(_ p: simd_float3, _ n: simd_float3, _ uv: simd_float2, _ tint: simd_float4, _ other: simd_float2? = nil) -> UInt32 {
            points.append(p)
            normals.append(n)
            spots.append(uv)
            tints.append(tint)
            if let other { second.append(other) }
            return UInt32(points.count - 1)
        }

        /// Four corners in order round the face, and the way it looks.
        func quad(_ a: simd_float3, _ b: simd_float3, _ c: simd_float3, _ d: simd_float3, _ normal: simd_float3, uv: [simd_float2]? = nil, tints: [simd_float4]) {
            let first = add(a, normal, uv?[0] ?? .zero, tints[0])
            add(b, normal, uv?[1] ?? .zero, tints[1])
            add(c, normal, uv?[2] ?? .zero, tints[2])
            add(d, normal, uv?[3] ?? .zero, tints[3])
            wind(first, first + 1, first + 2, first + 3, simd_dot(simd_cross(c - a, d - b), normal) >= 0)
        }

        func wind(_ a: UInt32, _ b: UInt32, _ c: UInt32, _ d: UInt32, _ forward: Bool) {
            if forward { indices.append(contentsOf: [a, b, c, a, c, d]) } else { indices.append(contentsOf: [a, c, b, a, d, c]) }
        }

        func triangle(_ a: simd_float3, _ b: simd_float3, _ c: simd_float3, _ normal: simd_float3, _ tints: [simd_float4]) {
            let first = add(a, normal, .zero, tints[0])
            add(b, normal, .zero, tints[1])
            add(c, normal, .zero, tints[2])
            indices.append(contentsOf: simd_dot(simd_cross(b - a, c - a), normal) >= 0 ? [first, first + 1, first + 2] : [first, first + 2, first + 1])
        }

        // MARK: Boxes

        /// A box: four walls and a top. `foot` is how much light reaches the lower edge of its walls.
        func block(_ f: Frame, x: ClosedRange<Float>, y: ClosedRange<Float>, z: ClosedRange<Float>, side: simd_float4, top: simd_float4, foot: Float = 0.8, under: simd_float4? = nil) {
            let y0 = y.lowerBound, y1 = y.upperBound, low = side.shaded(foot)
            func wall(_ x0: Float, _ z0: Float, _ x1: Float, _ z1: Float, _ normal: simd_float3) {
                quad(f.point(x0, y0, z0), f.point(x1, y0, z1), f.point(x1, y1, z1), f.point(x0, y1, z0), normal, tints: [low, low, side, side])
            }
            wall(x.lowerBound, z.upperBound, x.upperBound, z.upperBound, f.out)
            wall(x.lowerBound, z.lowerBound, x.upperBound, z.lowerBound, -f.out)
            wall(x.upperBound, z.lowerBound, x.upperBound, z.upperBound, f.right)
            wall(x.lowerBound, z.lowerBound, x.lowerBound, z.upperBound, -f.right)
            func level(_ y: Float, _ normal: simd_float3, _ tint: simd_float4) {
                quad(f.point(x.lowerBound, y, z.lowerBound), f.point(x.upperBound, y, z.lowerBound), f.point(x.upperBound, y, z.upperBound), f.point(x.lowerBound, y, z.upperBound),
                     normal, tints: [tint, tint, tint, tint])
            }
            level(y1, simd_float3(0, 1, 0), top)
            if let under { level(y0, simd_float3(0, -1, 0), under) }
        }

        /// A band round a box, standing a hair out from its walls.
        func belt(_ f: Frame, x: Float, z: Float, y: ClosedRange<Float>, tint: simd_float4) {
            for (a, b, normal) in [(simd_float2(-x, z), simd_float2(x, z), f.out), (simd_float2(-x, -z), simd_float2(x, -z), -f.out), (simd_float2(x, -z), simd_float2(x, z), f.right), (simd_float2(-x, -z), simd_float2(-x, z), -f.right)] {
                quad(f.point(a.x, y.lowerBound, a.y), f.point(b.x, y.lowerBound, b.y), f.point(b.x, y.upperBound, b.y), f.point(a.x, y.upperBound, a.y), normal, tints: [tint, tint, tint, tint])
            }
        }

        /// The four walls of a hall with arches along them.
        func hall(_ f: Frame, x: ClosedRange<Float>, z: ClosedRange<Float>, height: Float, storeys: Float, bay: Float, tint: simd_float4) {
            loop(f.outline(x: x, z: z), f.origin.y ... f.origin.y + height, storeys: storeys, bay: bay, inward: false, tint: tint)
        }

        /// A flat roof with a low rim.
        func roof(_ f: Frame, x: ClosedRange<Float>, z: ClosedRange<Float>, y: Float, tint: simd_float4, rim: simd_float4) {
            let outline = f.outline(x: x, z: z), t: Float = 0.022
            level(outline, y: f.origin.y + y, tint: tint)
            ring(outline, f.outline(x: x.lowerBound + t ... x.upperBound - t, z: z.lowerBound + t ... z.upperBound - t), y: f.origin.y + y + 0.013, tint: rim)
        }

        // MARK: Shapes given by their outline

        /// Which side of an outline's edges is outside: 1 when it runs one way round, -1 when the other.
        private func turn(_ outline: [simd_float2]) -> Float {
            var area: Float = 0
            for i in outline.indices {
                let a = outline[i], b = outline[(i + 1) % outline.count]
                area += a.x * b.y - b.x * a.y
            }
            return area > 0 ? 1 : -1
        }

        /// The walls round an outline, with a row of arches on each storey. `inward` looks into the middle.
        func loop(_ outline: [simd_float2], _ y: ClosedRange<Float>, storeys: Float, bay: Float, inward: Bool, tint: simd_float4) {
            let way = turn(outline) * (inward ? -1 : 1)
            var run: Float = 0
            for i in outline.indices {
                let a = outline[i], b = outline[(i + 1) % outline.count], d = b - a, length = simd_length(d)
                // A whole number of arches to a long wall, so none is cut at a corner.
                let next = run + (length > bay * 3 ? (length / bay).rounded() : length / bay)
                let normal = simd_float3(d.y, 0, -d.x) / length * way, low = tint.shaded(0.80)
                quad(simd_float3(a.x, y.lowerBound, a.y), simd_float3(b.x, y.lowerBound, b.y), simd_float3(b.x, y.upperBound, b.y), simd_float3(a.x, y.upperBound, a.y), normal,
                     uv: [simd_float2(run, storeys), simd_float2(next, storeys), simd_float2(next, 0), simd_float2(run, 0)], tints: [low, low, tint, tint])
                run = next
            }
        }

        /// Plain walls round an outline, looking out of it when it runs the usual way and into it when reversed.
        func sides(_ outline: [simd_float2], _ y: ClosedRange<Float>, tint: simd_float4, foot: Float) {
            for i in outline.indices {
                let a = outline[i], b = outline[(i + 1) % outline.count], d = simd_normalize(b - a), low = tint.shaded(foot)
                quad(simd_float3(a.x, y.lowerBound, a.y), simd_float3(b.x, y.lowerBound, b.y), simd_float3(b.x, y.upperBound, b.y), simd_float3(a.x, y.upperBound, a.y),
                     simd_float3(d.y, 0, -d.x), tints: [low, low, tint, tint])
            }
        }

        /// A level shape, looking up, as a fan about its middle.
        func level(_ outline: [simd_float2], y: Float, tint: simd_float4) {
            let middle = outline.reduce(.zero, +) / Float(outline.count)
            for i in outline.indices {
                let a = outline[i], b = outline[(i + 1) % outline.count]
                triangle(simd_float3(middle.x, y, middle.y), simd_float3(a.x, y, a.y), simd_float3(b.x, y, b.y), simd_float3(0, 1, 0), [tint, tint, tint])
            }
        }

        /// The level band between two outlines of as many corners.
        func ring(_ outer: [simd_float2], _ inner: [simd_float2], y: Float, tint: simd_float4) {
            for i in outer.indices {
                let j = (i + 1) % outer.count
                quad(simd_float3(outer[i].x, y, outer[i].y), simd_float3(outer[j].x, y, outer[j].y), simd_float3(inner[j].x, y, inner[j].y), simd_float3(inner[i].x, y, inner[i].y),
                     simd_float3(0, 1, 0), tints: [tint, tint, tint, tint])
            }
        }

        /// An outline raised into a block.
        func slab(_ outline: [simd_float2], _ y: ClosedRange<Float>, side: simd_float4, top: simd_float4) {
            sides(turn(outline) > 0 ? outline : outline.reversed(), y, tint: side, foot: 0.75)
            level(outline, y: y.upperBound, tint: top)
        }

        // MARK: Round shapes

        /// A shape turned on a wheel: `profile` is how far out it is and how high, from the bottom up. It is
        /// round, and keeps the edges of its mouldings unless `smooth`.
        func lathe(_ centre: simd_float3, sides: Int, _ profile: [(Float, Float)], tint: simd_float4, smooth: Bool = false) {
            func slope(_ i: Int) -> simd_float2 {
                let d = simd_float2(profile[i + 1].0 - profile[i].0, profile[i + 1].1 - profile[i].1)
                return simd_length(d) < 1e-7 ? simd_float2(1, 0) : simd_normalize(simd_float2(d.y, -d.x))
            }
            let turns = (0 ... sides).map { j -> simd_float2 in
                let t = Float(j) / Float(sides) * 2 * .pi
                return simd_float2(sin(t), cos(t))
            }
            func row(_ i: Int, _ s: simd_float2) -> UInt32 {
                let first = UInt32(points.count)
                for t in turns { add(centre + simd_float3(t.x * profile[i].0, profile[i].1, t.y * profile[i].0), simd_float3(t.x * s.x, s.y, t.y * s.x), .zero, tint) }
                return first
            }
            func join(_ a: UInt32, _ b: UInt32) { for j in 0 ..< UInt32(sides) { wind(a + j, a + j + 1, b + j + 1, b + j, true) } }
            if smooth {
                var before: UInt32?
                for i in profile.indices {
                    let s = i == 0 ? slope(0) : i == profile.count - 1 ? simd_float2(0, 1) : simd_normalize(slope(i - 1) + slope(i))
                    let now = row(i, s)
                    if let before { join(before, now) }
                    before = now
                }
            } else {
                for i in 0 ..< profile.count - 1 {
                    let s = slope(i), a = row(i, s)
                    join(a, row(i + 1, s))
                }
            }
        }

        /// A rough ball, for the crown of a tree or a boulder: no two alike.
        func blob(_ centre: simd_float3, _ radii: simd_float3, low: simd_float4, high: simd_float4, _ dice: inout Dice, fine: Bool = false, spot: simd_float2? = nil) {
            let start = UInt32(points.count), ball = fine ? Self.fineBall : Self.ball, rough: Float = fine ? 0.24 : 0.40
            for unit in ball.points {
                let t = max(0, min(1, unit.y * 0.55 + 0.45))
                add(centre + unit * radii * (1 + (dice.next() - 0.5) * rough), simd_normalize(unit / radii), simd_float2(unit.x, unit.z) * 0.3, low + (high - low) * t, spot)
            }
            indices.append(contentsOf: ball.indices.map { $0 + start })
        }

        /// A solid of twenty faces.
        private static let ball: (points: [simd_float3], indices: [UInt32]) = {
            let g: Float = (1 + Float(5).squareRoot()) / 2
            return ([simd_float3(-1, g, 0), simd_float3(1, g, 0), simd_float3(-1, -g, 0), simd_float3(1, -g, 0), simd_float3(0, -1, g), simd_float3(0, 1, g),
                     simd_float3(0, -1, -g), simd_float3(0, 1, -g), simd_float3(g, 0, -1), simd_float3(g, 0, 1), simd_float3(-g, 0, -1), simd_float3(-g, 0, 1)].map { simd_normalize($0) },
                    [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
                     3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])
        }()

        /// The same with each face cut in four: rounder, for the trees.
        private static let fineBall: (points: [simd_float3], indices: [UInt32]) = {
            var points = ball.points, out: [UInt32] = []
            var middles: [UInt64: UInt32] = [:]
            func middle(_ a: UInt32, _ b: UInt32) -> UInt32 {
                let key = UInt64(min(a, b)) << 32 | UInt64(max(a, b))
                if let known = middles[key] { return known }
                points.append(simd_normalize(points[Int(a)] + points[Int(b)]))
                middles[key] = UInt32(points.count - 1)
                return UInt32(points.count - 1)
            }
            for i in stride(from: 0, to: ball.indices.count, by: 3) {
                let (a, b, c) = (ball.indices[i], ball.indices[i + 1], ball.indices[i + 2])
                let ab = middle(a, b), bc = middle(b, c), ca = middle(c, a)
                out += [a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca]
            }
            return (points, out)
        }()
    }

    /// One bay of an arcade: a pointed arch in deep shade under a moulding, in pale stone.
    private static func wallSurface() -> SCNMaterial {
        let picture = ARDraw.image(CGSize(width: 64, height: 96), scale: 2, opaque: true) { context, size in
            context.setFillColor(ARColor(0.96, 0.95, 0.92).cg)
            context.fill(CGRect(origin: .zero, size: size))
            context.setFillColor(ARColor(0.80, 0.77, 0.71).cg)
            context.fill(CGRect(x: 0, y: 15, width: size.width, height: 3))
            for (inset, shade) in [(CGFloat(11), ARColor(0.78, 0.75, 0.69)), (15, ARColor(0.23, 0.21, 0.20))] {
                let path = CGMutablePath(), spring: CGFloat = 48, peak = 17 + inset * 0.75
                path.move(to: CGPoint(x: inset, y: size.height))
                path.addLine(to: CGPoint(x: inset, y: spring))
                path.addQuadCurve(to: CGPoint(x: size.width / 2, y: peak), control: CGPoint(x: inset + 1, y: peak + 9))
                path.addQuadCurve(to: CGPoint(x: size.width - inset, y: spring), control: CGPoint(x: size.width - inset - 1, y: peak + 9))
                path.addLine(to: CGPoint(x: size.width - inset, y: size.height))
                path.closeSubpath()
                context.setFillColor(shade.cg)
                context.addPath(path)
                context.fillPath()
            }
        }
        let material = ARDraw.lit(picture as Any, roughness: 0.75)
        material.diffuse.wrapS = .repeat
        material.diffuse.wrapT = .repeat
        material.diffuse.mipFilter = .linear
        material.diffuse.maxAnisotropy = 8
        return material
    }
}

private extension simd_float4 {
    /// The same colour with less light on it.
    func shaded(_ k: Float) -> simd_float4 { simd_float4(x * k, y * k, z * k, w) }
}
