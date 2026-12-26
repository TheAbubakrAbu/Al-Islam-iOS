// Al-Masjid al-Aqsa in Jerusalem, built in code: the whole walled enclosure, with the Dome of the Rock, the
// Qibli prayer hall, the courts, the arcades and the four minarets standing in it. All of it is the mosque,
// which is why the model is of the enclosure and not of one building. No file is loaded: the shapes are
// built here and their surfaces are drawn with Core Graphics.
//
// Measures are in metres. Published ones, rounded: the walls of the enclosure 488 (west), 470 (east),
// 315 (north) and 280 (south); the Dome of the Rock eight-sided, each side about 20 long, its walls about
// 11 high (12.2 here, with the parapet), its drum about 20.4 across, about 35 to the top of its finial; the
// Qibli hall 83 by 56; the Dome of the Chain 14 across with its 17 columns; the gatehouse of the Golden Gate
// 24 by 17; the minarets 38.5 (al-Ghawanima), 35 (Bab as-Silsilah) and 28.5 (Bab al-Asbat).
//
// Squared up: the real enclosure is turned a few degrees off true north, and the Dome of the Rock and the
// Qibli hall with it; here they stand square to the compass. The raised platform is a true rectangle.
//
// Guessed, because no figure was found: the size of the platform (150 by 165, about 4 high) and where its
// stairs meet it, the height of al-Fakhriyyah (26), the heights of the Qibli hall's roofs and wings, the small
// domes, the porticoes and their bays, where each garden bed, terrace and tree is, and how the ground outside
// falls away (about level with the court at the north-west, 14 below it at the south). The tile patterns are
// made up in the spirit of the real ones, not copied from them.
//
// Left out: the Marwani prayer hall itself, which is under the ground (only the stairs down to it are shown),
// the schools, offices and houses built against the north and west walls, many small fountains and domes, and
// the city.
//
// Nothing is written on it. The real Dome of the Rock carries bands of ayat in tile, and a made-up imitation
// of that writing would be worse than none, so each band is drawn as a plain band of deep blue.
//
// Axes: +x east, +z south, y up from the ground outside the south wall.
import Foundation
import SceneKit
import simd

enum AqsaModel {
    /// One unit of the node `make()` gives back is this many metres.
    static let metresPerUnit: Float = 10

    // MARK: The plan, in metres

    /// How high the court stands over the ground outside the south wall, and the platform over that ground.
    private static let court: Float = 14
    private static let platform: Float = 18
    private static let northWest = simd_float2(-155, -246), northEast = simd_float2(160, -232)
    private static let southEast = simd_float2(140, 238), southWest = simd_float2(-140, 242)
    /// The platform's edges.
    private static let westEdge: Float = -110, eastEdge: Float = 40, northEdge: Float = -95, southEdge: Float = 70
    /// The Dome of the Rock and the Qibli hall stand on one line from north to south.
    private static let axis: Float = -34
    private static let rockZ: Float = -10
    /// The way down to the Marwani prayer hall: a hole in the court, from x to x and from z to z.
    private static let marwaniX: ClosedRange<Float> = 84 ... 116
    private static let marwaniZ: ClosedRange<Float> = 170 ... 203
    /// How far past the walls the ground is drawn before it has faded away.
    private static let skirt: Float = 50

    // MARK: Names and views

    static let parts: [SitePart] = [
        part("domeOfRock", axis, platform + 37, rockZ, rank: 0),
        part("qibli", axis, court + 31, 222, rank: 1),
        part("court", 70, court + 3, -150, rank: 2),
        part("minarets", -144.5, court + 36.5, 5, rank: 3),
        part("domeOfChain", 0, platform + 13.5, rockZ, rank: 4),
        part("arcades", axis, platform + 10, southEdge - 1.6, rank: 5),
        part("fountain", axis, court + 5.5, 118, rank: 6),
        part("goldenGate", 146, court + 12.5, -80, rank: 7, facing: simd_float3(1, 0, 0), limit: -0.35),
        part("buraqWall", -143.6, 9, 160, rank: 8, facing: simd_float3(-1, 0, 0)),
        part("marwani", 100, court + 2.5, 184, rank: 9),
    ]

    private static func part(_ id: String, _ x: Float, _ y: Float, _ z: Float, rank: Int,
                             facing: simd_float3? = nil, limit: Float = 0.05) -> SitePart {
        SitePart(id: id, position: simd_float3(x, y, z) / metresPerUnit, rank: rank, facing: facing, facingLimit: limit)
    }

    /// Where an eye rests to see the whole of it: from the east and a little north, the side of the Mount of
    /// Olives, with the Dome of the Rock in the middle and the Qibli hall to the left.
    static let restTarget = simd_float3(-0.3, 1.6, -0.5)
    static let restDistance: Float = 62
    static let restAzimuth: Float = 120
    static let restAltitude: Float = 36
    /// How far to either side of the middle the walls reach as seen from there, in scene units.
    static let restHalfWidth: Float = 30.4
    /// The farthest the ground reaches from the middle, in scene units.
    static let radius: Float = 34.2

    /// The model standing on y = 0, its middle at the origin, in scene units.
    static func make() -> SCNNode {
        let root = SCNNode()
        root.name = "aqsa"
        let metres = SCNNode()
        metres.simdScale = simd_float3(repeating: 1 / metresPerUnit)
        root.addChildNode(metres)

        // Everything of one surface is one mesh, so the whole place is a dozen things to draw.
        let kit = Kit()
        enclosure(kit)
        gardens(kit)
        upperPlatform(kit)
        domeOfRock(kit)
        domeOfChain(kit)
        smallDomes(kit)
        qibliHall(kit)
        fountain(kit)
        minarets(kit)
        goldenGate(kit)
        marwaniStairs(kit)

        let shade = shadows()
        let paving = pavingPicture()
        let courtShade = shadePicture(CGRect(x: -165, y: -250, width: 330, height: 500), pixelsPerMetre: 2, level: court, shade)
        let platformShade = shadePicture(platformRect, pixelsPerMetre: 6, level: platform, shade)
        metres.adding(kit.stone.node(surface(stonePicture(), roughness: 0.86)), named: "stone")
        metres.adding(kit.podium.node(surface(blocksPicture(), roughness: 0.9)), named: "walls")
        metres.adding(kit.court.node(surface(paving, roughness: 0.8, shade: courtShade)), named: "court")
        metres.adding(kit.garden.node(surface(gardenPicture(), roughness: 0.95, shade: courtShade)), named: "gardens")
        metres.adding(kit.platform.node(surface(paving, roughness: 0.7, shade: platformShade)), named: "platform")
        metres.adding(kit.tile.node(surface(tilePicture(), roughness: 0.42)), named: "tiledWalls")
        metres.adding(kit.drum.node(surface(drumPicture(), roughness: 0.42)), named: "drum")
        metres.adding(kit.gold.node(surface(goldPicture(), roughness: 0.27, metalness: 1)), named: "gold")
        metres.adding(kit.lead.node(surface(leadPicture(), roughness: 0.64, metalness: 0.25)), named: "lead")
        metres.adding(kit.paint.node(ARDraw.lit(ARColor.white.platform, roughness: 0.85)), named: "paint")
        let ground = kit.ground.node(groundSurface())
        ground.renderingOrder = -10
        metres.adding(ground, named: "ground")
        return root
    }

    /// The meshes, one for each surface. `tile` is how many metres one repeat of its picture covers.
    private final class Kit {
        let stone = Mesh(tile: simd_float2(8, 8))
        let podium = Mesh(tile: simd_float2(33, 16.5))
        let court = Mesh(tile: simd_float2(12, 12))
        let garden = Mesh(tile: simd_float2(16, 16))
        let platform = Mesh(tile: simd_float2(12, 12))
        let tile = Mesh(tile: simd_float2(1, 1))
        let drum = Mesh(tile: simd_float2(1, 1))
        let gold = Mesh(tile: simd_float2(1, 1))
        let lead = Mesh(tile: simd_float2(4, 4))
        /// Plain colours with no picture: trees, columns, doors, dark windows.
        let paint = Mesh(tile: simd_float2(1, 1))
        let ground = Mesh(tile: simd_float2(1, 1))
    }

    // MARK: The enclosure

    /// The four walls, walked the way that keeps the outside on the right hand side of the frame: each has x
    /// along it, z out of it, seen from outside.
    private struct Edge {
        let from: simd_float2, to: simd_float2
        var length: Float { simd_length(to - from) }
        var outward: Frame { Frame(at: simd_float3(from.x, 0, from.y), right: direction) }
        /// The same wall seen from the court: x runs the other way, z is how far in from the wall.
        var inward: Frame { Frame(at: simd_float3(to.x, 0, to.y), right: -direction) }
        private var direction: simd_float3 {
            let d = simd_normalize(to - from)
            return simd_float3(d.x, 0, d.y)
        }
    }

    private static let east = Edge(from: southEast, to: northEast)
    private static let north = Edge(from: northEast, to: northWest)
    private static let west = Edge(from: northWest, to: southWest)
    private static let south = Edge(from: southWest, to: southEast)

    /// How high the ground outside stands against the wall at a place: level with the court at the north-west,
    /// where the city comes up to it, and falling to nothing along the west wall and, sooner, along the east.
    private static func groundHeight(_ x: Float, _ z: Float) -> Float {
        let atWest = 13 * (1 - smooth(-240, 70, z))
        let atEast = 9 * (1 - smooth(-232, -95, z))
        return atWest + (atEast - atWest) * max(0, min(1, (x + 150) / 300))
    }

    private static func smooth(_ a: Float, _ b: Float, _ v: Float) -> Float {
        let t = max(0, min(1, (v - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    private static func enclosure(_ kit: Kit) {
        let warm = simd_float4(1, 1, 1, 1)
        let split: Float = 16.4
        for edge in [east, north, west, south] {
            let f = edge.outward
            let isOpen = edge.from == southEast || edge.from == southWest
            // The outer face, standing on the ground wherever that is.
            let pieces = Int((edge.length / 14).rounded(.up))
            for i in 0 ..< pieces {
                let x0 = edge.length * Float(i) / Float(pieces), x1 = edge.length * Float(i + 1) / Float(pieces)
                let p = f.point(x0, 0, 0), q = f.point(x1, 0, 0)
                let y0 = groundHeight(p.x, p.z) - 0.3, y1 = groundHeight(q.x, q.z) - 0.3
                let u0 = x0 / 33, u1 = x1 / 33
                kit.podium.quad(f.point(x0, y0, 0), f.point(x1, y1, 0), f.point(x1, split, 0), f.point(x0, split, 0), f.out,
                                uv: [simd_float2(u0, 1 - y0 / 16.5), simd_float2(u1, 1 - y1 / 16.5), simd_float2(u1, 1 - split / 16.5), simd_float2(u0, 1 - split / 16.5)],
                                tints: [warm.shaded(0.72), warm.shaded(0.72), warm, warm])
            }
            if isOpen {
                // The parapet over the court, with its battlements.
                kit.stone.block(f, x: 0 ... edge.length, y: court ... split, z: -1.4 ... -0.02, tint: warm, foot: 0.85)
                let count = Int(edge.length / 2.9)
                for i in 0 ..< count {
                    let x = (Float(i) + 0.5) * edge.length / Float(count)
                    kit.stone.block(f, x: x - 0.75 ... x + 0.75, y: split ... split + 1.15, z: -0.9 ... -0.02, tint: warm, foot: 0.95)
                }
            }
        }
        // The porticoes along the north and west walls.
        portico(kit, north.inward, from: 12, to: 286)
        portico(kit, west.inward, from: 56, to: 226)
        portico(kit, west.inward, from: 247, to: 478)
        // Where there is no portico the wall still stands up over the court.
        for (f, a, b) in [(north.inward, Float(286), north.length), (west.inward, Float(226), Float(247)), (west.inward, Float(0), Float(56)),
                          (north.inward, Float(0), Float(12)), (west.inward, Float(478), west.length)] {
            kit.stone.block(f, x: a ... b, y: court ... court + 5.5, z: 0.02 ... 1.4, tint: warm, foot: 0.85)
        }
        // The Islamic Museum's long plain building at the south end of the west wall.
        kit.stone.block(west.inward, x: 9 ... 54, y: court ... court + 7.5, z: 1 ... 17, tint: warm, foot: 0.8)
        kit.lead.gable(west.inward, x: 9 ... 54, y: court + 7.5, rise: 2.0, z: 0.5 ... 17.5, tint: warm)
        for i in 0 ..< 7 {
            let arch = Arch(centre: 14 + Float(i) * 6, width: 1.7, sill: court + 2.6, spring: court + 4.6, rise: 1.1)
            kit.paint.panel(west.inward, arch, z: 17.12, tint: dark)
        }

        // The court itself, in four pieces round the hole the stairs to the Marwani hall go down.
        func westX(_ z: Float) -> Float { northWest.x + (southWest.x - northWest.x) * (z - northWest.y) / (southWest.y - northWest.y) }
        func eastX(_ z: Float) -> Float { northEast.x + (southEast.x - northEast.x) * (z - northEast.y) / (southEast.y - northEast.y) }
        let a = marwaniZ.lowerBound, b = marwaniZ.upperBound
        for piece in [
            [northWest, northEast, simd_float2(eastX(a), a), simd_float2(westX(a), a)],
            [simd_float2(westX(a), a), simd_float2(marwaniX.lowerBound, a), simd_float2(marwaniX.lowerBound, b), simd_float2(westX(b), b)],
            [simd_float2(marwaniX.upperBound, a), simd_float2(eastX(a), a), simd_float2(eastX(b), b), simd_float2(marwaniX.upperBound, b)],
            [simd_float2(westX(b), b), simd_float2(eastX(b), b), southEast, southWest],
        ] {
            kit.court.level(piece, y: court, tint: simd_float4(0.84, 0.80, 0.735, 1), over: courtMap)
        }

        ground(kit)
    }

    /// Where a point of the court falls in the picture of its shadows (see `shadePicture`).
    private static func courtMap(_ p: simd_float2) -> simd_float2 { simd_float2((p.x + 165) / 330, (p.y + 250) / 500) }
    private static let platformRect = CGRect(x: -112, y: -97, width: 154, height: 169)
    private static func platformMap(_ p: simd_float2) -> simd_float2 { simd_float2((p.x + 112) / 154, (p.y + 97) / 169) }

    /// A covered walk built against a wall: pointed arches on the court side, a flat roof, deep shade within.
    /// `from` and `to` are measured along the wall as seen from the court.
    private static func portico(_ kit: Kit, _ f: Frame, from a: Float, to b: Float) {
        let depth: Float = 8, top = court + 7.2
        let bays = Int(((b - a) / 5.6).rounded())
        let pitch = (b - a) / Float(bays)
        let arches = (0 ..< bays).map {
            Arch(centre: a + (Float($0) + 0.5) * pitch, width: pitch - 1.5, sill: court, spring: court + 2.8, rise: 3.0)
        }
        let warm = simd_float4(1, 0.98, 0.95, 1)
        kit.stone.pierced(f, x: a ... b, y: court ... top, front: depth, back: depth - 1.0, arches, tint: warm, foot: 0.86, steps: 5, backFace: false)
        // The wall at the back of the shade, then the same wall seen from outside, then the roof.
        kit.stone.face(f, x: a ... b, y: court ... top, z: 1.2, tint: simd_float4(0.30, 0.27, 0.23, 1), foot: 0.7)
        kit.stone.block(f, x: a ... b, y: 16.4 ... top + 0.7, z: 0.02 ... 1.0, tint: warm, foot: 0.95)
        kit.stone.block(f, x: a ... b, y: top ... top + 0.7, z: depth - 0.8 ... depth + 0.25, tint: warm, foot: 1)
        kit.stone.level(f, x: a ... b, y: top + 0.1, z: 1.0 ... depth - 0.8, tint: simd_float4(0.80, 0.78, 0.74, 1))
        for x in [a, b] {
            let side = Frame(at: f.point(x, 0, 0), right: x == a ? f.out : -f.out)
            kit.stone.face(side, x: x == a ? 0 ... depth : -depth ... 0, y: court ... top, z: 0, tint: warm, foot: 0.86)
        }
    }

    /// The ground outside, a band round the walls that comes up to meet them where it is high and lies flat at
    /// its rim, where it has faded out: in a room it melts into the real floor.
    private static func ground(_ kit: Kit) {
        // Round the walls, with a fan of points at each corner.
        var ring: [(at: simd_float2, out: simd_float2)] = []
        for edge in [east, north, west, south] {
            let f = edge.outward, out = simd_float2(f.out.x, f.out.z)
            let pieces = Int(edge.length / 24)
            for i in 0 ... pieces {
                let p = f.point(edge.length * Float(i) / Float(pieces), 0, 0)
                ring.append((simd_float2(p.x, p.z), out))
            }
            let corner = edge.to, turn: Float = .pi / 2
            for i in 1 ..< 6 {
                let t = -turn * Float(i) / 6
                ring.append((corner, simd_float2(out.x * cos(t) - out.y * sin(t), out.x * sin(t) + out.y * cos(t))))
            }
        }
        ring.append(ring[0])
        let steps: [Float] = [0, 4, 10, 18, 27, 37, skirt]
        func point(_ i: Int, _ d: Float) -> simd_float3 {
            let p = ring[i].at + ring[i].out * d
            return simd_float3(p.x, groundHeight(ring[i].at.x, ring[i].at.y) * (1 - smooth(0, skirt * 0.86, d)) + 0.04, p.y)
        }
        var along: Float = 0
        let white = simd_float4(1, 1, 1, 1)
        for i in 0 ..< ring.count - 1 {
            let next = along + max(5, simd_length(ring[i + 1].at - ring[i].at))
            for j in 0 ..< steps.count - 1 {
                let v0 = steps[j] / skirt, v1 = steps[j + 1] / skirt
                kit.ground.quad(point(i, steps[j]), point(i + 1, steps[j]), point(i + 1, steps[j + 1]), point(i, steps[j + 1]), simd_float3(0, 1, 0),
                                uv: [simd_float2(along / 100, v0), simd_float2(next / 100, v0), simd_float2(next / 100, v1), simd_float2(along / 100, v1)],
                                tints: [white, white, white, white])
            }
            along = next
        }
    }

    // MARK: The gardens

    /// The beds, as x from, x to, z from, z to. Paths of paving run between them.
    private static let beds: [(Float, Float, Float, Float)] = [
        (58, 142, -208, -156), (58, 142, -147, -100), (58, 120, -90, -63), (58, 141, -54, -17),
        (58, 139, -3, 42), (58, 136, 51, 96), (58, 133, 105, 152),
        (-138, -90, -216, -162), (-138, -90, -152, -106), (-70, -44, -216, -162), (-70, -44, -152, -106),
        (-24, 48, -216, -162), (-24, 48, -152, -106), (4, 46, 90, 146),
    ]

    private struct Tree { let at: simd_float2; let tall: Bool; let size: Float }

    /// The middles of the low terraces in the south of the court.
    private static let terraces: [(Float, Float)] = [(-66, 122), (-66, 140), (-86, 118), (-86, 138), (-106, 128), (-4, 98), (-4, 118), (-4, 138), (56, 172), (36, 180), (56, 192), (-112, 196)]

    /// Olives in rows gone crooked, as old groves are, with cypresses along the paths.
    private static let trees: [Tree] = {
        var dice = Dice(7)
        var out: [Tree] = []
        for (x0, x1, z0, z1) in beds {
            let columns = max(2, Int((x1 - x0) / 13.5)), rows = max(2, Int((z1 - z0) / 14.5))
            for i in 0 ..< columns {
                for j in 0 ..< rows {
                    if dice.next() < 0.14 { continue }
                    let x = x0 + (Float(i) + 0.5 + (dice.next() - 0.5) * 0.55) * (x1 - x0) / Float(columns)
                    let z = z0 + (Float(j) + 0.5 + (dice.next() - 0.5) * 0.55) * (z1 - z0) / Float(rows)
                    out.append(Tree(at: simd_float2(x, z), tall: dice.next() < 0.24, size: 0.8 + dice.next() * 0.45))
                }
            }
        }
        for (x, z) in terraces { out.append(Tree(at: simd_float2(x + 1.2, z - 0.8), tall: false, size: 1.05)) }
        // A few that stand alone in the paving, west of the platform and round the fountain.
        for (x, z, tall) in [(Float(-124), Float(-70), true), (-126, -28, false), (-123, 62, true), (-120, 84, false), (-96, 92, false),
                             (-76, 88, false), (-92, 156, true), (-78, 164, false), (-112, 108, false), (-58, 84, true), (-100, 172, false),
                             (-122, 150, true), (14, 166, true), (14, 184, false), (72, 212, true), (56, 214, false), (36, 206, false), (126, 172, true), (126, 200, true)] {
            out.append(Tree(at: simd_float2(x, z), tall: tall, size: 0.95))
        }
        return out
    }()

    private static func gardens(_ kit: Kit) {
        var tone = Dice(9)
        for (x0, x1, z0, z1) in beds {
            let f = Frame(at: simd_float3(0, 0, 0), facing: 0)
            kit.stone.block(f, x: x0 ... x1, y: court ... court + 0.55, z: z0 ... z1, tint: simd_float4(0.92, 0.9, 0.86, 1), foot: 0.8, top: false)
            let i: Float = 0.6
            let dry = tone.next()
            kit.garden.level([simd_float2(x0 + i, z0 + i), simd_float2(x1 - i, z0 + i), simd_float2(x1 - i, z1 - i), simd_float2(x0 + i, z1 - i)],
                             y: court + 0.5, tint: simd_float4(0.86 + dry * 0.34, 0.92 + dry * 0.12, 0.92, 1), over: courtMap)
            // The kerb's top, four thin strips.
            let white = simd_float4(0.95, 0.93, 0.9, 1)
            for (a, b, c, d) in [(x0, x1, z0, z0 + i), (x0, x1, z1 - i, z1), (x0, x0 + i, z0 + i, z1 - i), (x1 - i, x1, z0 + i, z1 - i)] {
                kit.stone.level(f, x: a ... b, y: court + 0.55, z: c ... d, tint: white)
            }
        }
        // The low stone terraces (mastabas) where people sit to learn, in the shade of a tree.
        for (x, z) in terraces {
            let f = Frame(at: simd_float3(x, court, z), facing: 0)
            kit.stone.block(f, x: -5.5 ... 5.5, y: 0 ... 0.65, z: -5.5 ... 5.5, tint: simd_float4(0.98, 0.97, 0.94, 1), foot: 0.75)
        }
        var dice = Dice(21)
        let trunk = colour(0.34, 0.27, 0.20)
        for tree in trees {
            let foot = simd_float3(tree.at.x, court, tree.at.y)
            if tree.tall {
                let h = 13 * tree.size, r = 1.55 * tree.size
                let low = colour(0.09, 0.15, 0.09), high = colour(0.21, 0.32, 0.18)
                kit.paint.lathe(foot, sides: 7, [(0.3, 0), (0.3, 1.2), (r * 0.75, 1.6), (r, h * 0.28), (r * 0.82, h * 0.58), (r * 0.42, h * 0.85), (0, h)],
                                tints: [trunk, trunk, low, low, high, high, high], smooth: true)
            } else {
                let s = tree.size
                kit.paint.lathe(foot, sides: 5, [(0.5 * s, 0), (0.36 * s, 2.6 * s)], tints: [trunk, trunk], smooth: true)
                let low = colour(0.17, 0.21, 0.12), high = colour(0.41, 0.47, 0.30)
                let blobs = 3
                let turn = dice.next() * 6.28
                for k in 0 ..< blobs {
                    let t = turn + Float(k) * 2.09, out = 1.5 * s
                    let centre = foot + simd_float3(cos(t) * out, (3.7 + dice.next() * 1.1) * s, sin(t) * out)
                    kit.paint.blob(centre, simd_float3(2.35, 1.9, 2.35) * s * (0.85 + dice.next() * 0.35), low: low, high: high, &dice)
                }
            }
        }
        // Caper bushes grow out of the joints of the Buraq Wall.
        let green = colour(0.30, 0.38, 0.20), under = colour(0.14, 0.18, 0.10)
        for (z, y) in [(Float(138), Float(11.2)), (147, 9.4), (153, 12.0), (166, 10.4), (171, 12.3), (181, 9.0)] {
            let x = northWest.x + (southWest.x - northWest.x) * (z - northWest.y) / (southWest.y - northWest.y)
            kit.paint.blob(simd_float3(x - 0.2, y, z), simd_float3(0.7, 0.8, 1.0), low: under, high: green, &dice)
        }
    }

    // MARK: The platform

    private struct Stair { let at: simd_float2; let facing: Float; let width: Float; let arches: Int }
    /// The eight stairways: where each reaches the platform's edge, the way it goes down, and its arcade.
    private static let stairs: [Stair] = [
        Stair(at: simd_float2(axis, southEdge), facing: 0, width: 20, arches: 4),
        Stair(at: simd_float2(20, southEdge), facing: 0, width: 15, arches: 3),
        Stair(at: simd_float2(axis, northEdge), facing: 180, width: 16, arches: 3),
        Stair(at: simd_float2(-80, northEdge), facing: 180, width: 16, arches: 3),
        Stair(at: simd_float2(westEdge, -60), facing: 270, width: 17, arches: 4),
        Stair(at: simd_float2(westEdge, rockZ), facing: 270, width: 18, arches: 4),
        Stair(at: simd_float2(westEdge, 40), facing: 270, width: 15, arches: 3),
        Stair(at: simd_float2(eastEdge, rockZ), facing: 90, width: 20, arches: 4),
    ]

    private static func upperPlatform(_ kit: Kit) {
        let flat = Frame(at: simd_float3(0, 0, 0), facing: 0)
        let wall = simd_float4(1, 0.99, 0.96, 1)
        kit.stone.block(flat, x: westEdge ... eastEdge, y: court ... platform, z: northEdge ... southEdge, tint: wall, foot: 0.74, top: false)
        kit.platform.level([simd_float2(westEdge, northEdge), simd_float2(eastEdge, northEdge), simd_float2(eastEdge, southEdge), simd_float2(westEdge, southEdge)],
                           y: platform, tint: simd_float4(1.02, 1.03, 1.04, 1), over: platformMap)
        for stair in stairs {
            let f = Frame(at: simd_float3(stair.at.x, 0, stair.at.y), facing: stair.facing)
            let w = stair.width / 2, steps = 12, run: Float = 0.62
            for i in 0 ..< steps {
                let y = platform - Float(i + 1) * (platform - court) / Float(steps + 1)
                kit.stone.block(f, x: -w ... w, y: court ... y, z: Float(i) * run ... Float(i + 1) * run, tint: simd_float4(1.04, 1.03, 1.0, 1), foot: 0.62)
            }
            freeArcade(kit, Frame(at: f.point(0, platform, -1.6), facing: stair.facing), width: stair.width - 1, count: stair.arches)
        }
    }

    /// One of the free-standing arcades at the head of a stair: pointed arches on slender columns between two
    /// piers. In Arabic they are the mawazin, the scales. The frame is its middle, on the ground.
    private static func freeArcade(_ kit: Kit, _ f: Frame, width: Float, count: Int) {
        let half = width / 2, pier: Float = 1.7, spring: Float = 4.5, top: Float = 7.7, depth: Float = 0.62
        let tint = simd_float4(1.05, 1.03, 0.99, 1)
        let pitch = (width - pier * 2 + 0.8) / Float(count)
        let first = -half + pier - 0.4
        let arches = (0 ..< count).map {
            Arch(centre: first + (Float($0) + 0.5) * pitch, width: pitch - 0.8, sill: spring, spring: spring, rise: (pitch - 0.8) * 0.62)
        }
        kit.stone.pierced(f, x: -half ... half, y: spring ... top, front: depth, back: -depth, arches, tint: tint, foot: 0.92, steps: 9)
        for side in [Float(-1), 1] {
            let x = side * (half - pier / 2)
            kit.stone.block(f, x: x - pier / 2 ... x + pier / 2, y: 0 ... spring, z: -depth ... depth, tint: tint, foot: 0.78)
            kit.stone.block(f, x: x - pier / 2 - 0.12 ... x + pier / 2 + 0.12, y: spring - 0.35 ... spring, z: -depth - 0.12 ... depth + 0.12, tint: tint, foot: 0.9)
        }
        // The cornice, and a low coping over it.
        kit.stone.block(f, x: -half - 0.3 ... half + 0.3, y: top ... top + 0.4, z: -depth - 0.3 ... depth + 0.3, tint: tint * simd_float4(1.04, 1.04, 1.04, 1), foot: 0.8, bottom: true)
        kit.stone.block(f, x: -half ... half, y: top + 0.4 ... top + 0.85, z: -depth + 0.1 ... depth - 0.1, tint: tint, foot: 1)
        for i in 1 ..< count {
            column(kit, f.point(first + Float(i) * pitch, 0, 0), height: spring, radius: 0.31, tint: i % 2 == 0 ? marble : greyMarble)
        }
    }

    /// A column with its base and capital.
    private static func column(_ kit: Kit, _ foot: simd_float3, height h: Float, radius r: Float, tint: simd_float4, sides: Int = 9) {
        let stone = colour(0.68, 0.62, 0.52)
        kit.paint.lathe(foot, sides: 4, [(r * 2.0, 0), (r * 2.0, h * 0.06)], tints: [stone, stone], caps: true)
        kit.paint.lathe(foot, sides: sides, [(r * 1.35, h * 0.06), (r, h * 0.11), (r * 0.9, h * 0.84), (r * 1.1, h * 0.86), (r * 1.7, h * 0.95)],
                        tints: [stone, tint, tint, stone, stone], smooth: true)
        kit.paint.lathe(foot, sides: 4, [(r * 2.5, h * 0.95), (r * 2.5, h)], tints: [stone, stone], caps: true)
    }

    // MARK: The Dome of the Rock

    /// Its measures: half the distance between facing walls, the length of a wall, and the heights.
    private static let rockApothem: Float = 24.14
    private static let rockSide: Float = 20
    private static let rockWall: Float = 12.2
    private static let drumRadius: Float = 10.2
    private static let drumFoot: Float = 12.9, drumTop: Float = 19.9
    /// Seven bays on each wall, from the middle of one to the middle of the next, and how wide each is.
    private static let bayPitch: Float = 2.74, bayWidth: Float = 2.14
    private static let baySill: Float = 0.75, baySpring: Float = 8.25
    /// Where the marble stops and the tile starts.
    private static let marbleTop: Float = 5.5

    private static func domeOfRock(_ kit: Kit) {
        let centre = simd_float3(axis, platform, rockZ)
        let white = simd_float4(1, 1, 1, 1)
        // Two broad steps it stands on.
        let step = colour(0.62, 0.60, 0.56)
        let corner = 1 / cos(Float.pi / 8)
        kit.paint.lathe(centre, sides: 8, [((rockApothem + 1.7) * corner, 0), ((rockApothem + 1.7) * corner, 0.18), ((rockApothem + 0.9) * corner, 0.18),
                                           ((rockApothem + 0.9) * corner, 0.36), ((rockApothem - 0.5) * corner, 0.36)],
                        tints: Array(repeating: step, count: 5))

        for k in 0 ..< 8 {
            let facing = Float(k) * 45
            let base = Frame(at: centre, facing: facing)
            let f = Frame(at: base.point(0, 0, rockApothem), facing: facing)
            let half = rockSide / 2
            let picture: Mesh.Mapping = { x, y in simd_float2((x + 10) / 20, 1 - y / 12.2) }
            // The wall's skin with its seven tall bays cut in it, and the same picture again at the back of them.
            let bays = (-3 ... 3).map { Arch(centre: Float($0) * bayPitch, width: bayWidth, sill: baySill, spring: baySpring, rise: bayWidth / 2) }
            kit.tile.pierced(f, x: -half ... half, y: 0 ... rockWall, front: 0, back: -0.42, bays, tint: white, foot: 0.88, steps: 9, backFace: false, closed: false, map: picture)
            for bay in bays {
                kit.tile.panel(f, bay, z: -0.42, tint: simd_float4(0.90, 0.90, 0.92, 1), steps: 9, map: picture)
            }
            if k % 2 == 0 { rockPorch(kit, f, isSouth: k == 0) }
        }

        // The parapet's top and its inner face, then the low lead roof running up to the drum.
        let pale = colour(0.61, 0.61, 0.60)
        kit.paint.lathe(centre, sides: 8, [(rockApothem * corner + 0.14, rockWall - 0.02), (rockApothem * corner + 0.14, rockWall + 0.16), ((rockApothem - 0.9) * corner, rockWall + 0.16), ((rockApothem - 0.9) * corner, 11)],
                        tints: [pale, pale, pale, pale.shaded(0.6)])
        let around = 64
        for i in 0 ..< around {
            let a0 = Float(i) / Float(around) * 2 * .pi, a1 = Float(i + 1) / Float(around) * 2 * .pi
            func outer(_ a: Float) -> simd_float3 {
                let turn = (a / (.pi / 4)).rounded() * (.pi / 4)
                let r = (rockApothem - 0.9) / cos(a - turn)
                return centre + simd_float3(sin(a) * r, 11.1, cos(a) * r)
            }
            func inner(_ a: Float) -> simd_float3 { centre + simd_float3(sin(a) * drumRadius, drumFoot + 0.03, cos(a) * drumRadius) }
            let mid = (a0 + a1) / 2
            let normal = simd_normalize(simd_float3(sin(mid) * 0.17, 1, cos(mid) * 0.17))
            let u0 = Float(i) / 2, u1 = Float(i + 1) / 2
            kit.lead.quad(outer(a0), outer(a1), inner(a1), inner(a0), normal,
                          uv: [simd_float2(u0, 3), simd_float2(u1, 3), simd_float2(u1, 0), simd_float2(u0, 0)],
                          tints: [white.shaded(0.72), white.shaded(0.72), white.shaded(0.8), white.shaded(0.8)])
        }

        // The drum, its picture four times round, and the ring the dome sits in.
        kit.drum.lathe(centre, sides: 72, [(drumRadius, drumFoot), (drumRadius, drumTop)], tints: [white.shaded(0.8), white], smooth: true, turns: 4)
        kit.paint.lathe(centre, sides: 72, [(drumRadius, drumTop - 0.02), (drumRadius + 0.32, drumTop + 0.1), (drumRadius + 0.32, drumTop + 0.42), (drumRadius - 0.35, drumTop + 0.55)],
                        tints: [pale.shaded(0.8), pale, pale, pale], around: true)

        // The dome: a little wider above its foot than at it, and drawn up to a slight point.
        var profile: [(Float, Float)] = []
        let rings = 30
        for i in 0 ... rings {
            let a = (-14 + 104 * Float(i) / Float(rings)) * .pi / 180
            let lift = max(0, (a * 180 / .pi - 52) / 38)
            profile.append((10.12 * cos(a) * (1 - 0.02 * lift), drumTop + 2.75 + 9.2 * sin(a) + 0.65 * lift * lift))
        }
        profile[rings].0 = 0
        let gold = simd_float4(1, 1, 1, 1)
        kit.gold.lathe(centre, sides: 96, profile, tints: profile.enumerated().map { gold.shaded($0.offset < 3 ? 0.72 + 0.09 * Float($0.offset) : 1) }, smooth: true, turns: 12)
        finial(kit, centre + simd_float3(0, drumTop + 12.45, 0), height: 3.1)
    }

    /// The gold spike on a dome: balls threaded on a rod and a crescent bent almost to a full ring at the top.
    /// It is turned so that whoever looks through the ring looks along the line to the south, the way of prayer.
    private static func finial(_ kit: Kit, _ foot: simd_float3, height h: Float) {
        let g = simd_float4(1, 1, 1, 1)
        let s = h / 3.3
        let shape: [(Float, Float)] = [(0.62, -0.12), (0.34, 0.1), (0.13, 0.22), (0.12, 0.4), (0.36, 0.66), (0.12, 0.92), (0.10, 1.05), (0.26, 1.26), (0.08, 1.48), (0.06, 1.7), (0.16, 1.84), (0.05, 1.98), (0.045, 2.2)]
        kit.gold.lathe(foot, sides: 14, shape.map { ($0.0 * s, $0.1 * s) }, tints: Array(repeating: g, count: shape.count), smooth: true, plain: true)
        // The crescent: thick below, its two points nearly meeting above.
        let ring: Float = 0.5 * s, pieces = 26
        let middle = foot + simd_float3(0, 2.7 * s, 0)
        func spine(_ i: Int) -> (simd_float3, simd_float3, Float) {
            let t = (-90 + 336 * (Float(i) / Float(pieces) - 0.5)) * .pi / 180
            let out = simd_float3(cos(t), sin(t), 0)
            return (middle + out * ring, out, (0.03 + 0.10 * pow(cos((Float(i) / Float(pieces) - 0.5) * .pi), 1.2)) * s)
        }
        for i in 0 ..< pieces {
            let (p, pOut, pr) = spine(i), (q, qOut, qr) = spine(i + 1)
            for j in 0 ..< 6 {
                let a0 = Float(j) / 6 * 2 * .pi, a1 = Float(j + 1) / 6 * 2 * .pi
                let z = simd_float3(0, 0, 1)
                let n = simd_normalize(pOut * cos((a0 + a1) / 2) + z * sin((a0 + a1) / 2))
                let still = simd_float2(0.04, 0.5)
                kit.gold.quad(p + (pOut * cos(a0) + z * sin(a0) * 0.6) * pr, p + (pOut * cos(a1) + z * sin(a1) * 0.6) * pr,
                              q + (qOut * cos(a1) + z * sin(a1) * 0.6) * qr, q + (qOut * cos(a0) + z * sin(a0) * 0.6) * qr, n,
                              uv: [still, still, still, still], tints: [g, g, g, g])
            }
        }
    }

    /// The porch over one of the four doors: marble columns either side, a flat roof on them and a round vault
    /// over the way in. The one on the south, the side of the Qibli hall, is the longest.
    private static func rockPorch(_ kit: Kit, _ f: Frame, isSouth: Bool) {
        let half: Float = isSouth ? 7.6 : 3.7, out: Float = 3.0, beam: Float = 4.5
        let stone = colour(0.66, 0.645, 0.61)
        // The door, in its frame.
        kit.paint.block(f, x: -1.75 ... 1.75, y: 0 ... 5.3, z: -0.3 ... 0.2, tint: stone, foot: 0.8)
        kit.paint.block(f, x: -1.3 ... 1.3, y: 0.36 ... 4.5, z: 0 ... 0.32, tint: colour(0.20, 0.24, 0.20), foot: 0.8)
        kit.gold.block(f, x: -0.06 ... 0.06, y: 0.4 ... 4.5, z: 0 ... 0.40, tint: simd_float4(0.8, 0.8, 0.8, 1), foot: 1)
        // The columns along the front.
        var xs: [Float] = [1.95, 3.3]
        if isSouth { xs += [5.2, 7.1] }
        for x in xs {
            for side in [Float(-1), 1] {
                column(kit, f.point(side * x, 0, out - 0.35), height: beam, radius: 0.26, tint: x == 1.95 ? greenMarble : marble)
            }
        }
        // The roof on them, either side of the vault, and the shade under it.
        for side in [Float(-1), 1] {
            let xr = side < 0 ? -half ... -1.6 : 1.6 ... half
            kit.paint.block(f, x: xr, y: beam ... beam + 0.75, z: -0.1 ... out, tint: stone, foot: 0.85, bottom: true)
            kit.lead.block(f, x: xr, y: beam + 0.75 ... beam + 0.9, z: -0.1 ... out + 0.15, tint: simd_float4(1, 1, 1, 1), foot: 1)
        }
        // The vault: lead over it, its arched front, and the hollow under it.
        let steps = 9
        let outer = Arch(centre: 0, width: 4.3, sill: beam, spring: beam, rise: 2.15).curve(steps: steps)
        let inner = Arch(centre: 0, width: 3.2, sill: beam, spring: beam, rise: 1.6).curve(steps: steps)
        let lead = simd_float4(1, 1, 1, 1), still = [simd_float2](repeating: .zero, count: 4)
        for i in 0 ..< steps * 2 {
            let a = outer[i], b = outer[i + 1], c = inner[i + 1], d = inner[i]
            let middle = (a + b) / 2 - simd_float2(0, beam)
            let up = simd_normalize(f.right * middle.x + simd_float3(0, middle.y, 0))
            let t0 = Float(i) * 0.09, t1 = Float(i + 1) * 0.09
            kit.lead.quad(f.point(a.x, a.y, -0.1), f.point(b.x, b.y, -0.1), f.point(b.x, b.y, out + 0.1), f.point(a.x, a.y, out + 0.1), up,
                          uv: [simd_float2(0, t0), simd_float2(0, t1), simd_float2(0.8, t1), simd_float2(0.8, t0)], tints: [lead, lead, lead, lead])
            kit.paint.quad(f.point(a.x, a.y, out), f.point(b.x, b.y, out), f.point(c.x, c.y, out), f.point(d.x, d.y, out), f.out, uv: still, tints: [stone, stone, stone, stone])
            let near = stone.shaded(0.8), far = stone.shaded(0.45)
            kit.paint.quad(f.point(d.x, d.y, out), f.point(c.x, c.y, out), f.point(c.x, c.y, 0), f.point(d.x, d.y, 0), -up, uv: still, tints: [near, near, far, far])
        }
    }

    // MARK: The smaller domes

    /// An open pavilion on columns: arches from one to the next, a lead skirt, a drum and a dome.
    private static func pavilion(_ kit: Kit, _ centre: simd_float3, sides: Int, apothem r: Float, columnHeight h: Float, top: Float,
                                 drum: Float, drumSides: Int, drumTop: Float, dome: Float, tiled: Bool) {
        let side = 2 * r * tan(.pi / Float(sides)), corner = 1 / cos(Float.pi / Float(sides))
        let tint = simd_float4(1.04, 1.02, 0.98, 1)
        for k in 0 ..< sides {
            let facing = Float(k) * 360 / Float(sides)
            let base = Frame(at: centre, facing: facing)
            let f = Frame(at: base.point(0, 0, r), facing: facing)
            let arch = Arch(centre: 0, width: side - 0.5, sill: h, spring: h, rise: max((side - 0.5) / 2, min((side - 0.5) * 0.6, top - h - 0.35)))
            kit.stone.pierced(f, x: -side / 2 ... side / 2, y: h ... top, front: 0, back: -0.5, [arch], tint: tint, foot: 0.9, steps: 6, closed: false)
            column(kit, base.point(side / 2, 0, r - 0.25), height: h, radius: 0.2, tint: k % 2 == 0 ? marble : greyMarble, sides: 7)
        }
        kit.stone.lathe(centre, sides: sides, [((r + 0.02) * corner, top), ((r + 0.4) * corner, top + 0.12), ((r + 0.4) * corner, top + 0.42)], tints: [tint.shaded(0.8), tint, tint])
        let grey = simd_float4(1, 1, 1, 1)
        kit.lead.lathe(centre, sides: sides, [((r + 0.4) * corner, top + 0.42), (drum, (top + drumTop) / 2 + 0.1)], tints: [grey, grey.shaded(0.85)], turns: Float(sides))
        let drumCorner = 1 / cos(Float.pi / Float(drumSides))
        let foot = (top + drumTop) / 2 - 0.1
        if tiled {
            // The drum of the Dome of the Chain is tiled like the walls of its great neighbour.
            for k in 0 ..< drumSides {
                let facing = Float(k) * 360 / Float(drumSides)
                let base = Frame(at: centre, facing: facing)
                let w = drum * tan(.pi / Float(drumSides))
                let f = Frame(at: base.point(0, 0, drum), facing: facing)
                kit.tile.face(f, x: -w ... w, y: foot ... drumTop, z: 0, tint: grey, foot: 0.9) { x, y in
                    simd_float2(0.5 + x / 20, 0.205 - (y - drumTop) / 12.2 * 0.75)
                }
            }
        } else {
            kit.stone.lathe(centre, sides: drumSides, [(drum * drumCorner, foot), (drum * drumCorner, drumTop)], tints: [tint.shaded(0.85), tint])
        }
        kit.stone.lathe(centre, sides: drumSides, [(drum * drumCorner + 0.02, drumTop - 0.05), (drum * drumCorner + 0.25, drumTop + 0.05), (drum * drumCorner + 0.25, drumTop + 0.25), (dome * 0.9, drumTop + 0.35)], tints: [tint, tint, tint, tint])
        leadDome(kit, centre + simd_float3(0, drumTop + 0.25, 0), radius: dome, height: dome * 1.12, sides: 28, turns: 8)
    }

    /// A lead-grey dome, a little pointed, with a short finial.
    private static func leadDome(_ kit: Kit, _ foot: simd_float3, radius r: Float, height h: Float, sides: Int, turns: Float, tint: simd_float4 = simd_float4(1, 1, 1, 1)) {
        var profile: [(Float, Float)] = []
        let rings = sides > 40 ? 18 : 10
        for i in 0 ... rings {
            let a = Float(i) / Float(rings) * .pi / 2
            let lift = max(0, (a - 0.95) / 0.62)
            profile.append((r * cos(a), h * (0.94 * sin(a) + 0.06 * lift * lift)))
        }
        profile[rings].0 = 0
        kit.lead.lathe(foot, sides: sides, profile, tints: profile.map { tint.shaded(0.82 + 0.18 * min(1, $0.1 / (h * 0.4))) }, smooth: true, turns: turns)
        finial(kit, foot + simd_float3(0, h, 0), height: max(1.0, r * 0.30))
    }

    /// The Dome of the Chain: no walls, eleven columns outside and six within, a six-sided drum.
    private static func domeOfChain(_ kit: Kit) {
        let centre = simd_float3(0, platform, rockZ)
        kit.paint.lathe(centre, sides: 11, [(7.9, 0), (7.9, 0.25), (0, 0.25)], tints: Array(repeating: colour(0.62, 0.60, 0.56), count: 3))
        pavilion(kit, centre + simd_float3(0, 0.25, 0), sides: 11, apothem: 6.75, columnHeight: 3.5, top: 5.9, drum: 3.1, drumSides: 6, drumTop: 8.6, dome: 3.15, tiled: true)
        for k in 0 ..< 6 {
            let t = (Float(k) + 0.5) / 6 * 2 * .pi
            column(kit, centre + simd_float3(sin(t) * 3.2, 0.25, cos(t) * 3.2), height: 5.2, radius: 0.24, tint: greenMarble, sides: 7)
        }
        kit.paint.lathe(centre, sides: 6, [(3.55, 5.4), (3.55, 6.6)], tints: [colour(0.45, 0.40, 0.33), colour(0.35, 0.31, 0.26)])
    }

    /// Three small domes north-west of the Dome of the Rock (the Dome of the Ascension is the closed one), and
    /// the domed fountain house of Qaitbay in the court west of the platform.
    private static func smallDomes(_ kit: Kit) {
        let tint = simd_float4(1.04, 1.02, 0.98, 1)
        let ascension = simd_float3(-71, platform, -40)
        kit.stone.lathe(ascension, sides: 8, [(4.5, 0), (4.5, 0.3), (3.9, 0.3), (3.9, 4.6), (4.25, 4.7), (4.25, 5.1), (2.6, 5.5), (2.6, 6.6), (2.85, 6.7), (2.7, 6.9)],
                        tints: [tint, tint, tint.shaded(0.8), tint, tint, tint, tint, tint, tint, tint])
        for k in 0 ..< 8 {
            let base = Frame(at: ascension, facing: Float(k) * 45)
            kit.paint.panel(base, Arch(centre: 0, width: 1.7, sill: 0.8, spring: 2.8, rise: 1.0), z: 3.72, tint: colour(0.74, 0.72, 0.68))
        }
        leadDome(kit, ascension + simd_float3(0, 6.9, 0), radius: 2.6, height: 2.7, sides: 24, turns: 8)
        pavilion(kit, simd_float3(-62, platform, -50), sides: 8, apothem: 2.3, columnHeight: 2.6, top: 4.1, drum: 1.8, drumSides: 8, drumTop: 5.1, dome: 1.85, tiled: false)
        pavilion(kit, simd_float3(-60, platform, -78), sides: 8, apothem: 2.5, columnHeight: 2.8, top: 4.4, drum: 1.95, drumSides: 8, drumTop: 5.3, dome: 2.0, tiled: false)

        let qaitbay = simd_float3(-126, court, 26)
        kit.stone.lathe(qaitbay, sides: 4, [(3.9, 0), (3.9, 6.4), (4.2, 6.5), (4.2, 6.9), (3.2, 6.9)], tints: [tint.shaded(0.78), tint, tint, tint, tint])
        kit.stone.lathe(qaitbay, sides: 8, [(2.7, 6.9), (2.7, 8.0), (2.4, 8.0), (2.4, 9.0), (2.6, 9.1)], tints: Array(repeating: tint, count: 5))
        // Its dome is carved stone, unlike the others.
        kit.stone.lathe(qaitbay, sides: 20, [(2.25, 9.0), (2.35, 9.7), (2.15, 10.7), (1.6, 11.7), (0.8, 12.5), (0, 13.0)], tints: Array(repeating: tint, count: 6), smooth: true)
        for k in 0 ..< 4 {
            kit.paint.panel(Frame(at: qaitbay, facing: Float(k) * 90), Arch(centre: 0, width: 1.5, sill: 1.6, spring: 3.6, rise: 0.8), z: 2.86, tint: dark)
        }
    }

    // MARK: The Qibli prayer hall

    private static func qibliHall(_ kit: Kit) {
        let stone = simd_float4(1, 0.99, 0.97, 1), lead = simd_float4(1, 1, 1, 1)
        let front: Float = 157, porchBack: Float = 166.5, back: Float = 239.3
        let wall = court + 12
        let f = Frame(at: simd_float3(axis, 0, 0), facing: 0)
        let half: Float = 28

        // The long side walls, with a row of windows set back in them.
        for facing in [Float(90), 270] {
            let g = Frame(at: simd_float3(axis + (facing == 90 ? half : -half), 0, (porchBack + back) / 2), facing: facing)
            let length = back - porchBack
            let windows = (0 ..< 9).map { Arch(centre: (Float($0) - 4) * 7.4, width: 2.5, sill: court + 4.6, spring: court + 7.7, rise: 1.5) }
            kit.stone.pierced(g, x: -length / 2 ... length / 2, y: court ... wall, front: 0, back: -0.7, windows, tint: stone, foot: 0.76, steps: 6, backFace: false)
            for window in windows { kit.paint.panel(g, window, z: -0.7, tint: dark) }
            // Buttresses between them.
            for i in 0 ..< 8 {
                let x = (Float(i) - 3.5) * 7.4
                kit.stone.block(g, x: x - 0.8 ... x + 0.8, y: court ... wall - 1.6, z: 0 ... 0.9, tint: stone, foot: 0.76)
            }
            kit.stone.block(g, x: -length / 2 ... length / 2, y: wall ... wall + 0.9, z: -0.8 ... 0.25, tint: stone, foot: 1)
        }
        // The south wall stands on the enclosure's own.
        kit.stone.block(f, x: -half ... half, y: court ... wall + 0.9, z: back - 0.9 ... back, tint: stone, foot: 0.85)
        for i in -3 ... 3 where i != 0 {
            kit.paint.panel(Frame(at: simd_float3(axis, 0, back), facing: 0), Arch(centre: Float(i) * 7.4, width: 2.2, sill: court + 5.4, spring: court + 8, rise: 1.3), z: 0.12, tint: dark)
        }

        // The roofs: a high pitched one over the nave, a low one each side of it.
        let nave: Float = 7.4, crossing: ClosedRange<Float> = 212 ... 232, naveTop = court + 17
        for side in [Float(-1), 1] {
            let xr = side < 0 ? -half + 0.8 ... -nave : nave ... half - 0.8
            kit.lead.gable(Frame(at: simd_float3(axis, 0, 0), facing: 0), x: xr, y: wall + 0.35, rise: 1.9, z: porchBack ... back - 0.9, tint: lead.shaded(0.88), alongZ: true)
            for (z, isNorth) in [(porchBack, true), (back - 0.9, false)] {
                kit.stone.gableEnd(f, x: xr, y: wall + 0.35, rise: 1.9, z: z, facingBack: isNorth, tint: stone)
            }
            // The nave's own wall over them, with its small windows.
            let g = Frame(at: simd_float3(axis + side * nave, 0, (porchBack + 212) / 2), facing: side < 0 ? 270 : 90)
            let length = 212 - porchBack
            let windows = (0 ..< 7).map { Arch(centre: (Float($0) - 3) * 6, width: 1.7, sill: wall + 2.1, spring: wall + 3.2, rise: 0.95) }
            kit.stone.pierced(g, x: -length / 2 ... length / 2, y: wall ... naveTop, front: 0, back: -0.5, windows, tint: stone, foot: 0.85, steps: 5, backFace: false)
            for window in windows { kit.paint.panel(g, window, z: -0.5, tint: dark) }
            // The arms either side of the dome.
            let arm = side < 0 ? -half + 3 ... -nave : nave ... half - 3
            kit.stone.block(f, x: arm, y: wall ... wall + 2.6, z: 215 ... 229, tint: stone, foot: 0.9)
            kit.lead.gable(f, x: arm, y: wall + 2.6, rise: 2.3, z: 214.6 ... 229.4, tint: lead)
        }
        kit.lead.gable(f, x: -nave - 0.5 ... nave + 0.5, y: naveTop, rise: 3.5, z: porchBack - 0.4 ... crossing.lowerBound, tint: lead, alongZ: true)
        kit.stone.gableEnd(f, x: -nave ... nave, y: naveTop, rise: 3.3, z: porchBack, facingBack: true, tint: stone)
        // The short end of the nave between the dome and the south wall, lower than the rest.
        kit.stone.block(f, x: -nave ... nave, y: wall - 0.5 ... wall + 2.4, z: 230 ... back - 0.5, tint: stone, foot: 0.9)
        kit.lead.gable(f, x: -nave - 0.3 ... nave + 0.3, y: wall + 2.4, rise: 2.2, z: 230 ... back - 0.2, tint: lead, alongZ: true)
        kit.stone.face(Frame(at: simd_float3(axis, 0, porchBack), facing: 180), x: -nave ... nave, y: wall ... naveTop, z: 0, tint: stone, foot: 0.9)
        for x in [Float(-3.6), 0, 3.6] {
            kit.paint.panel(Frame(at: simd_float3(axis, 0, porchBack), facing: 180), Arch(centre: x, width: 1.7, sill: wall + 2.4, spring: wall + 4.2, rise: x == 0 ? 1.6 : 1), z: 0.12, tint: dark)
        }

        // The dome near the south end: a square base, a round drum with windows, and the dome in dark lead.
        let middle = simd_float3(axis, 0, (crossing.lowerBound + crossing.upperBound) / 2)
        kit.stone.block(f, x: -8.4 ... 8.4, y: wall ... naveTop + 0.6, z: 213.6 ... 230.4, tint: stone, foot: 0.85)
        kit.stone.lathe(middle, sides: 8, [(8.6, naveTop + 0.6), (8.2, naveTop + 1.3), (6.6, naveTop + 1.5)], tints: [stone, stone, stone])
        kit.stone.lathe(middle, sides: 48, [(6.25, naveTop + 1.2), (6.25, court + 20.6), (6.6, court + 20.75), (6.6, court + 21.1), (5.9, court + 21.2)], tints: [stone.shaded(0.85), stone, stone, stone, stone], around: true)
        for k in 0 ..< 16 {
            kit.paint.panel(Frame(at: middle, facing: Float(k) * 22.5), Arch(centre: 0, width: 1.1, sill: court + 18.6, spring: court + 19.5, rise: 0.6), z: 6.32, tint: dark)
        }
        leadDome(kit, middle + simd_float3(0, court + 21.1, 0), radius: 6.05, height: 6.5, sides: 56, turns: 12, tint: simd_float4(0.80, 0.81, 0.83, 1))

        // The porch: seven pointed arches, the middle one taller, under a raised middle.
        let porch = Frame(at: simd_float3(axis, 0, front), facing: 180)
        let depth = porchBack - front, porchTop = court + 12.4
        var arches = [Arch(centre: 0, width: 8.2, sill: court, spring: court + 4.65, rise: 6.4)]
        for i in 0 ..< 3 {
            for side in [Float(-1), 1] {
                arches.append(Arch(centre: side * (9.2 + Float(i) * 7.3), width: 5.3, sill: court, spring: court + 4.6, rise: 4.0))
            }
        }
        arches.sort { $0.centre < $1.centre }
        kit.stone.pierced(porch, x: -half ... half, y: court ... porchTop, front: 0, back: -1.6, arches, tint: stone * simd_float4(1.04, 1.04, 1.04, 1), foot: 0.86, steps: 10, backFace: false)
        kit.stone.block(porch, x: -half - 0.3 ... half + 0.3, y: porchTop ... porchTop + 0.5, z: -1.2 ... 0.35, tint: stone, foot: 0.85)
        kit.stone.block(porch, x: -5.9 ... 5.9, y: porchTop + 0.5 ... porchTop + 2.6, z: -1.5 ... 0.12, tint: stone, foot: 0.95)
        let merlons = 31
        for i in 0 ..< merlons {
            let x = (Float(i) - Float(merlons - 1) / 2) * 1.8
            let y = abs(x) < 6 ? porchTop + 2.6 : porchTop + 0.5
            kit.stone.block(porch, x: x - 0.5 ... x + 0.5, y: y ... y + 0.95, z: -0.7 ... 0.1, tint: stone, foot: 1)
        }
        // A moulding round each pier, where the arches spring.
        for (x, w) in [(Float(-27.2), Float(1.7)), (-20.15, 2.2), (-12.85, 2.2), (-5.33, 2.65), (5.33, 2.65), (12.85, 2.2), (20.15, 2.2), (27.2, 1.7)] {
            kit.stone.block(porch, x: x - w / 2 ... x + w / 2, y: court + 4.3 ... court + 4.65, z: -1.7 ... 0.16, tint: stone, foot: 0.8, bottom: true)
        }
        for side in [Float(-1), 1] {
            let g = Frame(at: porch.point(side * half, 0, -depth / 2), facing: 180 - side * 90)
            let arch = Arch(centre: 0, width: 5, sill: court, spring: court + 4.6, rise: 3.2)
            kit.stone.pierced(g, x: -depth / 2 ... depth / 2, y: court ... porchTop, front: 0, back: -1.2, [arch], tint: stone, foot: 0.8, steps: 8, backFace: false)
        }
        kit.lead.level(f, x: -half ... half, y: porchTop + 0.1, z: front + 1.2 ... porchBack, tint: lead.shaded(0.8))
        // The shaded wall inside it, with a door behind each arch.
        let inner = Frame(at: simd_float3(axis, 0, porchBack - 0.2), facing: 180)
        kit.stone.face(inner, x: -half ... half, y: court ... porchTop, z: 0, tint: simd_float4(0.40, 0.36, 0.31, 1), foot: 0.8)
        for arch in arches {
            kit.paint.panel(inner, Arch(centre: arch.centre, width: arch.width * 0.5, sill: court, spring: court + 3.6, rise: arch.width * 0.3), z: 0.14, tint: colour(0.10, 0.10, 0.09))
        }

        // The wings along the south wall.
        for (x, z, h) in [(Float(-132) ... Float(-62), Float(223) ... Float(240), Float(8)), (Float(-6) ... Float(34), Float(224) ... Float(238.6), Float(7))] {
            let flat = Frame(at: simd_float3(0, 0, 0), facing: 0)
            kit.stone.block(flat, x: x, y: court ... court + h, z: z, tint: stone, foot: 0.78)
            kit.lead.gable(flat, x: x, y: court + h, rise: 2.2, z: z.lowerBound - 0.4 ... z.upperBound + 0.2, tint: lead.shaded(0.92))
            let count = Int((x.upperBound - x.lowerBound) / 7)
            for i in 0 ..< count {
                let at = x.lowerBound + (Float(i) + 0.5) * (x.upperBound - x.lowerBound) / Float(count)
                kit.paint.panel(Frame(at: simd_float3(at, 0, z.lowerBound), facing: 180), Arch(centre: 0, width: 2, sill: court + 2.4, spring: court + 4.4, rise: 1.3), z: 0.12, tint: dark)
            }
        }
    }

    // MARK: In the court

    /// Al-Kas, the fountain for wudu: a round basin behind a low rail, with stone seats and taps round it.
    private static func fountain(_ kit: Kit) {
        let centre = simd_float3(axis, court, 118)
        let stone = simd_float4(1.06, 1.05, 1.02, 1)
        kit.stone.lathe(centre, sides: 40, [(8.4, 0), (8.4, 0.22), (5.6, 0.22)], tints: [stone, stone, stone.shaded(0.85)], around: true)
        kit.stone.lathe(centre, sides: 32, [(4.0, 0.2), (4.0, 1.5), (4.2, 1.55), (4.2, 1.8), (3.7, 1.8), (3.7, 1.3)], tints: [stone.shaded(0.75), stone, stone, stone, stone, stone.shaded(0.7)], around: true)
        let water = colour(0.20, 0.42, 0.46)
        kit.paint.lathe(centre, sides: 32, [(3.7, 1.45), (0, 1.45)], tints: [water, water], around: true)
        kit.stone.lathe(centre, sides: 16, [(0.5, 1.4), (0.4, 2.3), (1.5, 2.6), (1.5, 2.8), (0.3, 2.75), (0.25, 3.4), (0, 3.7)], tints: Array(repeating: stone, count: 7), smooth: true)
        let iron = colour(0.24, 0.28, 0.25)
        for k in 0 ..< 24 {
            let t = Float(k) / 24 * 2 * .pi, d = simd_float3(sin(t), 0, cos(t))
            kit.paint.lathe(centre + d * 3.95, sides: 4, [(0.05, 1.8), (0.05, 2.9)], tints: [iron, iron])
            kit.stone.lathe(centre + d * 6.1, sides: 6, [(0.34, 0.2), (0.38, 0.7), (0, 0.7)], tints: [stone.shaded(0.8), stone, stone])
        }
        kit.paint.lathe(centre, sides: 32, [(4.02, 2.82), (4.02, 2.98), (3.88, 2.98)], tints: [iron, iron, iron], around: true)
    }

    /// The broad stairs down to the Marwani prayer hall, going down to the south to a wall of arches.
    private static func marwaniStairs(_ kit: Kit) {
        let x = marwaniX, z = marwaniZ
        let depth: Float = 8.4, foot = court - depth, flight: Float = 24
        let stone = simd_float4(1, 0.99, 0.96, 1)
        let steps = 18
        let flat = Frame(at: simd_float3(0, 0, 0), facing: 0)
        for i in 0 ..< steps {
            let y = court - Float(i + 1) * depth / Float(steps)
            let z0 = z.lowerBound + Float(i) * flight / Float(steps), z1 = z.lowerBound + Float(i + 1) * flight / Float(steps)
            let light = 1 - 0.32 * Float(i) / Float(steps)
            kit.stone.level(flat, x: x, y: y, z: z0 ... z1, tint: stone.shaded(light))
            kit.stone.quad(simd_float3(x.lowerBound, y, z0), simd_float3(x.upperBound, y, z0), simd_float3(x.upperBound, y + depth / Float(steps), z0), simd_float3(x.lowerBound, y + depth / Float(steps), z0),
                           simd_float3(0, 0, 1), uv: [.zero, .zero, .zero, .zero], tints: Array(repeating: stone.shaded(light * 0.6), count: 4))
        }
        kit.stone.level(flat, x: x, y: foot, z: z.lowerBound + flight ... z.upperBound, tint: stone.shaded(0.62))
        // The walls of the cutting, and the arches of the hall at the bottom.
        kit.stone.face(Frame(at: simd_float3(x.lowerBound, 0, 0), facing: 90), x: -z.upperBound ... -z.lowerBound, y: foot ... court, z: 0, tint: stone, foot: 0.45)
        kit.stone.face(Frame(at: simd_float3(x.upperBound, 0, 0), facing: 270), x: z.lowerBound ... z.upperBound, y: foot ... court, z: 0, tint: stone, foot: 0.45)
        let end = Frame(at: simd_float3((x.lowerBound + x.upperBound) / 2, 0, z.upperBound), facing: 180)
        let arches = (-2 ... 2).map { Arch(centre: Float($0) * 6.1, width: 4.6, sill: foot, spring: foot + 3.4, rise: 2.7) }
        kit.stone.pierced(end, x: -16 ... 16, y: foot ... court, front: 0, back: -1.2, arches, tint: stone, foot: 0.6, steps: 7, backFace: false, closed: false)
        for arch in arches { kit.paint.panel(end, arch, z: -1.2, tint: colour(0.09, 0.08, 0.07)) }
        // A low wall round the three open sides.
        for (a, b, c, d) in [(x.lowerBound - 0.7, x.lowerBound, z.lowerBound, z.upperBound + 0.7), (x.upperBound, x.upperBound + 0.7, z.lowerBound, z.upperBound + 0.7), (x.lowerBound, x.upperBound, z.upperBound, z.upperBound + 0.7)] {
            kit.stone.block(flat, x: a ... b, y: court ... court + 1.2, z: c ... d, tint: stone, foot: 0.85)
        }
    }

    /// Bab ar-Rahmah, the Golden Gate: a gatehouse standing in the east wall, its two arches walled up.
    private static func goldenGate(_ kit: Kit) {
        let stone = simd_float4(1.04, 1.01, 0.95, 1)
        let edge = east.outward
        let along = (southEast.y + 80) / (southEast.y - northEast.y) * east.length
        let f = Frame(at: edge.point(along, 0, 0), right: edge.right)
        let half: Float = 8.8, top = court + 7.6, foot: Float = 0.2
        // Outside: a face a little proud of the wall, with the two blocked arches set back in it.
        let arches = [Arch(centre: -3.9, width: 5.2, sill: 2.4, spring: 9.6, rise: 2.6), Arch(centre: 3.9, width: 5.2, sill: 2.4, spring: 9.6, rise: 2.6)]
        kit.stone.pierced(f, x: -half ... half, y: foot ... top, front: 2.0, back: 1.1, arches, tint: stone, foot: 0.75, steps: 10, backFace: false)
        for arch in arches {
            kit.stone.panel(f, arch, z: 1.1, tint: simd_float4(0.78, 0.74, 0.68, 1), steps: 10)
            // The moulded arch round each one.
            let outer = Arch(centre: arch.centre, width: arch.width + 1.3, sill: arch.spring, spring: arch.spring, rise: arch.rise + 0.65).curve(steps: 10)
            let inner = arch.curve(steps: 10)
            for i in 0 ..< inner.count - 1 {
                kit.stone.quad(f.point(inner[i].x, inner[i].y, 2.28), f.point(inner[i + 1].x, inner[i + 1].y, 2.28), f.point(outer[i + 1].x, outer[i + 1].y, 2.28), f.point(outer[i].x, outer[i].y, 2.28), f.out,
                               uv: [inner[i], inner[i + 1], outer[i + 1], outer[i]].map { $0 / 8 }, tints: Array(repeating: stone.shaded(1.08), count: 4))
                kit.stone.quad(f.point(outer[i].x, outer[i].y, 2.28), f.point(outer[i + 1].x, outer[i + 1].y, 2.28), f.point(outer[i + 1].x, outer[i + 1].y, 2.0), f.point(outer[i].x, outer[i].y, 2.0),
                               simd_normalize(f.right * (outer[i].x - arch.centre) + simd_float3(0, outer[i].y - arch.spring + 0.01, 0)),
                               uv: [.zero, .zero, .zero, .zero], tints: Array(repeating: stone.shaded(0.9), count: 4))
            }
        }
        kit.stone.block(f, x: -half - 0.25 ... half + 0.25, y: top ... top + 0.5, z: -22.2 ... 2.3, tint: stone, foot: 0.9)
        kit.stone.block(f, x: -half ... half, y: court ... top, z: -22 ... 0, tint: stone, foot: 0.76, top: false)
        for i in 0 ..< 7 {
            let x = (Float(i) - 3) * 2.75
            kit.stone.block(f, x: x - 0.75 ... x + 0.75, y: top + 0.5 ... top + 1.6, z: 1.3 ... 2.2, tint: stone, foot: 1)
        }
        // Inside, the same two arches; on the roof two low domes on round drums.
        let back = Frame(at: f.point(0, 0, -22), right: -f.right)
        for side in [Float(-1), 1] {
            kit.paint.panel(back, Arch(centre: side * 3.9, width: 4.6, sill: court, spring: court + 3, rise: 2.3), z: 0.12, tint: colour(0.24, 0.20, 0.15))
            let centre = f.point(side * 4.1, top + 0.5, -5.5)
            kit.stone.lathe(centre, sides: 28, [(3.7, 0), (3.7, 1.2), (3.9, 1.25), (3.9, 1.5), (3.4, 1.5)], tints: Array(repeating: stone, count: 5), around: true)
            var low: [(Float, Float)] = []
            for i in 0 ... 8 {
                let a = Float(i) / 8 * .pi / 2
                low.append((3.5 * cos(a), 1.5 + 2.3 * sin(a)))
            }
            kit.lead.lathe(centre, sides: 28, low, tints: Array(repeating: simd_float4(1, 1, 1, 1), count: 9), smooth: true, turns: 8)
        }
    }

    // MARK: The minarets

    private static func minarets(_ kit: Kit) {
        let stone = simd_float4(1.02, 1.0, 0.96, 1)
        let r2 = Float(2).squareRoot()

        /// A shaft with flat sides: how far its faces stand from its middle, and the heights of the mouldings on it.
        func shaft(_ at: simd_float3, sides: Int, _ half: Float, from a: Float, to b: Float, rings: [Float]) {
            let corner = 1 / cos(Float.pi / Float(sides))
            kit.stone.lathe(at, sides: sides, [(half * corner, a), (half * corner, b)], tints: [stone.shaded(a == 0 ? 0.74 : 0.9), stone])
            for y in rings {
                let r = half * corner
                kit.stone.lathe(at, sides: sides, [(r, y - 0.15), (r + 0.24, y), (r + 0.24, y + 0.28), (r, y + 0.36)], tints: [stone.shaded(0.8), stone, stone, stone])
            }
        }
        /// The gallery the call was given from: corbels spreading out under it, a walk, a parapet.
        func gallery(_ at: simd_float3, sides: Int, from half: Float, out: Float, y: Float) {
            let c = 1 / cos(Float.pi / Float(sides))
            let a = half * c, b = (half + out) * c
            kit.stone.lathe(at, sides: sides, [(a, y - 1.5), (a + (b - a) * 0.35, y - 1.0), (a + (b - a) * 0.35, y - 0.8), (a + (b - a) * 0.75, y - 0.4), (a + (b - a) * 0.75, y - 0.2), (b, y), (b, y + 1.15), (b - 0.28, y + 1.15), (b - 0.28, y + 0.15), (0, y + 0.15)],
                            tints: [stone.shaded(0.85), stone.shaded(0.75), stone.shaded(0.9), stone.shaded(0.75), stone.shaded(0.9), stone, stone, stone, stone.shaded(0.6), stone.shaded(0.8)])
        }
        func windows(_ at: simd_float3, half: Float, y: Float, width: Float, height: Float) {
            for k in 0 ..< 4 {
                kit.paint.panel(Frame(at: at, facing: Float(k) * 90), Arch(centre: 0, width: width, sill: y, spring: y + height - width * 0.6, rise: width * 0.6), z: half + 0.08, tint: dark)
            }
        }
        /// A small dome on a neck, swelling a little over its foot.
        func cap(_ at: simd_float3, _ r: Float, y: Float, height h: Float) {
            let shape: [(Float, Float)] = [(r * 0.92, 0), (r * 1.06, h * 0.2), (r * 1.02, h * 0.38), (r * 0.80, h * 0.62), (r * 0.42, h * 0.84), (0.1, h)]
            kit.lead.lathe(at + simd_float3(0, y, 0), sides: 20, shape, tints: Array(repeating: simd_float4(0.95, 0.96, 1, 1), count: shape.count), smooth: true, turns: 6)
        }

        // Al-Ghawanima, at the north-west corner: the tallest.
        let ghawanima = simd_float3(-151.5, court, -242)
        shaft(ghawanima, sides: 4, 3.1, from: 0, to: 25.5, rings: [6.5, 12.5, 18.5])
        for y in [Float(8), 14, 20] { windows(ghawanima, half: 3.1, y: y, width: 1.3, height: 3.2) }
        gallery(ghawanima, sides: 4, from: 3.1, out: 1.0, y: 25.8)
        shaft(ghawanima, sides: 8, 1.85, from: 25.8, to: 33.6, rings: [29.6, 33.2])
        windows(ghawanima, half: 1.85, y: 30.4, width: 0.75, height: 2.2)
        cap(ghawanima, 1.75, y: 33.8, height: 3.4)
        finial(kit, ghawanima + simd_float3(0, 37.1, 0), height: 1.4)

        // Bab as-Silsilah, over the Chain Gate: a square tower with a roofed gallery.
        let silsilah = simd_float3(-144.5, court, 5)
        shaft(silsilah, sides: 4, 2.75, from: 0, to: 23.5, rings: [8, 15.5])
        for y in [Float(9.6), 17.2] { windows(silsilah, half: 2.75, y: y, width: 1.3, height: 3.4) }
        gallery(silsilah, sides: 4, from: 2.75, out: 1.05, y: 23.8)
        for i in 0 ..< 8 {
            let a: Float = 3.45, spots: [simd_float2] = [simd_float2(-a, -a), simd_float2(0, -a), simd_float2(a, -a), simd_float2(a, 0), simd_float2(a, a), simd_float2(0, a), simd_float2(-a, a), simd_float2(-a, 0)]
            kit.paint.lathe(silsilah + simd_float3(spots[i].x, 0, spots[i].y), sides: 6, [(0.17, 24.9), (0.14, 27.2)], tints: [marble, marble], smooth: true)
        }
        shaft(silsilah, sides: 4, 1.9, from: 23.8, to: 27.4, rings: [])
        windows(silsilah, half: 1.9, y: 24.2, width: 1.1, height: 2.5)
        kit.stone.lathe(silsilah, sides: 4, [(3.0 * r2, 27.2), (4.05 * r2, 27.25), (4.05 * r2, 27.6), (2.2 * r2, 28.3)], tints: [stone.shaded(0.6), stone.shaded(0.8), stone, stone])
        shaft(silsilah, sides: 8, 1.75, from: 27.9, to: 31.2, rings: [30.9])
        windows(silsilah, half: 1.75, y: 28.6, width: 0.7, height: 1.8)
        cap(silsilah, 1.75, y: 31.4, height: 2.7)
        finial(kit, silsilah + simd_float3(0, 33.9, 0), height: 1.3)

        // Al-Fakhriyyah, at the south-west corner: slimmer.
        let fakhriyyah = simd_float3(-136.5, court, 237.5)
        shaft(fakhriyyah, sides: 4, 2.15, from: 0, to: 15.6, rings: [8.6])
        windows(fakhriyyah, half: 2.15, y: 10.2, width: 1.0, height: 2.8)
        gallery(fakhriyyah, sides: 4, from: 2.15, out: 0.95, y: 16)
        shaft(fakhriyyah, sides: 8, 1.45, from: 16, to: 21.8, rings: [21.4])
        windows(fakhriyyah, half: 1.45, y: 17, width: 0.7, height: 2.1)
        cap(fakhriyyah, 1.4, y: 21.9, height: 2.7)
        finial(kit, fakhriyyah + simd_float3(0, 24.5, 0), height: 1.3)

        // Bab al-Asbat, near the north-east corner: the only round one, on a square foot.
        let asbat = simd_float3(140, court, -229.5)
        shaft(asbat, sides: 4, 2.6, from: 0, to: 7.4, rings: [7.1])
        kit.stone.lathe(asbat, sides: 8, [(2.6 / cos(.pi / 8), 7.4), (2.05, 9.2)], tints: [stone, stone])
        kit.stone.lathe(asbat, sides: 24, [(1.9, 8.8), (1.72, 19.6)], tints: [stone.shaded(0.92), stone], around: true)
        kit.stone.lathe(asbat, sides: 24, [(1.9, 14.0), (2.08, 14.1), (2.08, 14.4), (1.85, 14.5)], tints: [stone.shaded(0.8), stone, stone, stone], around: true)
        kit.stone.lathe(asbat, sides: 24, [(1.72, 18.6), (2.1, 19.2), (2.1, 19.4), (2.75, 20), (2.75, 21.1), (2.5, 21.1), (2.5, 20.1), (0, 20.1)],
                        tints: [stone.shaded(0.85), stone.shaded(0.75), stone.shaded(0.9), stone, stone, stone, stone.shaded(0.6), stone.shaded(0.8)], around: true)
        kit.stone.lathe(asbat, sides: 20, [(1.25, 20.1), (1.2, 24.4), (1.45, 24.5), (1.45, 24.8), (1.2, 24.9)], tints: [stone.shaded(0.9), stone, stone, stone, stone], around: true)
        windows(asbat, half: 1.2, y: 20.8, width: 0.7, height: 2)
        cap(asbat, 1.2, y: 24.9, height: 2.3)
        finial(kit, asbat + simd_float3(0, 27.1, 0), height: 1.4)
    }

    // MARK: Colours

    /// A colour for the plain mesh. What is given to SceneKit with the corners is taken as light, not as a
    /// screen colour, so it is turned into light here.
    private static func colour(_ r: Float, _ g: Float, _ b: Float) -> simd_float4 { simd_float4(pow(r, 2.2), pow(g, 2.2), pow(b, 2.2), 1) }
    private static let dark = colour(0.15, 0.16, 0.18)
    private static let marble = colour(0.70, 0.685, 0.65)
    private static let greyMarble = colour(0.52, 0.52, 0.52)
    private static let greenMarble = colour(0.35, 0.43, 0.39)

    /// A surface with a picture that repeats, and, for the paving, the shadows on it as a second picture laid
    /// once over the whole.
    private static func surface(_ picture: CGImage?, roughness: CGFloat, metalness: CGFloat = 0, shade: CGImage? = nil) -> SCNMaterial {
        let material = ARDraw.lit(picture as Any, roughness: roughness, metalness: metalness)
        for property in [material.diffuse, material.multiply] {
            property.wrapS = .repeat
            property.wrapT = .repeat
            property.mipFilter = .linear
            property.maxAnisotropy = 8
        }
        if let shade {
            material.multiply.contents = shade
            material.multiply.wrapS = .clamp
            material.multiply.wrapT = .clamp
            material.multiply.mappingChannel = 1
        }
        return material
    }
}

// MARK: - The shadows

/// The model carries its own soft shadows, drawn on the paving: the stage's lights cast none, and without them
/// everything seems to float. They fall to the north-west, away from the stage's light.
extension AqsaModel {
    /// Something that keeps the light off the paving: its outline from above, and the heights it stands between.
    private struct Shade {
        var outline: [simd_float2]
        var from: Float
        var to: Float

        static func box(_ x0: Float, _ x1: Float, _ z0: Float, _ z1: Float, _ from: Float, _ to: Float) -> Shade {
            Shade(outline: [simd_float2(x0, z0), simd_float2(x1, z0), simd_float2(x1, z1), simd_float2(x0, z1)], from: from, to: to)
        }

        static func round(_ x: Float, _ z: Float, _ r: Float, _ from: Float, _ to: Float, sides: Int = 12) -> Shade {
            Shade(outline: (0 ..< sides).map {
                let t = (Float($0) + 0.5) / Float(sides) * 2 * .pi
                return simd_float2(x + sin(t) * r, z + cos(t) * r)
            }, from: from, to: to)
        }
    }

    private static func shadows() -> [Shade] {
        let c = court, p = platform
        var out: [Shade] = [
            .box(westEdge, eastEdge, northEdge, southEdge, c, p),
            .round(axis, rockZ, rockApothem / cos(.pi / 8), p, p + rockWall, sides: 8),
            .round(axis, rockZ, drumRadius, p + 12, p + 23, sides: 20), .round(axis, rockZ, 7.5, p + 23, p + 29, sides: 16), .round(axis, rockZ, 0.7, p + 30, p + 36),
            .round(0, rockZ, 7.0, p + 4.6, p + 6.2), .round(0, rockZ, 3.1, p + 6, p + 11), .round(0, rockZ, 3.2, p, p + 6),
            .round(-71, -40, 4, p, p + 9), .round(-62, -50, 2.4, p + 2.8, p + 6), .round(-60, -78, 2.6, p + 3, p + 6.4),
            .box(-130, -122, 22, 30, c, c + 9),
            .box(axis - 28, axis + 28, 157, 240, c, c + 13), .box(axis - 7.4, axis + 7.4, 166, 230, c + 12, c + 19), .round(axis, 222, 6, c + 17, c + 27),
            .box(-132, -62, 223, 240, c, c + 9), .box(-6, 34, 224, 239, c, c + 8),
            .round(axis, 118, 4.1, c, c + 2.6), .round(axis, 118, 1.2, c, c + 3.5),
            .box(130, 151, -89, -71, c, c + 8),
            .box(-154.6, -148.4, -245, -239, c, c + 26), .round(-151.5, -242, 1.8, c + 26, c + 37),
            .box(-147.2, -141.8, 2.2, 7.8, c, c + 27), .round(-144.5, 5, 1.8, c + 27, c + 34),
            .box(-138.7, -134.3, 235.3, 239.7, c, c + 17), .box(137.4, 142.6, -232.1, -226.9, c, c + 7.4), .round(140, -229.5, 1.8, c + 7, c + 27),
            .box(marwaniX.lowerBound - 0.7, marwaniX.upperBound + 0.7, marwaniZ.lowerBound, marwaniZ.upperBound + 0.7, c, c + 1.2),
        ]
        // The porticoes, and the open walls' parapets.
        func strip(_ f: Frame, _ a: Float, _ b: Float, _ depth: Float, _ to: Float) {
            let corners = [f.point(a, 0, 0), f.point(b, 0, 0), f.point(b, 0, depth), f.point(a, 0, depth)]
            out.append(Shade(outline: corners.map { simd_float2($0.x, $0.z) }, from: c, to: to))
        }
        strip(north.inward, 0, 286, 7.6, c + 7); strip(west.inward, 56, 226, 7.6, c + 7); strip(west.inward, 247, 488, 7.6, c + 7)
        strip(west.inward, 9, 54, 17, c + 8)
        strip(east.inward, 0, east.length, 1.4, c + 2.6); strip(south.inward, 0, south.length, 1.4, c + 2.6)
        // The arcades at the heads of the stairs: the piers, the columns, and the wall they carry.
        for stair in stairs {
            let f = Frame(at: simd_float3(stair.at.x, 0, stair.at.y), facing: stair.facing)
            let half = (stair.width - 1) / 2
            func box(_ a: Float, _ b: Float, _ from: Float, _ to: Float) {
                let corners = [f.point(a, 0, -2.3), f.point(b, 0, -2.3), f.point(b, 0, -0.9), f.point(a, 0, -0.9)]
                out.append(Shade(outline: corners.map { simd_float2($0.x, $0.z) }, from: from, to: to))
            }
            box(-half, half, p + 6.4, p + 8.4)
            box(-half, -half + 1.7, p, p + 7); box(half - 1.7, half, p, p + 7)
            for i in 1 ..< stair.arches {
                let x = -half + 1.3 + Float(i) * (half * 2 - 2.6) / Float(stair.arches)
                box(x - 0.35, x + 0.35, p, p + 7)
            }
        }
        for tree in trees {
            if tree.tall { out.append(.round(tree.at.x, tree.at.y, 1.2 * tree.size, c, c + 11 * tree.size, sides: 8)) }
            else { out.append(.round(tree.at.x, tree.at.y, 3.3 * tree.size, c + 2.4, c + 5.4 * tree.size, sides: 10)) }
        }
        return out
    }

    /// The shadows that fall on one level, as a picture to lay over its paving: white where the light is full.
    private static func shadePicture(_ rect: CGRect, pixelsPerMetre: CGFloat, level: Float, _ shades: [Shade]) -> CGImage? {
        /// Drawn small and laid over large: that is what makes the edges soft.
        func layer(_ scale: CGFloat, _ outlines: [[simd_float2]]) -> CGImage? {
            ARDraw.image(rect.size, scale: pixelsPerMetre * scale) { context, _ in
                context.translateBy(x: -rect.minX, y: -rect.minY)
                context.setFillColor(ARColor.black.cg)
                for outline in outlines {
                    context.addLines(between: outline.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.y)) })
                    context.closePath()
                    context.fillPath()
                }
            }
        }
        let falls = simd_float2(-0.49, -0.52)
        let cast: [[simd_float2]] = shades.compactMap { shade in
            guard shade.to > level + 0.1, shade.from >= level - 4.1 else { return nil }
            let low = falls * max(0, shade.from - level), high = falls * (shade.to - level)
            return hull(shade.outline.map { $0 + low } + shade.outline.map { $0 + high })
        }
        let touching: [[simd_float2]] = shades.filter { abs($0.from - level) < 0.1 }.map(\.outline)
        let soft = layer(0.32, cast), near = layer(0.09, touching)
        // Broad worn patches, so that a great stretch of paving is not one even tone.
        let worn = ARDraw.image(rect.size, scale: pixelsPerMetre * 0.035) { context, size in
            var dice = Dice(5)
            for _ in 0 ..< 110 {
                let r = CGFloat(5 + dice.next() * 20)
                let at = CGPoint(x: CGFloat(dice.next()) * size.width, y: CGFloat(dice.next()) * size.height)
                context.setFillColor((dice.next() < 0.6 ? ARColor(0.45, 0.36, 0.22, 0.09) : ARColor(0.30, 0.32, 0.34, 0.07)).cg)
                context.fillEllipse(in: CGRect(x: at.x - r, y: at.y - r * 0.7, width: r * 2, height: r * 1.4))
            }
        }
        return ARDraw.image(rect.size, scale: pixelsPerMetre, opaque: true) { context, size in
            context.setFillColor(ARColor.white.cg)
            context.fill(CGRect(origin: .zero, size: size))
            context.interpolationQuality = .high
            for (picture, strength) in [(worn, CGFloat(0.42)), (near, 0.42), (soft, 0.52)] {
                guard let picture else { continue }
                context.saveGState()
                context.translateBy(x: 0, y: size.height)
                context.scaleBy(x: 1, y: -1)
                context.setAlpha(strength)
                context.draw(picture, in: CGRect(origin: .zero, size: size))
                context.restoreGState()
            }
        }
    }

    /// The smallest outline without a dent that holds all the points.
    private static func hull(_ points: [simd_float2]) -> [simd_float2] {
        let sorted = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        guard sorted.count > 3 else { return sorted }
        func half(_ list: [simd_float2]) -> [simd_float2] {
            var out: [simd_float2] = []
            for p in list {
                while out.count >= 2 {
                    let a = out[out.count - 1] - out[out.count - 2], b = p - out[out.count - 1]
                    if a.x * b.y - a.y * b.x > 0 { break }
                    out.removeLast()
                }
                out.append(p)
            }
            out.removeLast()
            return out
        }
        return half(sorted) + half(sorted.reversed())
    }
}

// MARK: - The surfaces

extension AqsaModel {
    /// Courses of squared stone, drawn so that the picture meets itself at its left and right edges. Lengths are
    /// in metres. `margin` draws the sunk border round each block's face that the oldest blocks have.
    private static func masonry(_ context: CGContext, width: CGFloat, courses: [CGFloat], lengths: ClosedRange<CGFloat>, stone: ARColor, spread: CGFloat,
                                joint: ARColor, jointWidth: CGFloat, margin: (CGFloat) -> CGFloat = { _ in 0 }, _ dice: inout Dice) {
        var y: CGFloat = 0
        for course in courses {
            context.setFillColor(joint.cg)
            context.fill(CGRect(x: 0, y: y, width: width, height: course))
            let start = CGFloat(dice.next()) * lengths.upperBound
            var x = start
            while x < width + start {
                var length = lengths.lowerBound + CGFloat(dice.next()) * (lengths.upperBound - lengths.lowerBound)
                if width + start - x - length < lengths.lowerBound { length = width + start - x }
                let tone = (CGFloat(dice.next()) - 0.5) * 2 * spread, warmth = (CGFloat(dice.next()) - 0.5) * spread
                let fill = ARColor(stone.red + tone + warmth * 0.4, stone.green + tone, stone.blue + tone - warmth * 0.8)
                for shift in [CGFloat(0), -width] {
                    let block = CGRect(x: x + shift, y: y, width: length, height: course).insetBy(dx: jointWidth / 2, dy: jointWidth / 2)
                    if block.minX > width || block.maxX < 0 { continue }
                    let edge = margin(y)
                    context.setFillColor((edge > 0 ? fill.mixed(with: joint, 0.28) : fill).cg)
                    context.fill(block)
                    if edge > 0 {
                        context.setFillColor(fill.cg)
                        context.fill(block.insetBy(dx: edge, dy: edge))
                    }
                }
                x += length
            }
            y += course
        }
    }

    /// The buildings' stone: small squared blocks of the warm limestone the city is built of. 8 metres a side.
    private static func stonePicture() -> CGImage? {
        ARDraw.image(CGSize(width: 8, height: 8), scale: 64, opaque: true) { context, _ in
            var dice = Dice(3)
            masonry(context, width: 8, courses: Array(repeating: 0.5, count: 16), lengths: 0.7 ... 1.4, stone: ARColor(0.705, 0.635, 0.52), spread: 0.03,
                    joint: ARColor(0.585, 0.51, 0.40), jointWidth: 0.045, &dice)
        }
    }

    /// The great retaining walls: huge blocks with sunk margins below, smaller courses of later ages above.
    /// 33 metres long and 16.5 high, its foot the ground outside the south wall.
    private static func blocksPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 33, height: 16.5), scale: 31, opaque: true) { context, _ in
            var dice = Dice(11)
            let courses: [CGFloat] = Array(repeating: 0.5, count: 9) + Array(repeating: 0.75, count: 4) + Array(repeating: 1.125, count: 8)
            masonry(context, width: 33, courses: courses, lengths: 1.1 ... 3.4, stone: ARColor(0.665, 0.59, 0.47), spread: 0.045,
                    joint: ARColor(0.46, 0.385, 0.285), jointWidth: 0.07, margin: { $0 > 7.4 ? 0.11 : 0 }, &dice)
        }
    }

    /// The paving of the courts: large pale slabs. 12 metres a side.
    private static func pavingPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 12, height: 12), scale: 42, opaque: true) { context, _ in
            var dice = Dice(17)
            masonry(context, width: 12, courses: Array(repeating: 1, count: 12), lengths: 0.9 ... 2.1, stone: ARColor(0.655, 0.632, 0.585), spread: 0.013,
                    joint: ARColor(0.585, 0.558, 0.505), jointWidth: 0.05, &dice)
        }
    }

    /// The ground under the trees: dry earth and drier grass. 16 metres a side.
    private static func gardenPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 16, height: 16), scale: 16, opaque: true) { context, size in
            var dice = Dice(29)
            context.setFillColor(ARColor(0.46, 0.425, 0.285).cg)
            context.fill(CGRect(origin: .zero, size: size))
            for i in 0 ..< 520 {
                let r = CGFloat(0.12 + dice.next() * (i < 120 ? 1.1 : 0.3))
                let x = CGFloat(dice.next()) * 16, y = CGFloat(dice.next()) * 16
                let tint = [ARColor(0.36, 0.40, 0.21, 0.35), ARColor(0.52, 0.45, 0.30, 0.35), ARColor(0.31, 0.36, 0.19, 0.4), ARColor(0.56, 0.52, 0.33, 0.3)][i % 4]
                context.setFillColor(tint.cg)
                for dx in [CGFloat(0), -16, 16] {
                    for dy in [CGFloat(0), -16, 16] {
                        context.fillEllipse(in: CGRect(x: x + dx - r, y: y + dy - r * 0.8, width: r * 2, height: r * 1.6))
                    }
                }
            }
        }
    }

    /// Sheets of lead, dull grey, with the seams where one is folded over the next. 4 metres a side.
    private static func leadPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 4, height: 4), scale: 64, opaque: true) { context, size in
            var dice = Dice(31)
            for column in 0 ..< 4 {
                for row in 0 ..< 2 {
                    let tone = 0.50 + (CGFloat(dice.next()) - 0.5) * 0.05
                    context.setFillColor(ARColor(tone * 0.985, tone, tone * 1.02).cg)
                    let y = CGFloat(row) * 2 + (column % 2 == 0 ? 0 : 1)
                    context.fill(CGRect(x: CGFloat(column), y: y, width: 1, height: 2))
                    if y + 2 > 4 { context.fill(CGRect(x: CGFloat(column), y: y - 4, width: 1, height: 2)) }
                    context.setFillColor(ARColor(0.36, 0.37, 0.40).cg)
                    context.fill(CGRect(x: CGFloat(column), y: y, width: 1, height: 0.05))
                }
                context.setFillColor(ARColor(0.33, 0.34, 0.37).cg)
                context.fill(CGRect(x: CGFloat(column), y: 0, width: 0.09, height: size.height))
                context.setFillColor(ARColor(0.64, 0.66, 0.69).cg)
                context.fill(CGRect(x: CGFloat(column) + 0.09, y: 0, width: 0.06, height: size.height))
            }
        }
    }

    /// The gilded plates of the great dome, a twelfth of the way round and from its top to its foot.
    private static func goldPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 6, height: 24), scale: 32, opaque: true) { context, size in
            var dice = Dice(41)
            let gold = ARColor(0.99, 0.76, 0.29)
            context.setFillColor(gold.cg)
            context.fill(CGRect(origin: .zero, size: size))
            for column in 0 ..< 6 {
                for row in 0 ..< 13 {
                    let tone = CGFloat(dice.next())
                    context.setFillColor(gold.mixed(with: tone < 0.5 ? ARColor(0.90, 0.64, 0.20) : ARColor(1.0, 0.85, 0.44), abs(tone - 0.5) * 0.5).cg)
                    let y = CGFloat(row) * 2
                    context.fill(CGRect(x: CGFloat(column), y: y, width: 1, height: 2))
                    context.setFillColor(ARColor(0.62, 0.42, 0.11, 0.30).cg)
                    context.fill(CGRect(x: CGFloat(column), y: y, width: 1, height: 0.05))
                }
                context.setFillColor(ARColor(0.58, 0.38, 0.09, 0.55).cg)
                context.fill(CGRect(x: CGFloat(column), y: 0, width: 0.06, height: size.height))
            }
        }
    }

    // The colours of the tiles.
    private static let navy = ARColor(0.03, 0.085, 0.31), blue = ARColor(0.045, 0.20, 0.52), turquoise = ARColor(0.06, 0.45, 0.57)
    private static let green = ARColor(0.09, 0.38, 0.28), yellow = ARColor(0.84, 0.66, 0.24), pearl = ARColor(0.76, 0.82, 0.86)

    /// A field of tiles: eight-pointed stars in rows, a small diamond where four of them meet.
    private static func tiles(_ context: CGContext, _ rect: CGRect, across: Int, down: Int, ground: ARColor) {
        context.saveGState()
        context.clip(to: rect)
        context.setFillColor(ground.cg)
        context.fill(rect)
        let w = rect.width / CGFloat(across), h = rect.height / CGFloat(down)
        func square(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, turned: Bool) -> CGPath {
            let path = CGMutablePath()
            let start: CGFloat = turned ? 0 : .pi / 4
            path.addLines(between: (0 ..< 4).map { CGPoint(x: x + cos(start + CGFloat($0) * .pi / 2) * r * w, y: y + sin(start + CGFloat($0) * .pi / 2) * r * h) })
            path.closeSubpath()
            return path
        }
        for row in 0 ... down {
            for column in 0 ... across {
                let x = rect.minX + (CGFloat(column) + 0.5) * w, y = rect.minY + (CGFloat(row) + 0.5) * h
                let odd = (row + column) % 2 == 1
                for (r, tint) in [(CGFloat(0.48), pearl), (0.43, odd ? turquoise : navy), (0.19, odd ? yellow : pearl), (0.12, odd ? green : turquoise)] {
                    context.setFillColor(tint.cg)
                    context.addPath(square(x, y, r, turned: false)); context.fillPath()
                    context.addPath(square(x, y, r, turned: true)); context.fillPath()
                }
                context.setFillColor((odd ? green : yellow).cg)
                context.addPath(square(x - w / 2, y - h / 2, 0.17, turned: true)); context.fillPath()
            }
        }
        context.restoreGState()
    }

    /// A border: a strip of one colour between two thin lines, with a row of diamonds along it.
    private static func border(_ context: CGContext, _ rect: CGRect, _ ground: ARColor, line: ARColor, mark: ARColor, count: Int) {
        context.setFillColor(line.cg)
        context.fill(rect)
        let inner = rect.insetBy(dx: 0, dy: rect.height * 0.14)
        context.setFillColor(ground.cg)
        context.fill(inner)
        context.setFillColor(mark.cg)
        let pitch = rect.width / CGFloat(count), r = inner.height * 0.34
        for i in 0 ..< count {
            let x = rect.minX + (CGFloat(i) + 0.5) * pitch
            context.addLines(between: [CGPoint(x: x - min(r * 1.4, pitch * 0.42), y: inner.midY), CGPoint(x: x, y: inner.midY - r), CGPoint(x: x + min(r * 1.4, pitch * 0.42), y: inner.midY), CGPoint(x: x, y: inner.midY + r)])
            context.closePath()
            context.fillPath()
        }
    }

    /// The outline of an arch in a picture whose y runs down from `top` metres up the wall.
    private static func path(_ arch: Arch, top: Float, middle: Float, grow: Float = 0) -> CGPath {
        let grown = Arch(centre: arch.centre, width: arch.width + grow * 2, sill: arch.sill - grow, spring: arch.spring, rise: arch.rise + grow)
        let path = CGMutablePath()
        let curve = grown.curve(steps: 12).map { CGPoint(x: CGFloat($0.x + middle), y: CGFloat(top - $0.y)) }
        path.addLines(between: [CGPoint(x: curve[0].x, y: CGFloat(top - grown.sill))] + curve + [CGPoint(x: curve[curve.count - 1].x, y: CGFloat(top - grown.sill))])
        path.closeSubpath()
        return path
    }

    /// A window as it is seen from outside: a pierced screen of tile before the glass, dark with points of light blue.
    private static func screen(_ context: CGContext, _ arch: Arch, top: Float, middle: Float, pitch: CGFloat) {
        context.saveGState()
        context.addPath(path(arch, top: top, middle: middle))
        context.clip()
        let box = path(arch, top: top, middle: middle).boundingBox
        context.setFillColor(ARColor(0.035, 0.07, 0.17).cg)
        context.fill(box)
        var row = 0
        var y = box.minY + pitch * 0.5
        while y < box.maxY + pitch {
            var x = box.midX - (box.width / 2 / pitch).rounded(.up) * pitch + (row % 2 == 0 ? 0 : pitch / 2)
            while x < box.maxX + pitch {
                let r = pitch * 0.40
                context.setStrokeColor(ARColor(0.38, 0.60, 0.74).cg)
                context.setLineWidth(pitch * 0.17)
                context.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                x += pitch
            }
            y += pitch * 0.86
            row += 1
        }
        context.restoreGState()
    }

    /// One wall of the Dome of the Rock, 20 metres by 12.2: marble below, tile above, seven tall bays, and along
    /// the top a plain deep blue band where the real one carries its writing.
    private static func tilePicture() -> CGImage? {
        ARDraw.image(CGSize(width: 20, height: 12.2), scale: 51.2, opaque: true) { context, _ in
            var dice = Dice(53)
            func up(_ y: Float) -> CGFloat { CGFloat(rockWall - y) }
            let bright = ARColor(0.80, 0.79, 0.77), grey = ARColor(0.60, 0.61, 0.63)

            // The tile field, from the marble to the band.
            tiles(context, CGRect(x: 0, y: up(9.95), width: 20, height: CGFloat(9.95 - marbleTop)), across: 40, down: 9, ground: blue)

            // The marble.
            context.setFillColor(bright.cg)
            context.fill(CGRect(x: 0, y: up(marbleTop), width: 20, height: CGFloat(marbleTop)))
            context.setFillColor(grey.mixed(with: .black, 0.15).cg)
            context.fill(CGRect(x: 0, y: up(0.55), width: 20, height: 0.55))
            /// A slab sawn in two and opened like a book, so that its veins mirror each other.
            func slab(_ rect: CGRect, _ base: ARColor) {
                context.setFillColor(base.cg)
                context.fill(rect)
                context.saveGState()
                context.clip(to: rect)
                for _ in 0 ..< 7 {
                    let y0 = rect.minY + CGFloat(dice.next()) * rect.height * 1.2, y1 = y0 - CGFloat(0.2 + dice.next()) * rect.height * 0.55
                    let bend = CGFloat(dice.next() - 0.5) * 0.5
                    context.setStrokeColor(ARColor(0.36, 0.38, 0.43, 0.20 + CGFloat(dice.next()) * 0.30).cg)
                    context.setLineWidth(0.03 + CGFloat(dice.next()) * 0.09)
                    for side in [CGFloat(-1), 1] {
                        context.move(to: CGPoint(x: rect.midX, y: y0))
                        context.addQuadCurve(to: CGPoint(x: rect.midX + side * rect.width / 2, y: y1), control: CGPoint(x: rect.midX + side * rect.width * 0.28, y: (y0 + y1) / 2 + bend))
                        context.strokePath()
                    }
                }
                context.restoreGState()
                context.setStrokeColor(ARColor(0.40, 0.40, 0.42).cg)
                context.setLineWidth(0.05)
                context.stroke(rect)
            }
            for i in -3 ... 3 {
                let x = CGFloat(10 + Float(i) * bayPitch)
                let w = CGFloat(bayWidth)
                slab(CGRect(x: x - w / 2 + 0.14, y: up(2.75), width: w - 0.28, height: 1.85), i % 2 == 0 ? grey : bright.mixed(with: grey, 0.3))
                slab(CGRect(x: x - w / 2 + 0.14, y: up(5.1), width: w - 0.28, height: 2.15), i % 2 == 0 ? bright : grey.mixed(with: bright, 0.35))
            }
            // Between the bays, tall narrow strips.
            for i in -3 ... 4 {
                let x = CGFloat(10 + (Float(i) - 0.5) * bayPitch), w = CGFloat(bayPitch - bayWidth)
                context.setStrokeColor(ARColor(0.50, 0.50, 0.52).cg)
                context.setLineWidth(0.05)
                context.stroke(CGRect(x: x - w / 2 + 0.1, y: up(5.1), width: w - 0.2, height: 4.3))
            }
            border(context, CGRect(x: 0, y: up(marbleTop + 0.02), width: 20, height: 0.42), navy, line: yellow, mark: pearl, count: 60)

            // The upper part of each bay: five windows, and a panel of tile in the two at the ends.
            for i in -3 ... 3 {
                let bay = Arch(centre: Float(i) * bayPitch, width: bayWidth, sill: marbleTop, spring: baySpring, rise: bayWidth / 2)
                for (grow, tint) in [(Float(0.20), pearl), (0.14, yellow), (0.08, navy)] {
                    context.setFillColor(tint.cg)
                    context.addPath(path(Arch(centre: bay.centre, width: bay.width, sill: marbleTop + 0.45, spring: bay.spring, rise: bay.rise), top: rockWall, middle: 10, grow: grow))
                    context.fillPath()
                }
                context.saveGState()
                context.addPath(path(bay, top: rockWall, middle: 10))
                context.clip()
                tiles(context, CGRect(x: CGFloat(10 + bay.centre - bay.width / 2), y: up(9.4), width: CGFloat(bay.width), height: 3.6), across: 6, down: 10, ground: turquoise)
                context.restoreGState()
                if abs(i) < 3 {
                    let window = Arch(centre: bay.centre, width: bayWidth - 0.56, sill: marbleTop + 0.45, spring: baySpring - 0.1, rise: (bayWidth - 0.56) / 2)
                    context.setFillColor(pearl.cg)
                    context.addPath(path(window, top: rockWall, middle: 10, grow: 0.08))
                    context.fillPath()
                    screen(context, window, top: rockWall, middle: 10, pitch: 0.30)
                }
            }
            // Above them: a border, the plain band, and the parapet's own row of tiles.
            border(context, CGRect(x: 0, y: up(10.3), width: 20, height: 0.42), turquoise, line: pearl, mark: yellow, count: 50)
            context.setFillColor(navy.cg)
            context.fill(CGRect(x: 0, y: up(11.45), width: 20, height: 1.15))
            context.setFillColor(pearl.cg)
            context.fill(CGRect(x: 0, y: up(11.40), width: 20, height: 0.06))
            context.fill(CGRect(x: 0, y: up(10.41), width: 20, height: 0.06))
            tiles(context, CGRect(x: 0, y: up(12.2), width: 20, height: 0.75), across: 40, down: 2, ground: turquoise)
            context.setFillColor(yellow.cg)
            context.fill(CGRect(x: 0, y: up(11.50), width: 20, height: 0.06))
        }
    }

    /// A quarter of the drum, 16 metres by 7.2: four windows with panels of tile between them, and the plain
    /// blue band under the dome.
    private static func drumPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 16, height: 7.2), scale: 64, opaque: true) { context, _ in
            let top: Float = 7.2
            func up(_ y: Float) -> CGFloat { CGFloat(top - y) }
            tiles(context, CGRect(x: 0, y: 0, width: 16, height: 7.2), across: 32, down: 14, ground: blue)
            border(context, CGRect(x: 0, y: up(0.95), width: 16, height: 0.95), green, line: pearl, mark: yellow, count: 20)
            for i in 0 ..< 4 {
                let centre = Float(i) * 4 + 2
                // The window in its frame.
                let window = Arch(centre: centre, width: 1.5, sill: 1.5, spring: 4.0, rise: 0.75)
                for (grow, tint) in [(Float(0.36), pearl), (0.30, navy), (0.12, yellow), (0.06, pearl)] {
                    context.setFillColor(tint.cg)
                    context.addPath(path(window, top: top, middle: 0, grow: grow))
                    context.fillPath()
                }
                screen(context, window, top: top, middle: 0, pitch: 0.28)
                // The panel between it and the next, over the picture's edge for the last.
                for shift in [Float(0), -16] {
                    let panel = Arch(centre: centre + 2 + shift, width: 0.95, sill: 1.45, spring: 4.3, rise: 0.475)
                    for (grow, tint) in [(Float(0.10), pearl), (0, green)] {
                        context.setFillColor(tint.cg)
                        context.addPath(path(panel, top: top, middle: 0, grow: grow))
                        context.fillPath()
                    }
                    for k in 0 ..< 4 {
                        let x = CGFloat(panel.centre), y = up(1.95 + Float(k) * 0.72)
                        context.setFillColor((k % 2 == 0 ? yellow : pearl).cg)
                        context.addLines(between: [CGPoint(x: x - 0.26, y: y), CGPoint(x: x, y: y - 0.3), CGPoint(x: x + 0.26, y: y), CGPoint(x: x, y: y + 0.3)])
                        context.closePath()
                        context.fillPath()
                    }
                }
            }
            border(context, CGRect(x: 0, y: up(5.55), width: 16, height: 0.36), turquoise, line: pearl, mark: yellow, count: 32)
            context.setFillColor(navy.cg)
            context.fill(CGRect(x: 0, y: up(6.85), width: 16, height: 1.3))
            context.setFillColor(pearl.cg)
            context.fill(CGRect(x: 0, y: up(6.80), width: 16, height: 0.07))
            context.fill(CGRect(x: 0, y: up(5.65), width: 16, height: 0.07))
            border(context, CGRect(x: 0, y: 0, width: 16, height: 0.36), turquoise, line: yellow, mark: pearl, count: 40)
        }
    }

    /// The ground outside, from the foot of the walls (the picture's top) out to nothing. It keeps its own
    /// colour whatever the light, as the Kaaba's floor does: pale ground under two lights burns out to white.
    private static func groundSurface() -> SCNMaterial {
        let picture = ARDraw.image(CGSize(width: 512, height: 128), scale: 1) { context, size in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
            let earth = ARColor(0.66, 0.59, 0.46), dim = ARColor(0.42, 0.36, 0.27)
            let stops: [(ARColor, CGFloat)] = [(dim, 0), (earth, 0.12), (earth.opacity(0.86), 0.30), (earth.opacity(0.48), 0.55), (earth.opacity(0.14), 0.80), (earth.opacity(0), 1)]
            if let fade = CGGradient(colorsSpace: space, colors: stops.map(\.0.cg) as CFArray, locations: stops.map(\.1)) {
                context.drawLinearGradient(fade, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
            // Dry scrub, only on what is already there.
            context.setBlendMode(.sourceAtop)
            var dice = Dice(61)
            for i in 0 ..< 520 {
                let r = CGFloat(0.8 + dice.next() * 3.6), x = CGFloat(dice.next()) * size.width, y = CGFloat(dice.next()) * size.height
                context.setFillColor([ARColor(0.44, 0.43, 0.28, 0.14), ARColor(0.76, 0.69, 0.55, 0.16), ARColor(0.52, 0.44, 0.31, 0.13)][i % 3].cg)
                for shift in [CGFloat(0), -size.width] {
                    context.fillEllipse(in: CGRect(x: x + shift - r, y: y - r * 0.6, width: r * 2, height: r * 1.2))
                }
            }
        }
        let material = ARDraw.flat(picture as Any, doubleSided: true, depth: true)
        material.diffuse.wrapS = .repeat
        material.diffuse.mipFilter = .linear
        return material
    }
}

// MARK: - Building shapes

extension AqsaModel {
    /// Numbers that look thrown but come out the same every time, so the model never changes between two openings.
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

        init(at origin: simd_float3, right: simd_float3) {
            self.origin = origin
            self.right = right
            out = simd_cross(right, simd_float3(0, 1, 0))
        }

        /// `facing`: the way z points, in degrees from south toward east, as the stage counts its bearings.
        init(at origin: simd_float3, facing: Float) {
            let t = facing * .pi / 180
            self.init(at: origin, right: simd_float3(cos(t), 0, -sin(t)))
        }

        func point(_ x: Float, _ y: Float, _ z: Float) -> simd_float3 {
            origin + right * x + simd_float3(0, y, 0) + out * z
        }
    }

    /// An arched opening in a wall. Round when `rise` is half its width, pointed when it is more.
    private struct Arch {
        var centre: Float, width: Float, sill: Float, spring: Float, rise: Float

        /// The arch from its left foot over to its right one. Each half is a part of one circle, whose middle
        /// lies on the line the arch springs from.
        func curve(steps: Int) -> [simd_float2] {
            let a = width / 2, h = max(rise, a)
            let radius = (a * a + h * h) / (2 * a)
            let last = atan2(h, radius - a)
            var left: [simd_float2] = []
            for i in 0 ... steps {
                let t = last * Float(i) / Float(steps)
                left.append(simd_float2(radius * cos(t) - (radius - a), spring + radius * sin(t)))
            }
            return left.map { simd_float2(centre - $0.x, $0.y) } + left.dropLast().reversed().map { simd_float2(centre + $0.x, $0.y) }
        }
    }

    /// The corners and triangles of everything that shares one surface. Faces are given with the way they look,
    /// and are wound to suit, so none of them can come out inside out.
    private final class Mesh {
        /// Where on its picture a point of a wall falls, from how far along it and how far up it is.
        typealias Mapping = (Float, Float) -> simd_float2

        /// How many metres one repeat of the picture covers. One by one means the picture is fitted, not repeated.
        let tile: simd_float2
        private var points: [simd_float3] = []
        private var normals: [simd_float3] = []
        private var spots: [simd_float2] = []
        private var tints: [simd_float4] = []
        /// Where each corner falls in the picture of the shadows. Only the paving has one.
        private var second: [simd_float2] = []
        private var indices: [UInt32] = []

        init(tile: simd_float2) { self.tile = tile }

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

        private func add(_ p: simd_float3, _ n: simd_float3, _ uv: simd_float2, _ tint: simd_float4) -> UInt32 {
            points.append(p)
            normals.append(n)
            spots.append(uv)
            tints.append(tint)
            return UInt32(points.count - 1)
        }

        /// Four corners in order round the face, and the way it looks.
        func quad(_ a: simd_float3, _ b: simd_float3, _ c: simd_float3, _ d: simd_float3, _ normal: simd_float3, uv: [simd_float2], tints: [simd_float4]) {
            let first = add(a, normal, uv[0], tints[0])
            _ = add(b, normal, uv[1], tints[1])
            _ = add(c, normal, uv[2], tints[2])
            _ = add(d, normal, uv[3], tints[3])
            wind(first, first + 1, first + 2, first + 3, simd_dot(simd_cross(c - a, d - b), normal) >= 0)
        }

        private func wind(_ a: UInt32, _ b: UInt32, _ c: UInt32, _ d: UInt32, _ forward: Bool) {
            if forward { indices.append(contentsOf: [a, b, c, a, c, d]) } else { indices.append(contentsOf: [a, c, b, a, d, c]) }
        }

        /// An upright rectangle looking out of the frame. `foot` is how much light reaches its lower edge.
        func face(_ f: Frame, x: ClosedRange<Float>, y: ClosedRange<Float>, z: Float, tint: simd_float4, foot: Float, map: Mapping? = nil) {
            strip(f, x.lowerBound, y.lowerBound, y.upperBound, x.upperBound, y.lowerBound, y.upperBound, z, f.out, tint, foot, y, map)
        }

        /// A piece of an upright wall between two upright edges, each with its own foot and top.
        private func strip(_ f: Frame, _ x0: Float, _ low0: Float, _ high0: Float, _ x1: Float, _ low1: Float, _ high1: Float, _ z: Float, _ normal: simd_float3,
                           _ tint: simd_float4, _ foot: Float, _ range: ClosedRange<Float>, _ map: Mapping?) {
            func spot(_ x: Float, _ y: Float) -> simd_float2 { map?(x, y) ?? simd_float2(x / tile.x, -y / tile.y) }
            func light(_ y: Float) -> simd_float4 { tint.shaded(foot + (1 - foot) * (y - range.lowerBound) / max(0.001, range.upperBound - range.lowerBound)) }
            quad(f.point(x0, low0, z), f.point(x1, low1, z), f.point(x1, high1, z), f.point(x0, high0, z), normal,
                 uv: [spot(x0, low0), spot(x1, low1), spot(x1, high1), spot(x0, high0)], tints: [light(low0), light(low1), light(high1), light(high0)])
        }

        /// A level rectangle, looking up.
        func level(_ f: Frame, x: ClosedRange<Float>, y: Float, z: ClosedRange<Float>, tint: simd_float4, down: Bool = false) {
            let corners = [simd_float2(x.lowerBound, z.lowerBound), simd_float2(x.upperBound, z.lowerBound), simd_float2(x.upperBound, z.upperBound), simd_float2(x.lowerBound, z.upperBound)]
            let p = corners.map { f.point($0.x, y, $0.y) }
            quad(p[0], p[1], p[2], p[3], simd_float3(0, down ? -1 : 1, 0), uv: corners.map { $0 / tile }, tints: [tint, tint, tint, tint])
        }

        /// A level piece of paving with four corners in x and z, and where it falls in the picture of the shadows.
        func level(_ corners: [simd_float2], y: Float, tint: simd_float4, over map: (simd_float2) -> simd_float2) {
            let p = corners.map { simd_float3($0.x, y, $0.y) }
            quad(p[0], p[1], p[2], p[3], simd_float3(0, 1, 0), uv: corners.map { $0 / tile }, tints: [tint, tint, tint, tint])
            second.append(contentsOf: corners.map(map))
        }

        /// A box, without the faces nobody sees.
        func block(_ f: Frame, x: ClosedRange<Float>, y: ClosedRange<Float>, z: ClosedRange<Float>, tint: simd_float4, foot: Float, top: Bool = true, bottom: Bool = false) {
            face(f, x: x, y: y, z: z.upperBound, tint: tint, foot: foot)
            let back = Frame(at: f.origin, right: -f.right), side = Frame(at: f.origin, right: -f.out), other = Frame(at: f.origin, right: f.out)
            face(back, x: -x.upperBound ... -x.lowerBound, y: y, z: -z.lowerBound, tint: tint, foot: foot)
            face(side, x: -z.upperBound ... -z.lowerBound, y: y, z: x.upperBound, tint: tint, foot: foot)
            face(other, x: z.lowerBound ... z.upperBound, y: y, z: -x.lowerBound, tint: tint, foot: foot)
            if top { level(f, x: x, y: y.upperBound, z: z, tint: tint) }
            if bottom { level(f, x: x, y: y.lowerBound, z: z, tint: tint.shaded(0.6), down: true) }
        }

        /// A pitched roof with its two ends closed. Its ridge runs along x, or along z.
        func gable(_ f: Frame, x: ClosedRange<Float>, y: Float, rise: Float, z: ClosedRange<Float>, tint: simd_float4, alongZ: Bool = false) {
            if alongZ {
                gable(Frame(at: f.origin, right: f.out), x: z, y: y, rise: rise, z: -x.upperBound ... -x.lowerBound, tint: tint)
                return
            }
            let middle = (z.lowerBound + z.upperBound) / 2, half = (z.upperBound - z.lowerBound) / 2
            let slope = (half * half + rise * rise).squareRoot()
            for (edge, sign) in [(z.upperBound, Float(1)), (z.lowerBound, -1)] {
                let normal = simd_normalize(f.out * sign * rise + simd_float3(0, half, 0))
                quad(f.point(x.lowerBound, y, edge), f.point(x.upperBound, y, edge), f.point(x.upperBound, y + rise, middle), f.point(x.lowerBound, y + rise, middle), normal,
                     uv: [simd_float2(x.lowerBound, slope) / tile, simd_float2(x.upperBound, slope) / tile, simd_float2(x.upperBound, 0) / tile, simd_float2(x.lowerBound, 0) / tile],
                     tints: [tint.shaded(0.9), tint.shaded(0.9), tint, tint])
            }
            for (at, sign) in [(x.lowerBound, Float(-1)), (x.upperBound, 1)] {
                triangle(f.point(at, y, z.lowerBound), f.point(at, y, z.upperBound), f.point(at, y + rise, middle), f.right * sign, tint.shaded(0.85))
            }
        }

        /// The three-cornered wall under the end of a pitched roof.
        func gableEnd(_ f: Frame, x: ClosedRange<Float>, y: Float, rise: Float, z: Float, facingBack: Bool, tint: simd_float4) {
            let at = z + (facingBack ? -0.45 : 0.45)
            triangle(f.point(x.lowerBound, y, at), f.point(x.upperBound, y, at), f.point((x.lowerBound + x.upperBound) / 2, y + rise, at), facingBack ? -f.out : f.out, tint)
        }

        private func triangle(_ a: simd_float3, _ b: simd_float3, _ c: simd_float3, _ normal: simd_float3, _ tint: simd_float4) {
            let across = simd_length(b - a)
            let first = add(a, normal, simd_float2(0, 0), tint)
            _ = add(b, normal, simd_float2(across / tile.x, 0), tint)
            _ = add(c, normal, simd_float2(across / 2 / tile.x, -(c.y - a.y) / tile.y), tint)
            indices.append(contentsOf: simd_dot(simd_cross(b - a, c - a), normal) >= 0 ? [first, first + 1, first + 2] : [first, first + 2, first + 1])
        }

        /// A wall with arches cut through it, from `front` to `back`. Without `closed` it has no ends and no top,
        /// for walls that meet others there.
        func pierced(_ f: Frame, x: ClosedRange<Float>, y: ClosedRange<Float>, front: Float, back: Float, _ arches: [Arch], tint: simd_float4, foot: Float,
                     steps: Int = 8, backFace: Bool = true, closed: Bool = true, map: Mapping? = nil) {
            let curves = arches.map { $0.curve(steps: steps) }
            for (z, normal) in backFace ? [(front, f.out), (back, -f.out)] : [(front, f.out)] {
                var at = x.lowerBound
                for (arch, curve) in zip(arches, curves) {
                    let left = arch.centre - arch.width / 2, right = arch.centre + arch.width / 2
                    if left > at + 0.001 { strip(f, at, y.lowerBound, y.upperBound, left, y.lowerBound, y.upperBound, z, normal, tint, foot, y, map) }
                    if arch.sill > y.lowerBound + 0.001 { strip(f, left, y.lowerBound, arch.sill, right, y.lowerBound, arch.sill, z, normal, tint, foot, y, map) }
                    for i in 0 ..< curve.count - 1 {
                        strip(f, curve[i].x, curve[i].y, y.upperBound, curve[i + 1].x, curve[i + 1].y, y.upperBound, z, normal, tint, foot, y, map)
                    }
                    at = right
                }
                if x.upperBound > at + 0.001 { strip(f, at, y.lowerBound, y.upperBound, x.upperBound, y.lowerBound, y.upperBound, z, normal, tint, foot, y, map) }
            }
            // The thickness of the wall, seen inside each arch.
            func spot(_ p: simd_float2, _ z: Float) -> simd_float2 { map?(p.x, p.y) ?? simd_float2(z / tile.x, -(p.x + p.y) / tile.y) }
            for (arch, curve) in zip(arches, curves) {
                let left = simd_float2(arch.centre - arch.width / 2, arch.sill), right = simd_float2(arch.centre + arch.width / 2, arch.sill)
                let round = (arch.spring > arch.sill + 0.001 ? [left] : []) + curve + (arch.spring > arch.sill + 0.001 ? [right] : [])
                for i in 0 ..< round.count - 1 {
                    let a = round[i], b = round[i + 1], along = b - a
                    let normal = simd_normalize(f.right * along.y - simd_float3(0, along.x, 0))
                    let near = tint.shaded(0.84), far = tint.shaded(0.62)
                    quad(f.point(a.x, a.y, front), f.point(b.x, b.y, front), f.point(b.x, b.y, back), f.point(a.x, a.y, back), normal,
                         uv: [spot(a, front), spot(b, front), spot(b, back), spot(a, back)], tints: [near, near, far, far])
                }
                if arch.sill > y.lowerBound + 0.001 {
                    let under = tint.shaded(0.85)
                    quad(f.point(left.x, arch.sill, front), f.point(right.x, arch.sill, front), f.point(right.x, arch.sill, back), f.point(left.x, arch.sill, back), simd_float3(0, 1, 0),
                         uv: [spot(left, front), spot(right, front), spot(right, back), spot(left, back)], tints: [under, under, under, under])
                }
            }
            guard closed else { return }
            level(f, x: x, y: y.upperBound, z: back ... front, tint: tint)
            let side = Frame(at: f.origin, right: -f.out), other = Frame(at: f.origin, right: f.out)
            face(side, x: -front ... -back, y: y, z: x.upperBound, tint: tint, foot: foot, map: map)
            face(other, x: back ... front, y: y, z: -x.lowerBound, tint: tint, foot: foot, map: map)
        }

        /// The filling of an arch: a window, a door, a wall at the back of a niche.
        func panel(_ f: Frame, _ arch: Arch, z: Float, tint: simd_float4, steps: Int = 6, map: Mapping? = nil) {
            let curve = arch.curve(steps: steps), whole = arch.sill ... arch.spring + arch.rise
            for i in 0 ..< curve.count - 1 {
                strip(f, curve[i].x, arch.sill, curve[i].y, curve[i + 1].x, arch.sill, curve[i + 1].y, z, f.out, tint, 0.92, whole, map)
            }
        }

        /// A shape turned on a wheel: `profile` is how far out it is and how high, from the bottom up. With neither
        /// `smooth` nor `around` it has flat sides (a square tower, an eight-sided drum), one of them facing south;
        /// `around` rounds it but keeps the edges of its mouldings, `smooth` rounds it both ways.
        /// `turns` is how often a picture repeats on the way round.
        func lathe(_ centre: simd_float3, sides: Int, _ profile: [(Float, Float)], tints: [simd_float4], smooth: Bool = false, around: Bool = false,
                   turns: Float? = nil, plain: Bool = false, caps: Bool = false) {
            var profile = profile, tints = tints
            if caps, let last = profile.last, let tint = tints.last { profile.append((0, last.1)); tints.append(tint) }
            let widest = profile.map(\.0).max() ?? 1
            var run: [Float] = [0]
            for i in 1 ..< profile.count { run.append(run[i - 1] + simd_length(simd_float2(profile[i].0 - profile[i - 1].0, profile[i].1 - profile[i - 1].1))) }
            let whole = max(0.001, run[run.count - 1]), fitted = tile.x == 1 && tile.y == 1
            func angle(_ j: Int) -> Float { (Float(j) - 0.5) / Float(sides) * 2 * .pi }
            func spot(_ j: Int, _ i: Int) -> simd_float2 {
                if plain { return simd_float2(0.04, 0.5) }
                let u = turns.map { $0 * Float(j) / Float(sides) } ?? Float(j) / Float(sides) * 2 * .pi * widest / tile.x
                return simd_float2(u, fitted ? 1 - run[i] / whole : -run[i] / tile.y)
            }
            /// Out and up, square to the profile between two of its points.
            func slope(_ i: Int) -> simd_float2 {
                let d = simd_float2(profile[i + 1].0 - profile[i].0, profile[i + 1].1 - profile[i].1)
                return simd_length(d) < 1e-6 ? simd_float2(1, 0) : simd_normalize(simd_float2(d.y, -d.x))
            }
            func normal(_ s: simd_float2, _ t: Float) -> simd_float3 { simd_normalize(simd_float3(sin(t) * s.x, s.y, cos(t) * s.x)) }
            func point(_ i: Int, _ t: Float) -> simd_float3 { centre + simd_float3(sin(t) * profile[i].0, profile[i].1, cos(t) * profile[i].0) }

            if smooth {
                let start = UInt32(points.count), row = UInt32(sides + 1)
                for i in profile.indices {
                    let s = i == 0 ? slope(0) : i == profile.count - 1 ? slope(i - 1) : slope(i - 1) + slope(i)
                    for j in 0 ... sides { _ = add(point(i, angle(j)), normal(simd_normalize(s), angle(j)), spot(j, i), tints[i]) }
                }
                for i in 0 ..< UInt32(profile.count - 1) {
                    for j in 0 ..< UInt32(sides) { wind(start + i * row + j, start + i * row + j + 1, start + (i + 1) * row + j + 1, start + (i + 1) * row + j, true) }
                }
                return
            }
            for i in 0 ..< profile.count - 1 {
                let s = slope(i)
                if around {
                    let start = UInt32(points.count)
                    for k in [i, i + 1] {
                        for j in 0 ... sides { _ = add(point(k, angle(j)), normal(s, angle(j)), spot(j, k), tints[k]) }
                    }
                    let row = UInt32(sides + 1)
                    for j in 0 ..< UInt32(sides) { wind(start + j, start + j + 1, start + row + j + 1, start + row + j, true) }
                } else {
                    for j in 0 ..< sides {
                        quad(point(i, angle(j)), point(i, angle(j + 1)), point(i + 1, angle(j + 1)), point(i + 1, angle(j)), normal(s, angle(j) + .pi / Float(sides)),
                             uv: [spot(j, i), spot(j + 1, i), spot(j + 1, i + 1), spot(j, i + 1)], tints: [tints[i], tints[i], tints[i + 1], tints[i + 1]])
                    }
                }
            }
        }

        /// A rough ball, for the crown of a tree: no two alike.
        func blob(_ centre: simd_float3, _ radii: simd_float3, low: simd_float4, high: simd_float4, _ dice: inout Dice) {
            let start = UInt32(points.count)
            for unit in Self.ball.points {
                let p = unit * radii * (0.88 + dice.next() * 0.24)
                let t = max(0, min(1, unit.y * 0.55 + 0.45))
                _ = add(centre + p, simd_normalize(unit / radii), .zero, low + (high - low) * t)
            }
            indices.append(contentsOf: Self.ball.indices.map { $0 + start })
        }

        /// A ball of eighty triangles: a solid of twenty faces, each cut in four.
        private static let ball: (points: [simd_float3], indices: [UInt32]) = {
            let g: Float = (1 + Float(5).squareRoot()) / 2
            var points: [simd_float3] = [simd_float3(-1, g, 0), simd_float3(1, g, 0), simd_float3(-1, -g, 0), simd_float3(1, -g, 0), simd_float3(0, -1, g), simd_float3(0, 1, g),
                                         simd_float3(0, -1, -g), simd_float3(0, 1, -g), simd_float3(g, 0, -1), simd_float3(g, 0, 1), simd_float3(-g, 0, -1), simd_float3(-g, 0, 1)].map { simd_normalize($0) }
            let faces: [UInt32] = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
                                   3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
            var middles: [UInt64: UInt32] = [:]
            func middle(_ a: UInt32, _ b: UInt32) -> UInt32 {
                let key = UInt64(min(a, b)) << 32 | UInt64(max(a, b))
                if let known = middles[key] { return known }
                points.append(simd_normalize(points[Int(a)] + points[Int(b)]))
                middles[key] = UInt32(points.count - 1)
                return UInt32(points.count - 1)
            }
            var out: [UInt32] = []
            for i in stride(from: 0, to: faces.count, by: 3) {
                let (a, b, c) = (faces[i], faces[i + 1], faces[i + 2])
                let ab = middle(a, b), bc = middle(b, c), ca = middle(c, a)
                out += [a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca]
            }
            return (points, out)
        }()
    }
}

private extension simd_float4 {
    /// The same colour with less light on it.
    func shaded(_ k: Float) -> simd_float4 { simd_float4(x * k, y * k, z * k, w) }
}
