// The Prophet's Mosque in Madinah (al-Masjid an-Nabawi), built in code: a model to turn over in 3D and to
// stand on a table in AR. No file is loaded: the shapes are worked out here and the stone, the arches and
// the paving are drawn with Core Graphics, so it weighs nothing in the download.
//
// Measures are in metres and are the published ones, rounded: the great roof about 13 up, the six tall
// minarets about 105, the two of the first Saudi expansion about 72, the twenty-seven sliding domes 18
// across, the plaza's 250 umbrellas about 25 on a side and the twelve in the old courts 17 by 18.
//
// What is squared up, simplified or guessed, so that nobody takes it for a survey:
//  - The plan. The King Fahd expansion is a true rectangle (386 by 246) round a true rectangle for the old
//    mosque (100 by 163); the real old mosque narrows a little toward the north. The blocks that stand out
//    from the walls at the gates are placed by eye from a published plan.
//  - Heights inside a minaret (where each gallery comes) and the outline of the Green Dome are read off
//    photographs. The Green Dome is drawn about 10.7 across, and its finial comes to about 28 up.
//  - The Green Dome, the two minarets of the old hall and Bab as-Salam are set two or three metres off
//    where a rough plan puts them, so that each stands clear of the next as it does in photographs.
//  - The old hall's small domes stand in an even grid, all of one size; the real ones differ.
//  - The umbrellas keep one even grid, the same east and west, all open. Walks are left clear down the
//    middle and before the qiblah wall and the gates. The real plaza is not so regular.
//  - The green strips between the sliding domes follow photographs; the panels on the open roof and the
//    pattern of the paving are only in keeping.
//  - The arches on the walls are pictures, one bay repeated. Only piers, cornices and battlements stand out.
//  - The shadows on the roofs and the paving are painted, as the stage's own light would throw them.
//
// Nothing is written on it. The real walls carry ayat and names; a made-up imitation of that writing would
// be worse than none, so bands and panels are left plain. Nothing of the inside is drawn, and of the
// blessed chamber nothing but the dome above it, from outside.
//
// Axes: +x east, +z south, y up. The qiblah in Madinah is almost due south, so the qiblah wall is on +z.
import Foundation
import SceneKit
import simd

enum NabawiModel {
    /// One unit of the node `make()` gives back is this many metres.
    static let metresPerUnit: Float = 10

    // MARK: The plan, in metres

    /// The King Fahd expansion: half its width, its north and south walls, its roof.
    private static let wingX: Float = 193, wingNorth: Float = -140, wingSouth: Float = 106, wingRoof: Float = 13
    /// The old mosque inside it, whose south end stands out past the wings.
    private static let oldX: Float = 50, oldNorth: Float = -22, oldSouth: Float = 141, oldRoof: Float = 12.4
    /// The Ottoman prayer hall: its north edge, the wall that stands back behind the low arcade, its roof.
    private static let hallNorth: Float = 81, hallWall: Float = 136, hallRoof: Float = 11, arcadeRoof: Float = 7.2
    /// The two open courts, each this wide to either side and from north to south.
    private static let courtX: Float = 35
    private static let courts: [(north: Float, south: Float)] = [(3, 39), (43, 79)]
    /// The paving: half its width, half its depth, the round of its corners, and how far north its middle lies.
    private static let groundX: Float = 326, groundZ: Float = 282, groundCorner: Float = 110, groundNorth: Float = 18

    private static let greenDome = simd_float2(35, 127.5)
    private static let silverDome = simd_float2(8, 130)
    private static let mainMinaret = simd_float2(47.2, 132.3)
    private static let salamMinaret = simd_float2(-47.2, 132.7)
    private static let salamGateZ: Float = 124
    private static let tallMinarets: [simd_float2] = [
        simd_float2(-190.5, -137.5), simd_float2(190.5, -137.5), simd_float2(-190.5, 103.5), simd_float2(190.5, 103.5),
        simd_float2(-27, -137), simd_float2(27, -137),
    ]
    private static let middleMinarets: [simd_float2] = [simd_float2(-47.5, -19.5), simd_float2(47.5, -19.5)]
    private static let slidingDomes: [simd_float2] = {
        var places: [simd_float2] = []
        for side in [Float(-1), 1] {
            for x in [Float(166), 122, 78] { for z in [Float(-20), 30, 80] { places.append(simd_float2(side * x, z)) } }
        }
        for x in [Float(-44), 0, 44] { for z in [Float(-122), -86, -50] { places.append(simd_float2(x, z)) } }
        return places
    }()
    /// The blocks that stand out from the walls where the gates are: where the middle is, how wide, and the
    /// way the wall faces. The King Fahd Gate is not among them; it is a building of its own.
    private static let gates: [(middle: simd_float2, width: Float, out: simd_float2)] = [
        (simd_float2(-120, wingNorth), 58, simd_float2(0, -1)), (simd_float2(120, wingNorth), 58, simd_float2(0, -1)),
        (simd_float2(-wingX, -88), 58, simd_float2(-1, 0)), (simd_float2(wingX, -88), 58, simd_float2(1, 0)),
        (simd_float2(-wingX, 46), 58, simd_float2(-1, 0)), (simd_float2(wingX, 46), 58, simd_float2(1, 0)),
        (simd_float2(-120, wingSouth), 34, simd_float2(0, 1)), (simd_float2(120, wingSouth), 34, simd_float2(0, 1)),
    ]
    private static let gateDepth: Float = 3.6

    // MARK: What the stage asks for

    /// The named places, in the units of the node `make()` gives back.
    static let parts: [SitePart] = {
        func at(_ x: Float, _ y: Float, _ z: Float) -> simd_float3 { simd_float3(x, y, z) / metresPerUnit }
        let south = simd_float3(0, 0, 1), west = simd_float3(-1, 0, 0)
        return [
            SitePart(id: "greenDome", position: at(greenDome.x, 28.8, greenDome.y), rank: 0),
            SitePart(id: "rawdah", position: at(19, 15, 127.5), rank: 1),
            SitePart(id: "minarets", position: at(190.5, 106.5, 103.5), rank: 2),
            SitePart(id: "babAsSalam", position: at(-oldX - 2.6, 9.5, salamGateZ), rank: 3, facing: west),
            SitePart(id: "qiblah", position: at(0, 8.4, oldSouth + 0.6), rank: 4, facing: south),
            SitePart(id: "slidingDomes", position: at(122, 25.5, 30), rank: 5),
            SitePart(id: "umbrellas", position: at(238.5, 20, 53), rank: 6),
            SitePart(id: "oldHall", position: at(-20, 15, 105), rank: 7),
        ]
    }()

    /// Where an eye rests: south and a little east, so the Green Dome and the old hall are nearest and the
    /// tall minarets stand behind them.
    static let restTarget = simd_float3(0, 0.5, 1)
    static let restDistance: Float = 78
    static let restAzimuth: Float = 20
    static let restAltitude: Float = 37
    static let restHalfWidth: Float = 25.2
    static let radius: Float = 40

    // MARK: The model

    /// The model standing on y = 0, its middle at the origin, in scene units.
    static func make() -> SCNNode {
        let root = SCNNode()
        root.name = "nabawi"
        // Everything below is in metres; this one node makes it the size the stage works in.
        let site = SCNNode()
        site.simdScale = simd_float3(repeating: 1 / metresPerUnit)
        root.addChildNode(site)

        // Shapes are gathered by the surface they are made of, whatever they belong to, so the whole mosque
        // is a dozen or so draws however many arches and umbrellas it has.
        var stone = Shape()      // anything of one plain colour: the colour is in its corners
        var gold = Shape()
        var shafts = Shape(), oldShafts = Shape()

        site.adding(ground(), named: "ground")
        site.adding(roofs(), named: "roofs")

        wingWalls(into: site, stone: &stone, gold: &gold)
        oldMosque(into: site, stone: &stone, gold: &gold)
        slidingDomes(into: site, stone: &stone, gold: &gold)
        greenDome(into: site, stone: &stone, gold: &gold)
        silverDome(into: site, stone: &stone, gold: &gold)

        for place in tallMinarets { saudiMinaret(place, height: 105, girth: 1, shafts: &shafts, stone: &stone, gold: &gold) }
        for place in middleMinarets { saudiMinaret(place, height: 72, girth: 0.86, shafts: &shafts, stone: &stone, gold: &gold) }
        mainMinaret(shafts: &oldShafts, stone: &stone, gold: &gold)
        salamMinaret(shafts: &oldShafts, stone: &stone, gold: &gold)

        umbrellas(into: site, stone: &stone, gold: &gold)

        site.adding(SCNNode(geometry: shafts.geometry(picture(shaftPicture(), roughness: 0.75))), named: "minarets")
        site.adding(SCNNode(geometry: oldShafts.geometry(picture(oldShaftPicture(), roughness: 0.75))), named: "oldMinarets")
        site.adding(SCNNode(geometry: stone.geometry(ARDraw.lit(ARColor.white.platform, roughness: 0.8))), named: "stone")
        site.adding(SCNNode(geometry: gold.geometry(ARDraw.lit(ARColor.gold.platform, roughness: 0.3, metalness: 1))), named: "gold")
        return root
    }

    // MARK: Colours

    // Pale stone under the stage's two lights burns out to plain white, so every one of these is a good deal
    // darker than the stone it stands for.
    private static let cream = ARColor(0.74, 0.70, 0.62)
    private static let creamShade = ARColor(0.60, 0.55, 0.47)
    private static let rose = ARColor(0.64, 0.54, 0.46)
    private static let roseShade = ARColor(0.50, 0.41, 0.34)
    private static let white = ARColor(0.63, 0.63, 0.61)
    private static let dark = ARColor(0.15, 0.14, 0.14)
    private static let green = ARColor(0.035, 0.29, 0.18)

    // MARK: The wings

    private static func wingWalls(into site: SCNNode, stone: inout Shape, gold: inout Shape) {
        var walls = Shape(), portals = Shape()
        let bay: Float = 6
        /// A run of wall as seen from outside, left end first, with its piers and its battlement.
        func run(_ a: simd_float2, _ b: simd_float2, height: Float, portal: Bool = false) {
            let length = simd_distance(a, b), along = (b - a) / length
            let out = simd_float2(-along.y, along.x)
            let module: Float = portal ? 8 : bay
            let count = max(1, (length / module).rounded())
            if portal {
                portals.wall(a, b, 0, height, u: 0 ... count)
            } else {
                walls.wall(a, b, 0, height, u: 0 ... count)
            }
            let step = length / count
            for i in 0 ... Int(count) {
                let p = a + along * (Float(i) * step)
                stone.block(p + out * 0.25, along: along, width: portal ? 1.1 : 0.8, depth: 0.7, 0, height - 1.5, rose, below: roseShade)
            }
            // The cornice, the parapet over it and its battlement.
            let middle = (a + b) / 2
            stone.block(middle + out * 0.2, along: along, width: length + 1.0, depth: 1.5, height - 1.5, height - 0.9, cream)
            stone.block(middle - out * 0.1, along: along, width: length + 0.6, depth: 0.8, height - 0.9, height + 0.7, cream)
            battlement(a, b, height + 0.7, pitch: 3, into: &stone, cream)
        }
        let top = wingRoof + 0.5
        let n = wingNorth, s = wingSouth, x = wingX
        // Each side is left out where a gate block stands in front of it: nobody can see it there.
        run(simd_float2(-x, s), simd_float2(-oldX, s), height: top)
        run(simd_float2(oldX, s), simd_float2(x, s), height: top)
        run(simd_float2(x, s), simd_float2(x, n), height: top)
        run(simd_float2(x, n), simd_float2(34, n), height: top)
        run(simd_float2(-34, n), simd_float2(-x, n), height: top)
        run(simd_float2(-x, n), simd_float2(-x, s), height: top)

        for gate in gates {
            let out = gate.out, along = simd_float2(out.y, -out.x), half = gate.width / 2
            let left = gate.middle - along * half, right = gate.middle + along * half
            let high = top + 1.6
            run(left + out * gateDepth, right + out * gateDepth, height: high, portal: true)
            walls.wall(left - out * 1, left + out * gateDepth, 0, high, u: 0 ... 0.7)
            walls.wall(right + out * gateDepth, right - out * 1, 0, high, u: 0 ... 0.7)
            // Its back, above the roof.
            stone.block(gate.middle - out * 1, along: along, width: gate.width, depth: 0.7, wingRoof - 0.5, high + 0.7, cream)
            for end in [left, right] {
                stone.block(end + out * (gateDepth / 2 - 0.5), along: out, width: gateDepth + 1, depth: 0.7, high - 1.5, high + 0.7, cream)
            }
        }
        kingFahdGate(walls: &walls, portals: &portals, stone: &stone, gold: &gold)

        site.adding(SCNNode(geometry: walls.geometry(picture(wallPicture(), roughness: 0.85))), named: "walls")
        site.adding(SCNNode(geometry: portals.geometry(picture(portalPicture(), roughness: 0.8))), named: "portals")
    }

    /// The King Fahd Gate, in the middle of the north side between two minarets: a portal of its own, higher
    /// than the roof, with five domes in a row on it and one on each of the blocks at its ends.
    private static func kingFahdGate(walls: inout Shape, portals: inout Shape, stone: inout Shape, gold: inout Shape) {
        let front: Float = -147, back: Float = -124, high: Float = 17.5, ends: Float = 19
        // The middle, five doorways wide.
        portals.wall(simd_float2(20, front), simd_float2(-20, front), 0, high, u: 0 ... 5)
        let east = simd_float2(1, 0)
        for i in 0 ... 5 {
            stone.block(simd_float2(-20 + Float(i) * 8, front - 0.3), along: east, width: 1.1, depth: 0.8, 0, high - 1.6, rose, below: roseShade)
        }
        stone.block(simd_float2(0, front + 0.2), along: east, width: 40, depth: 1.6, high - 1.6, high + 0.9, cream)
        stone.block(simd_float2(0, (front + back) / 2 + 0.3), along: east, width: 40, depth: back - front - 0.6, 12, high, white, below: rose)
        stone.block(simd_float2(0, -136), along: east, width: 38, depth: 9.4, high, high + 1.4, cream)
        for i in -2 ... 2 { smallDome(simd_float3(Float(i) * 7.4, high + 1.4, -136), radius: 3.3, sides: 20, into: &stone, gold: &gold) }
        // The blocks at its ends, each with one tall arch, in front of the minarets.
        for side in [Float(-1), 1] {
            let left = side * 27 + 7, right = side * 27 - 7, face = front - 3
            portals.wall(simd_float2(left, face), simd_float2(right, face), 0, ends, u: 0 ... 1)
            walls.wall(simd_float2(left, front + 14), simd_float2(left, face), 0, ends, u: 0 ... 3)
            walls.wall(simd_float2(right, face), simd_float2(right, front + 14), 0, ends, u: 0 ... 3)
            stone.block(simd_float2(side * 27, (face + front + 14) / 2), along: east, width: 14.6, depth: 17.6, ends - 1.2, ends + 0.6, cream)
            stone.block(simd_float2(side * 27, front + 13.9), along: east, width: 13.9, depth: 0.3, 12, ends, rose)
            smallDome(simd_float3(side * 27, ends + 0.6, front + 1), radius: 3.6, sides: 20, into: &stone, gold: &gold)
        }
    }

    /// A row of low merlons along the top of a wall.
    private static func battlement(_ a: simd_float2, _ b: simd_float2, _ y: Float, pitch: Float, into stone: inout Shape, _ color: ARColor) {
        let length = simd_distance(a, b), along = (b - a) / length
        let count = max(1, Int(length / pitch))
        let step = length / Float(count)
        for i in 0 ..< count {
            stone.block(a + along * ((Float(i) + 0.5) * step), along: along, width: step * 0.55, depth: 0.45, y, y + pitch * 0.26, color)
        }
    }

    /// A small round dome on a low drum, with a gold point.
    private static func smallDome(_ foot: simd_float3, radius r: Float, sides: Int, drum: Float = 0.22, tint: ARColor? = nil,
                                  into stone: inout Shape, gold: inout Shape) {
        let color = tint ?? white
        stone.turned([(r * 1.04, 0), (r * 1.04, r * drum)], sides: sides, at: foot, color: color, below: creamShade)
        var outline: [(Float, Float)] = []
        let steps = sides > 14 ? 7 : 4
        for i in 0 ... steps {
            let t = Float(i) / Float(steps) * .pi / 2
            outline.append((r * cos(t), r * drum + r * 0.92 * sin(t)))
        }
        stone.turned(outline, sides: sides, at: foot, rounded: true, color: color)
        if sides > 14 { finial(foot + simd_float3(0, r * (drum + 0.9), 0), height: r * 0.55, into: &gold) }
    }

    // MARK: The sliding domes

    /// Twenty-seven domes that roll aside on rails to open the roof, each on a square lantern with openings
    /// under its eaves.
    private static func slidingDomes(into site: SCNNode, stone: inout Shape, gold: inout Shape) {
        var domes = Shape()
        let base: Float = 3.4
        var one = Shape()
        var outline: [(Float, Float)] = []
        for i in 0 ... 8 {
            let t = Float(i) / 8 * .pi / 2
            outline.append((8.3 * cos(t), 5.4 * sin(t)))
        }
        // Its picture is looked at from straight above: the pattern sits round the crown.
        one.turned(outline, sides: 36, at: simd_float3(0, base, 0), rounded: true, color: .white)
        one.placePicture { simd_float2($0.x / 17 + 0.5, $0.z / 17 + 0.5) }

        var lantern = Shape()
        let east = simd_float2(1, 0)
        lantern.block(simd_float2(0, 0), along: east, width: 16.6, depth: 16.6, 0, base - 0.7, ARColor(0.27, 0.23, 0.20), below: dark)
        for i in 0 ... 8 {
            let p = -8.4 + Float(i) * 16.8 / 8
            let wide: Float = i == 0 || i == 8 ? 1.3 : 0.6
            for side in [Float(-1), 1] {
                lantern.block(simd_float2(p, side * 8.4), along: east, width: wide, depth: 0.9, 0, base - 0.7, cream, below: creamShade)
                if i != 0, i != 8 {
                    lantern.block(simd_float2(side * 8.4, p), along: east, width: 0.9, depth: wide, 0, base - 0.7, cream, below: creamShade)
                }
            }
        }
        lantern.block(simd_float2(0, 0), along: east, width: 18.2, depth: 18.2, base - 0.7, base, cream)
        lantern.turned([(8.7, base), (8.7, base + 0.35), (8.3, base + 0.35)], sides: 36, at: .zero, color: creamShade)

        var point = Shape()
        finial(simd_float3(0, base + 5.3, 0), height: 2.4, into: &point)
        for place in slidingDomes {
            let at = simd_float3(place.x, wingRoof, place.y)
            domes.add(one, at: at)
            stone.add(lantern, at: at)
            gold.add(point, at: at)
        }
        site.adding(SCNNode(geometry: domes.geometry(picture(slidingDomePicture(), roughness: 0.6))), named: "slidingDomes")
    }

    // MARK: The old mosque

    private static func oldMosque(into site: SCNNode, stone: inout Shape, gold: inout Shape) {
        var arcade = Shape(), upper = Shape(), inner = Shape(), salam = Shape()
        let x = oldX, east = simd_float2(1, 0), south = simd_float2(0, 1)

        // The qiblah wall: a low arcade in front, and behind it the hall's own wall, higher and plainer.
        let bays: Float = 22
        arcade.wall(simd_float2(-x, oldSouth), simd_float2(x, oldSouth), 0, arcadeRoof, u: 0 ... bays)
        for i in 0 ... Int(bays) {
            stone.block(simd_float2(-x + Float(i) * 2 * x / bays, oldSouth + 0.12), along: east, width: 0.55, depth: 0.5, 0, 4.0, cream, below: creamShade)
        }
        stone.block(simd_float2(0, oldSouth), along: east, width: 2 * x + 0.8, depth: 1.0, arcadeRoof - 0.7, arcadeRoof + 0.5, cream)
        battlement(simd_float2(-x, oldSouth), simd_float2(x, oldSouth), arcadeRoof + 0.5, pitch: 1.3, into: &stone, cream)
        for side in [Float(-1), 1] {
            let a = simd_float2(side * x, hallWall), b = simd_float2(side * x, oldSouth)
            if side < 0 { arcade.wall(a, b, 0, arcadeRoof, u: 0 ... 1) } else { arcade.wall(b, a, 0, arcadeRoof, u: 0 ... 1) }
            stone.block(simd_float2(side * x, (hallWall + oldSouth) / 2), along: south, width: oldSouth - hallWall, depth: 0.8, arcadeRoof - 0.7, arcadeRoof + 0.5, cream)
        }
        let wallTop = hallRoof + 1.0
        upper.wall(simd_float2(-x, hallWall), simd_float2(x, hallWall), 4, wallTop, u: 0 ... 100 / 9)
        for (a, b) in [(simd_float2(-x, wingSouth), simd_float2(-x, hallWall)), (simd_float2(x, hallWall), simd_float2(x, wingSouth))] {
            upper.wall(a, b, 4, wallTop, u: 0 ... 30 / 9)
            upper.wall(a, b, 0, 4, u: 0 ... 30 / 9, v: 0.63 ... 0.98)
        }
        // The parapet of the hall, all round it, with the pointed battlement it is known by.
        func parapet(_ a: simd_float2, _ b: simd_float2, _ from: Float, _ to: Float, merlons: Bool) {
            let along = simd_normalize(b - a)
            stone.block((a + b) / 2, along: along, width: simd_distance(a, b) + 0.7, depth: 0.7, from, to, rose, top: cream)
            if merlons { battlement(a, b, to, pitch: 1.3, into: &stone, cream) }
        }
        parapet(simd_float2(-x, hallWall), simd_float2(x, hallWall), wallTop - 0.4, wallTop + 0.4, merlons: true)
        parapet(simd_float2(-x, wingSouth), simd_float2(-x, hallWall), wallTop - 0.4, wallTop + 0.4, merlons: true)
        parapet(simd_float2(x, wingSouth), simd_float2(x, hallWall), wallTop - 0.4, wallTop + 0.4, merlons: true)
        // Where the old mosque and the wings meet, a low wall runs along the roof.
        for side in [Float(-1), 1] { parapet(simd_float2(side * x, oldNorth), simd_float2(side * x, wingSouth), hallRoof - 0.5, wingRoof + 1.3, merlons: false) }
        parapet(simd_float2(-x, oldNorth), simd_float2(x, oldNorth), oldRoof - 0.5, wingRoof + 1.3, merlons: false)
        parapet(simd_float2(-x, hallNorth), simd_float2(x, hallNorth), hallRoof - 0.5, oldRoof + 1.0, merlons: false)

        // The two open courts, arches all round them.
        for court in courts {
            let n = court.north, s = court.south, c = courtX
            inner.wall(simd_float2(c, s), simd_float2(-c, s), 0.3, oldRoof, u: 0 ... 14)
            inner.wall(simd_float2(-c, n), simd_float2(c, n), 0.3, oldRoof, u: 0 ... 14)
            inner.wall(simd_float2(-c, s), simd_float2(-c, n), 0.3, oldRoof, u: 0 ... 7)
            inner.wall(simd_float2(c, n), simd_float2(c, s), 0.3, oldRoof, u: 0 ... 7)
            for z in [n, s] { stone.block(simd_float2(0, z), along: east, width: 2 * c + 0.8, depth: 0.8, oldRoof - 0.5, oldRoof + 0.9, cream) }
            for side in [Float(-1), 1] { stone.block(simd_float2(side * c, (n + s) / 2), along: south, width: s - n, depth: 0.8, oldRoof - 0.5, oldRoof + 0.9, cream) }
        }

        // The hall's roof of small domes. The grid is left open where the two great domes, the minarets and
        // the walls stand.
        var small = Shape(), none = Shape()
        smallDome(.zero, radius: 2.2, sides: 12, drum: 0.3, tint: ARColor(0.62, 0.63, 0.64), into: &small, gold: &none)
        let pitchX: Float = 5.4, pitchZ: Float = 4.85
        for column in -8 ... 8 {
            for row in 0 ... 10 {
                let p = simd_float2(Float(column) * pitchX, 84.6 + Float(row) * pitchZ)
                if simd_distance(p, greenDome) < 10.4 || simd_distance(p, silverDome) < 6.6 { continue }
                if simd_distance(p, mainMinaret) < 6.2 || simd_distance(p, salamMinaret) < 5.8 { continue }
                stone.add(small, at: simd_float3(p.x, hallRoof, p.y))
            }
        }

        // Bab as-Salam, the Gate of Peace: a doorway in a frame of its own on the west wall, beside its minaret.
        let gateZ = salamGateZ, gateHalf: Float = 4.6, face = -x - 1.6
        salam.wall(simd_float2(face, gateZ - gateHalf), simd_float2(face, gateZ + gateHalf), 0, 10.4, u: 0 ... 1)
        stone.block(simd_float2(-x - 0.4, gateZ), along: south, width: 2 * gateHalf, depth: 1.8, 0, 10.4, cream, below: creamShade)
        stone.block(simd_float2(-x - 0.8, gateZ), along: south, width: 2 * gateHalf + 0.9, depth: 2.6, 10.4, 11.3, cream)
        battlement(simd_float2(-x - 1.5, gateZ - gateHalf), simd_float2(-x - 1.5, gateZ + gateHalf), 11.3, pitch: 1.3, into: &stone, cream)

        site.adding(SCNNode(geometry: arcade.geometry(picture(arcadePicture(), roughness: 0.85))), named: "qiblahArcade")
        site.adding(SCNNode(geometry: upper.geometry(picture(hallWallPicture(), roughness: 0.85))), named: "hallWalls")
        site.adding(SCNNode(geometry: inner.geometry(picture(courtPicture(), roughness: 0.85))), named: "courtWalls")
        site.adding(SCNNode(geometry: salam.geometry(picture(salamPicture(), roughness: 0.8))), named: "babAsSalam")
    }

    // MARK: The Green Dome

    /// The dome, on its two rings of blind arches, on a white plastered base with its corners cut.
    private static func greenDome(into site: SCNNode, stone: inout Shape, gold: inout Shape) {
        var dome = Shape()
        let foot = simd_float3(greenDome.x, hallRoof, greenDome.y)
        let plaster = ARColor(0.66, 0.66, 0.65), plasterShade = ARColor(0.50, 0.50, 0.50)
        // The base: eight sided, with a buttress on each side and a small round window between.
        stone.turned([(8.3, 0), (7.9, 1.5), (7.35, 2.5), (7.0, 3.35)], sides: 8, at: foot, turn: .pi / 8, faceted: true, color: plaster, below: plasterShade)
        for i in 0 ..< 8 {
            let t = Float(i) / 8 * 2 * .pi
            let out = simd_float2(sin(t), cos(t)), along = simd_float2(cos(t), -sin(t))
            let near = greenDome + out * 7.35
            for side in [Float(-1), 1] {
                // A buttress that leans on the wall: a slope between two upright cheeks.
                let middle = near + along * side * 1.9
                func p(_ across: Float, _ away: Float, _ up: Float) -> simd_float3 {
                    let q = middle + along * across * 0.55 + out * away
                    return simd_float3(q.x, hallRoof + up, q.y)
                }
                stone.face(p(-1, 1.15, 0), p(1, 1.15, 0), p(1, 1.0, 0.7), p(-1, 1.0, 0.7), [plasterShade, plasterShade, plaster, plaster])
                stone.face(p(-1, 1.0, 0.7), p(1, 1.0, 0.7), p(1, -0.35, 2.7), p(-1, -0.35, 2.7), plaster)
                for edge in [Float(-1), 1] {
                    let low = [p(edge, 0, 0), p(edge, 1.15, 0), p(edge, 1.0, 0.7), p(edge, -0.35, 2.7)]
                    if edge > 0 { stone.face(low[1], low[0], low[3], low[2], plaster) } else { stone.face(low[0], low[1], low[2], low[3], plaster) }
                }
            }
            stone.disc(simd_float3(near.x + out.x * 0.24, hallRoof + 1.5, near.y + out.y * 0.24), facing: simd_float3(out.x, 0.18, out.y), radius: 0.56, sides: 14, green)
            stone.disc(simd_float3(near.x + out.x * 0.27, hallRoof + 1.5, near.y + out.y * 0.27), facing: simd_float3(out.x, 0.18, out.y), radius: 0.36, sides: 14, ARColor(0.03, 0.08, 0.06))
        }
        // The painted part. The picture is one eighth of the way round, repeated; its lower half is the two
        // rings of arches and the eaves under them, its upper half the dome with its seams.
        let y0: Float = 3.2
        dome.turned([(6.95, y0), (7.0, y0 + 0.16), (6.2, y0 + 0.45)], sides: 48, at: foot, color: ARColor(0.8, 0.8, 0.8), u: 0 ... 8, v: 0.985 ... 0.995)
        dome.turned([(6.2, y0 + 0.45), (6.1, y0 + 2.35)], sides: 48, at: foot, color: .white, u: 0 ... 8, v: 0.75 ... 0.98)
        dome.turned([(6.1, y0 + 2.35), (5.72, y0 + 2.5)], sides: 48, at: foot, color: .white, u: 0 ... 8, v: 0.985 ... 0.995)
        dome.turned([(5.72, y0 + 2.5), (5.6, y0 + 4.35)], sides: 48, at: foot, color: .white, u: 0 ... 8, v: 0.52 ... 0.75)
        dome.turned([(5.6, y0 + 4.35), (5.74, y0 + 4.45), (5.7, y0 + 4.62), (5.3, y0 + 4.72)], sides: 48, at: foot, color: .white, u: 0 ... 8, v: 0.985 ... 0.995)
        let spring = y0 + 4.7
        let outline: [(Float, Float)] = [
            (5.27, 0), (5.36, 0.5), (5.37, 0.95), (5.31, 1.5), (5.19, 2.0), (4.98, 2.5), (4.68, 3.0), (4.28, 3.5), (3.78, 4.0),
            (3.16, 4.5), (2.42, 5.0), (1.62, 5.45), (0.92, 5.8), (0.42, 6.06), (0.3, 6.2),
        ]
        dome.turned(outline.map { ($0.0, $0.1 + spring) }, sides: 64, at: foot, rounded: true, color: .white, u: 0 ... 8, v: 0.0 ... 0.5)
        // Its finial: a ribbed cup, then balls one above the other.
        let tip = foot + simd_float3(0, spring + 5.85, 0)
        gold.turned([(0.62, 0), (0.5, 0.28), (0.26, 0.5), (0.13, 0.62)], sides: 14, at: tip, rounded: true, color: .white)
        finial(tip + simd_float3(0, 0.55, 0), height: 2.5, sides: 12, into: &gold)

        let surface = picture(greenDomePicture(), roughness: 0.42)
        site.adding(SCNNode(geometry: dome.geometry(surface)), named: "greenDome")
    }

    // MARK: The silver dome

    /// The lead-grey dome over the mihrab, on a white drum with arched windows.
    private static func silverDome(into site: SCNNode, stone: inout Shape, gold: inout Shape) {
        let foot = simd_float3(silverDome.x, hallRoof, silverDome.y)
        let plaster = ARColor(0.65, 0.65, 0.64)
        stone.turned([(4.0, 0), (4.0, 2.5), (4.2, 2.6), (4.2, 2.9), (3.6, 3.0)], sides: 24, at: foot, color: plaster, below: creamShade)
        for i in 0 ..< 12 {
            let t = (Float(i) + 0.5) / 12 * 2 * .pi
            let out = simd_float3(sin(t), 0, cos(t)), place = foot + out * 4.03
            stone.arch(place + simd_float3(0, 0.7, 0), facing: out, width: 0.95, height: 1.5, dark)
        }
        var dome = Shape()
        let outline: [(Float, Float)] = [(3.6, 0), (3.66, 0.5), (3.6, 1.0), (3.42, 1.5), (3.1, 2.05), (2.62, 2.6), (2.0, 3.1), (1.3, 3.5), (0.62, 3.82), (0.2, 4.0)]
        // The lead lies in long gores, pinched where two meet.
        dome.turned(outline.map { ($0.0, $0.1 + 3.0) }, sides: 80, at: foot, rounded: true, gores: 20, color: .white)
        site.adding(SCNNode(geometry: dome.geometry(ARDraw.lit(ARColor(0.62, 0.65, 0.68).platform, roughness: 0.42, metalness: 0.55))), named: "silverDome")
        finial(foot + simd_float3(0, 6.9, 0), height: 1.9, sides: 10, into: &gold)
    }

    // MARK: The minarets

    /// One of the Saudi minarets: a square stage, an eight sided one, a round one patterned in zigzags, a
    /// slender one of tall openings, then a neck, a bulb and the crescent, with a gallery between each two.
    private static func saudiMinaret(_ place: simd_float2, height: Float, girth g: Float, shafts: inout Shape, stone: inout Shape, gold: inout Shape) {
        let foot = simd_float3(place.x, 0, place.y)
        // Heights as shares of the whole, read off photographs.
        func y(_ share: Float) -> Float { share * height }
        let s2 = Float(2).squareRoot()
        shafts.turned([(3.05 * g * s2, 0), (2.95 * g * s2, y(0.262))], sides: 4, at: foot, turn: .pi / 4, faceted: true, color: .white, u: 0 ... 4, v: 0.002 ... 0.262)
        gallery(foot, from: y(0.255), inner: 2.95 * g, outer: 4.25 * g, height: 4.6 * g, sides: 8, turn: .pi / 8, into: &stone)
        shafts.turned([(2.9 * g, y(0.28)), (2.75 * g, y(0.472))], sides: 8, at: foot, turn: .pi / 8, faceted: true, color: .white, u: 0 ... 4, v: 0.268 ... 0.53)
        gallery(foot, from: y(0.462), inner: 2.72 * g, outer: 3.75 * g, height: 3.7 * g, sides: 16, into: &stone)
        shafts.turned([(2.45 * g, y(0.485)), (2.35 * g, y(0.638))], sides: 24, at: foot, color: .white, u: 0 ... 4, v: 0.536 ... 0.79)
        gallery(foot, from: y(0.63), inner: 2.32 * g, outer: 3.2 * g, height: 3.0 * g, sides: 16, into: &stone)
        shafts.turned([(1.95 * g, y(0.65)), (1.85 * g, y(0.772))], sides: 16, at: foot, color: .white, u: 0 ... 4, v: 0.798 ... 0.998)
        gallery(foot, from: y(0.765), inner: 1.8 * g, outer: 2.45 * g, height: 2.4 * g, sides: 16, into: &stone)
        // The neck draws in, then the bulb.
        let neck: [(Float, Float)] = [(1.5, 0.785), (1.35, 0.82), (0.95, 0.85), (0.62, 0.866), (0.95, 0.874), (1.2, 0.89), (1.22, 0.902),
                                      (1.0, 0.92), (0.6, 0.936), (0.24, 0.946)]
        stone.turned(neck.map { ($0.0 * g, y($0.1)) }, sides: 16, at: foot, rounded: true, color: cream)
        crescent(foot + simd_float3(0, y(0.943), 0), height: height - y(0.943), into: &gold)
    }

    /// The minaret beside the Green Dome (ar-Ra'isiyyah), in the older manner: a square stage with panels, a
    /// gallery on brackets, eight sides in dark and light zigzags, two lesser stages, a bulb.
    private static func mainMinaret(shafts: inout Shape, stone: inout Shape, gold: inout Shape) {
        let foot = simd_float3(mainMinaret.x, 0, mainMinaret.y), s2 = Float(2).squareRoot()
        let pale = ARColor(0.78, 0.75, 0.68)
        shafts.turned([(3.0 * s2, 10.5), (2.95 * s2, 23.6)], sides: 4, at: foot, turn: .pi / 4, faceted: true, color: .white, u: 0 ... 4, v: 0.002 ... 0.37)
        gallery(foot, from: 23.2, inner: 2.95, outer: 3.95, height: 3.1, sides: 4, turn: .pi / 4, color: pale, into: &stone)
        shafts.turned([(2.3, 25), (2.2, 32.2)], sides: 8, at: foot, turn: .pi / 8, faceted: true, color: .white, u: 0 ... 4, v: 0.38 ... 0.61)
        gallery(foot, from: 31.6, inner: 2.2, outer: 3.0, height: 2.6, sides: 16, color: pale, into: &stone)
        shafts.turned([(1.85, 33), (1.75, 38.4)], sides: 8, at: foot, turn: .pi / 8, faceted: true, color: .white, u: 0 ... 4, v: 0.62 ... 0.8)
        gallery(foot, from: 37.8, inner: 1.75, outer: 2.4, height: 2.2, sides: 16, color: pale, into: &stone)
        shafts.turned([(1.3, 39), (1.25, 42.4)], sides: 16, at: foot, color: .white, u: 0 ... 4, v: 0.81 ... 0.99)
        stone.turned([(1.45, 42.3), (1.45, 42.7), (1.1, 42.9), (1.0, 43.8), (0.62, 44.4), (0.55, 44.7), (0.82, 45.2), (0.85, 45.7), (0.62, 46.3), (0.2, 46.8)],
                     sides: 16, at: foot, rounded: true, color: pale)
        crescent(foot + simd_float3(0, 46.7, 0), height: 3.6, into: &gold)
    }

    /// The minaret over Bab as-Salam: a plain square shaft with two galleries, a white round stage and the
    /// tall green cone that tells it from all the others.
    private static func salamMinaret(shafts: inout Shape, stone: inout Shape, gold: inout Shape) {
        let foot = simd_float3(salamMinaret.x, 0, salamMinaret.y), s2 = Float(2).squareRoot()
        let pale = ARColor(0.76, 0.72, 0.64)
        shafts.turned([(2.6 * s2, 10.5), (2.4 * s2, 21.6)], sides: 4, at: foot, turn: .pi / 4, faceted: true, color: .white, u: 0 ... 4, v: 0.002 ... 0.37)
        gallery(foot, from: 21, inner: 2.4, outer: 3.3, height: 2.8, sides: 4, turn: .pi / 4, color: pale, into: &stone)
        shafts.turned([(1.75 * s2, 22.6), (1.7 * s2, 27.6)], sides: 4, at: foot, turn: .pi / 4, faceted: true, color: .white, u: 0 ... 4, v: 0.62 ... 0.8)
        gallery(foot, from: 27.1, inner: 1.75, outer: 2.6, height: 2.5, sides: 16, color: pale, into: &stone)
        stone.turned([(1.45, 28.6), (1.4, 33.2)], sides: 20, at: foot, color: ARColor(0.67, 0.67, 0.65))
        stone.turned([(1.62, 33.1), (1.62, 33.4), (1.45, 33.6), (0.24, 42.6)], sides: 20, at: foot, color: green.mixed(with: .white, 0.03))
        finial(foot + simd_float3(0, 42.5, 0), height: 2.8, sides: 10, into: &gold)
    }

    /// A gallery round a minaret: it swells out from the shaft on rows of small brackets, then a railing.
    private static func gallery(_ foot: simd_float3, from y: Float, inner: Float, outer: Float, height h: Float, sides: Int, turn: Float = 0,
                                color: ARColor? = nil, into stone: inout Shape) {
        let color = color ?? cream, shade = color.mixed(with: creamShade, 0.75)
        // A square or eight sided gallery is measured across its flats, as the stage under it is.
        let k: Float = sides <= 8 ? 1 / cos(.pi / Float(sides)) : 1
        let a = inner * k, b = outer * k, faceted = sides <= 8
        let mid = a + (b - a) * 0.45
        stone.turned([(a, y), (mid, y + h * 0.24)], sides: sides, at: foot, turn: turn, faceted: faceted, color: shade)
        stone.turned([(mid, y + h * 0.24), (mid, y + h * 0.3), (b, y + h * 0.52)], sides: sides, at: foot, turn: turn, faceted: faceted, color: shade.mixed(with: color, 0.4))
        stone.turned([(b, y + h * 0.52), (b * 1.03, y + h * 0.56), (b * 1.03, y + h * 0.62), (b, y + h * 0.62)], sides: sides, at: foot, turn: turn, faceted: faceted, color: color)
        // The railing: a pale band with a darker line of piercing in it, and its rim.
        stone.turned([(b * 0.99, y + h * 0.62), (b * 0.99, y + h * 0.88)], sides: sides, at: foot, turn: turn, faceted: faceted, color: shade)
        stone.turned([(b * 1.02, y + h * 0.88), (b * 1.02, y + h * 0.98), (b * 0.93, y + h * 0.98), (b * 0.93, y + h * 0.62), (a * 0.7, y + h * 0.62)],
                     sides: sides, at: foot, turn: turn, faceted: faceted, color: color)
        // Posts along the railing, and small brackets under the floor.
        let posts = sides <= 8 ? sides * (sides == 4 ? 5 : 2) : sides
        for i in 0 ..< posts {
            let t = turn + (Float(i) + (sides <= 8 ? 0 : 0.5)) / Float(posts) * 2 * .pi
            // How far out the edge is in this direction: a polygon's flats are nearer than its corners.
            let step = 2 * Float.pi / Float(sides)
            let within = (t - turn).truncatingRemainder(dividingBy: step) - step / 2
            let reach = sides <= 8 ? b * cos(step / 2) / cos(within) : b
            let out = simd_float2(sin(t), cos(t)), at = simd_float2(foot.x, foot.z)
            stone.block(at + out * reach, along: simd_float2(out.y, -out.x), width: h * 0.10, depth: h * 0.10, y + h * 0.62, y + h * 1.06, color)
            stone.block(at + out * (reach * 0.86), along: simd_float2(out.y, -out.x), width: h * 0.13, depth: h * 0.3, y + h * 0.18, y + h * 0.5, color)
        }
    }

    /// Gold balls threaded on a point.
    private static func finial(_ foot: simd_float3, height h: Float, sides: Int = 6, into gold: inout Shape) {
        // As shares: how far out of the widest ball, how high of the whole.
        let full: [(Float, Float)] = [(0.5, 0), (0.35, 0.08), (1, 0.17), (1.05, 0.22), (0.35, 0.33), (0.3, 0.38), (0.72, 0.46), (0.72, 0.5),
                                      (0.26, 0.59), (0.24, 0.64), (0.46, 0.7), (0.4, 0.76), (0.14, 0.84), (0, 1)]
        let plain: [(Float, Float)] = [(0.45, 0), (1.1, 0.24), (0.3, 0.45), (0.6, 0.62), (0, 1)]
        let outline = (sides > 8 ? full : plain).map { ($0.0 * h * 0.13, $0.1 * h) }
        gold.turned(outline, sides: sides, at: foot, rounded: true, color: .white)
    }

    /// A finial that carries a crescent, its horns up.
    private static func crescent(_ foot: simd_float3, height h: Float, into gold: inout Shape) {
        let ring = h * 0.17
        let w = h * 0.09
        let stem: [(Float, Float)] = [(0.7, 0), (1, 0.1), (0.35, 0.2), (0.8, 0.3), (0.3, 0.4), (0.55, 0.48), (0.2, 0.56), (0.2, 0.68)]
        gold.turned(stem.map { ($0.0 * w, $0.1 * h) }, sides: 8, at: foot, rounded: true, color: .white)
        // Thickest at the bottom and drawn to nothing at the horns. It faces the qiblah, as they do.
        let centre = foot + simd_float3(0, h * 0.68 + ring, 0)
        var last: (outer: simd_float2, inner: simd_float2)?
        let steps = 18, half = h * 0.022
        for i in 0 ... steps {
            let t = Float(i) / Float(steps) * 2 - 1
            let angle = -Float.pi / 2 + t * .pi * 0.86
            let thick = ring * 0.42 * (1 - t * t) + ring * 0.03
            let way = simd_float2(cos(angle), sin(angle))
            let now = (outer: way * ring, inner: way * (ring - thick))
            if let before = last {
                func p(_ q: simd_float2, _ z: Float) -> simd_float3 { centre + simd_float3(q.x, q.y, z) }
                gold.face(p(before.outer, half), p(now.outer, half), p(now.inner, half), p(before.inner, half), .white)
                gold.face(p(now.outer, -half), p(before.outer, -half), p(before.inner, -half), p(now.inner, -half), .white)
                gold.face(p(before.outer, -half), p(now.outer, -half), p(now.outer, half), p(before.outer, half), .white)
                gold.face(p(before.inner, half), p(now.inner, half), p(now.inner, -half), p(before.inner, -half), .white)
            }
            last = now
        }
    }

    // MARK: The umbrellas

    /// The grid the plaza's umbrellas stand in, which its paving follows.
    private static let umbrellaPitch: Float = 26.5

    /// Where the plaza's umbrellas stand: four deep all round the building, the same to the east as to the
    /// west, and five more on each side of the way up to the King Fahd Gate: 250 in all. A walk is left open
    /// down the middle, a forecourt before that gate, and the ground before the qiblah wall and Bab as-Salam.
    private static let umbrellaPlaces: [simd_float2] = {
        var found: [simd_float2] = []
        for column in 1 ... 11 {
            for row in -10 ... 8 {
                let underRoof = column <= 7 && (-5 ... 4).contains(row)
                let besideHall = (row == 5 && column <= 3) || (row == 6 && column <= 2)
                let forecourt = row == -6 && column == 1
                let corner = column == 11 && (row == -9 || row == 8)
                if underRoof || besideHall || forecourt || corner || (row == -10 && column > 5) { continue }
                for side in [Float(-1), 1] { found.append(simd_float2(side * Float(column), Float(row)) * umbrellaPitch) }
            }
        }
        return found
    }()

    private static func umbrellas(into site: SCNNode, stone: inout Shape, gold: inout Shape) {
        var canopies = Shape()
        func make(width: simd_float2, edge: Float, pole: Bool) -> (canopy: Shape, pole: Shape, point: Shape) {
            var canopy = Shape(), stem = Shape(), point = Shape()
            // A cloth funnel: it springs from the mast, sweeps up and out, and runs nearly level to its edge,
            // where it hangs in scallops between the tips of the arms.
            let spokes = 32
            let rings: [(share: Float, drop: Float)] = [(0.07, 3.6), (0.13, 2.1), (0.25, 0.95), (0.5, 0.25), (1, 0)]
            func at(_ ring: Int, _ spoke: Int) -> simd_float3 {
                let t = Float(spoke) / Float(spokes) * 2 * .pi
                let way = simd_float2(sin(t), cos(t))
                // Round at the mast, square at the edge.
                let square = way / max(abs(way.x), abs(way.y))
                let k = rings[ring].share
                var p = simd_mix(way, square, simd_float2(repeating: min(1, k * 1.3))) * k
                var y = edge - rings[ring].drop
                if ring == rings.count - 1, spoke % 2 == 1 { p *= 0.955 }
                if ring == rings.count - 1, spoke % 2 == 0 { y += 0.25 }
                return simd_float3(p.x * width.x / 2, y, p.y * width.y / 2)
            }
            for ring in 0 ..< rings.count - 1 {
                for spoke in 0 ..< spokes {
                    let a = at(ring, spoke), b = at(ring, spoke + 1), c = at(ring + 1, spoke + 1), d = at(ring + 1, spoke)
                    canopy.face(a, d, c, b, .white)
                }
            }
            canopy.placePicture { simd_float2($0.x / width.x + 0.5, $0.z / width.y + 0.5) }
            canopy.smoothNormals()
            if pole {
                stem.turned([(0.85, 0), (0.8, 1.6), (0.5, 1.7), (0.5, edge - 5.4), (0.9, edge - 4.6), (0.6, edge - 3.4)], sides: 6, at: .zero, color: ARColor(0.62, 0.55, 0.46), below: creamShade)
            } else {
                stem.turned([(0.4, 0.3), (0.36, edge - 3.4)], sides: 8, at: .zero, color: cream, below: creamShade)
            }
            stem.turned([(0.3, edge - 3.6), (0.25, edge + 0.6)], sides: 6, at: .zero, color: creamShade)
            finial(simd_float3(0, edge + 0.3, 0), height: 2.3, into: &point)
            return (canopy, stem, point)
        }
        // Two heights, turn and turn about, as the real ones are so that their edges can overlap.
        let kinds = [make(width: simd_float2(25, 25), edge: 14.3, pole: true), make(width: simd_float2(25, 25), edge: 15.1, pole: true)]
        for place in umbrellaPlaces {
            let column = Int((place.x / umbrellaPitch).rounded()), row = Int((place.y / umbrellaPitch).rounded())
            let kind = kinds[abs(column + row) % 2], at = simd_float3(place.x, 0, place.y)
            canopies.add(kind.canopy, at: at)
            stone.add(kind.pole, at: at)
            gold.add(kind.point, at: at)
        }
        let court = make(width: simd_float2(18, 17), edge: 14, pole: false)
        for place in courtUmbrellas {
            let at = simd_float3(place.x, 0, place.y)
            canopies.add(court.canopy, at: at)
            stone.add(court.pole, at: at)
            gold.add(court.point, at: at)
        }
        let cloth = picture(canopyPicture(), roughness: 0.9)
        cloth.isDoubleSided = true
        site.adding(SCNNode(geometry: canopies.geometry(cloth)), named: "umbrellas")
    }

    /// The twelve in the old mosque's courts: three by two in each.
    private static let courtUmbrellas: [simd_float2] = courts.flatMap { court -> [simd_float2] in
        let middle = (court.north + court.south) / 2
        return [Float(-1), 0, 1].flatMap { x in [Float(-1), 1].map { simd_float2(x * 23.3, middle + $0 * 9) } }
    }

    // MARK: The ground and the roofs

    /// Which way the stage's own light throws a shadow: north and west, this far for each metre of height.
    private static let shadow = simd_float2(-0.488, -0.524)

    /// The paving, fading out at its rim so that in a room it melts into the real floor.
    private static func ground() -> SCNNode {
        var shape = Shape()
        // Rings of a rectangle with round corners, the last of them clear.
        let spokes = 72
        func rim(_ inset: Float, _ i: Int) -> simd_float3 {
            let t = Float(i) / Float(spokes) * 2 * .pi
            let way = simd_float2(sin(t), cos(t))
            let half = simd_float2(groundX - inset, groundZ - inset), corner = max(1, groundCorner - inset)
            // Walk out along the line until the rounded rectangle is met.
            var low: Float = 0, high: Float = 600
            for _ in 0 ..< 18 {
                let r = (low + high) / 2
                let q = simd_abs(way * r) - half + corner
                let d = simd_length(simd_max(q, .zero)) + min(max(q.x, q.y), 0) - corner
                if d < 0 { low = r } else { high = r }
            }
            return simd_float3(way.x * low, 0, way.y * low - groundNorth)
        }
        let insets: [(Float, Float)] = [(60, 1), (34, 1), (22, 0.75), (9, 0.22), (0, 0)]
        let clear: (Float) -> ARColor = { ARColor(1, 1, 1, CGFloat($0)) }
        for i in 0 ..< spokes {
            shape.triangle(simd_float3(0, 0, -groundNorth), rim(insets[0].0, i), rim(insets[0].0, i + 1), .white)
            for k in 0 ..< insets.count - 1 {
                shape.face(rim(insets[k].0, i), rim(insets[k + 1].0, i), rim(insets[k + 1].0, i + 1), rim(insets[k].0, i + 1),
                           [clear(insets[k].1), clear(insets[k + 1].1), clear(insets[k + 1].1), clear(insets[k].1)])
            }
        }
        shape.placePicture { simd_float2($0.x / umbrellaPitch + 0.5, $0.z / umbrellaPitch + 0.5) }
        shape.placeSecond { simd_float2($0.x / (2 * groundX) + 0.5, ($0.z + groundNorth) / (2 * groundZ) + 0.5) }
        // Its own colour whatever the light, like the Kaaba's floor: a pale floor under two lights burns out,
        // and its paving and the shadows painted on it are lost.
        let material = ARDraw.flat(pavingPicture() as Any, doubleSided: true)
        tile(material.diffuse)
        material.multiply.contents = groundShade()
        material.multiply.mappingChannel = 1
        material.multiply.mipFilter = .linear
        let node = SCNNode(geometry: shape.geometry(material))
        node.simdPosition.y = 0.03
        node.renderingOrder = -10
        return node
    }

    /// Every flat roof, and the floors of the two courts, under one picture laid over the whole from above.
    private static func roofs() -> SCNNode {
        var shape = Shape()
        func flat(_ x0: Float, _ x1: Float, _ z0: Float, _ z1: Float, _ y: Float) {
            shape.face(simd_float3(x0, y, z1), simd_float3(x1, y, z1), simd_float3(x1, y, z0), simd_float3(x0, y, z0), .white)
        }
        let x = wingX, o = oldX, c = courtX
        flat(-x, x, wingNorth, oldNorth, wingRoof)
        flat(-x, -o, oldNorth, wingSouth, wingRoof)
        flat(o, x, oldNorth, wingSouth, wingRoof)
        for gate in gates {
            let along = simd_abs(simd_float2(gate.out.y, gate.out.x)) * gate.width / 2, end = gate.middle + gate.out * gateDepth
            let low = simd_min(gate.middle, end) - along, high = simd_max(gate.middle, end) + along
            flat(low.x, high.x, low.y, high.y, wingRoof + 1.2)
        }
        flat(-o, o, oldNorth, courts[0].north, oldRoof)
        for side in [Float(-1), 1] { flat(min(side * o, side * c), max(side * o, side * c), courts[0].north, hallNorth, oldRoof) }
        flat(-c, c, courts[0].south, courts[1].north, oldRoof)
        flat(-c, c, courts[1].south, hallNorth, oldRoof)
        flat(-o, o, hallNorth, hallWall, hallRoof)
        flat(-o, o, hallWall, oldSouth, arcadeRoof)
        for court in courts { flat(-c, c, court.north, court.south, 0.3) }
        shape.placePicture { simd_float2($0.x / 18, $0.z / 18) }
        shape.placeSecond { simd_float2($0.x / 400 + 0.5, $0.z / 300 + 0.5) }
        let material = ARDraw.flat(slabPicture() as Any, doubleSided: false, depth: true)
        tile(material.diffuse)
        material.multiply.contents = roofShade()
        material.multiply.mappingChannel = 1
        material.multiply.mipFilter = .linear
        return SCNNode(geometry: shape.geometry(material))
    }

    private static func tile(_ property: SCNMaterialProperty) {
        property.wrapS = .repeat
        property.wrapT = .repeat
        property.mipFilter = .linear
        property.maxAnisotropy = 8
    }

    /// A picture as a lit surface that repeats along its wall.
    private static func picture(_ image: CGImage?, roughness: CGFloat) -> SCNMaterial {
        let material = ARDraw.lit(image as Any, roughness: roughness)
        tile(material.diffuse)
        return material
    }
}

// MARK: - The pictures

extension NabawiModel {
    /// The same scatter every time, so the stones never change between two looks at it.
    private struct Scatter {
        var state: UInt64
        mutating func next() -> CGFloat {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((state >> 33) % 10_000) / 10_000
        }
    }

    /// A picture of a piece of wall `size` metres across and high, `pixels` wide.
    private static func surface(_ size: CGSize, pixels: CGFloat, _ base: ARColor, _ draw: (CGContext, CGSize) -> Void) -> CGImage? {
        ARDraw.image(size, scale: pixels / size.width, opaque: true) { context, size in
            context.setFillColor(base.cg)
            context.fill(CGRect(origin: .zero, size: size))
            draw(context, size)
        }
    }

    /// Courses of cut stone, a shade apart from each other.
    private static func courses(_ context: CGContext, _ rect: CGRect, _ color: ARColor, high: CGFloat, long: CGFloat, seed: UInt64) {
        var scatter = Scatter(state: seed)
        var y = rect.minY, odd = false
        context.saveGState()
        context.clip(to: rect)
        while y < rect.maxY {
            var x = rect.minX - (odd ? long / 2 : 0)
            while x < rect.maxX {
                let shade = scatter.next() * 0.10
                context.setFillColor(color.mixed(with: .black, shade).cg)
                context.fill(CGRect(x: x + high * 0.03, y: y + high * 0.03, width: long - high * 0.06, height: high * 0.94))
                x += long
            }
            y += high
            odd.toggle()
        }
        context.restoreGState()
    }

    /// The outline of a pointed arch standing on `bottom`, its sides straight up to where it springs.
    private static func archPath(middle: CGFloat, bottom: CGFloat, width: CGFloat, height: CGFloat) -> CGPath {
        let half = width / 2, spring = bottom - height + half * 1.15, top = bottom - height
        let path = CGMutablePath()
        path.move(to: CGPoint(x: middle - half, y: bottom))
        path.addLine(to: CGPoint(x: middle - half, y: spring))
        path.addCurve(to: CGPoint(x: middle, y: top), control1: CGPoint(x: middle - half, y: spring - half * 0.62), control2: CGPoint(x: middle - half * 0.42, y: top + half * 0.16))
        path.addCurve(to: CGPoint(x: middle + half, y: spring), control1: CGPoint(x: middle + half * 0.42, y: top + half * 0.16), control2: CGPoint(x: middle + half, y: spring - half * 0.62))
        path.addLine(to: CGPoint(x: middle + half, y: bottom))
        path.closeSubpath()
        return path
    }

    private static func fill(_ context: CGContext, _ path: CGPath, _ color: ARColor) {
        context.addPath(path)
        context.setFillColor(color.cg)
        context.fillPath()
    }

    private static func line(_ context: CGContext, _ path: CGPath, _ color: ARColor, _ width: CGFloat) {
        context.addPath(path)
        context.setStrokeColor(color.cg)
        context.setLineWidth(width)
        context.strokePath()
    }

    /// The stones of an arch, dark and pale in turn, as the arches of this mosque are.
    private static func voussoirs(_ context: CGContext, middle: CGFloat, bottom: CGFloat, width: CGFloat, height: CGFloat, band: CGFloat, _ one: ARColor, _ two: ARColor) {
        let outer = archPath(middle: middle, bottom: bottom, width: width + band * 2, height: height + band)
        let half = width / 2, spring = bottom - height + half * 1.15
        fill(context, outer, one)
        context.saveGState()
        context.addPath(outer)
        context.clip()
        context.setFillColor(two.cg)
        let count = 13, centre = CGPoint(x: middle, y: spring), far = width * 1.4
        for i in stride(from: 0, to: count, by: 2) {
            let a = -CGFloat.pi * CGFloat(i) / CGFloat(count), b = -CGFloat.pi * CGFloat(i + 1) / CGFloat(count)
            context.move(to: centre)
            context.addLine(to: CGPoint(x: centre.x + cos(a) * far, y: centre.y + sin(a) * far))
            context.addLine(to: CGPoint(x: centre.x + cos(b) * far, y: centre.y + sin(b) * far))
            context.closePath()
            context.fillPath()
        }
        context.restoreGState()
    }

    /// A pierced screen: two sets of slanting bars.
    private static func lattice(_ context: CGContext, in path: CGPath, back: ARColor, bars: ARColor, pitch: CGFloat) {
        fill(context, path, back)
        let box = path.boundingBox
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.setStrokeColor(bars.cg)
        context.setLineWidth(pitch * 0.3)
        var x = box.minX - box.height
        while x < box.maxX + box.height {
            context.move(to: CGPoint(x: x, y: box.minY))
            context.addLine(to: CGPoint(x: x + box.height, y: box.maxY))
            context.move(to: CGPoint(x: x, y: box.maxY))
            context.addLine(to: CGPoint(x: x + box.height, y: box.minY))
            x += pitch
        }
        context.strokePath()
        context.restoreGState()
    }

    /// Darker toward the ground, where the light is lost between the wall and the paving.
    private static func footShade(_ context: CGContext, _ size: CGSize, from: CGFloat, _ depth: CGFloat) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let fade = CGGradient(colorsSpace: space, colors: [ARColor(0.1, 0.07, 0.04, 0).cg, ARColor(0.1, 0.07, 0.04, depth).cg] as CFArray, locations: [0, 1]) else { return }
        context.drawLinearGradient(fade, start: CGPoint(x: 0, y: from), end: CGPoint(x: 0, y: size.height), options: [])
    }

    /// One bay of the wings' walls: a tall blind arch with a screen in it, a pair of small windows above.
    fileprivate static func wallPicture() -> CGImage? {
        surface(CGSize(width: 6, height: 13.5), pixels: 256, roseShade) { context, size in
            courses(context, CGRect(origin: .zero, size: size), rose, high: 0.6, long: 1.5, seed: 7)
            let bottom = size.height - 1.1
            voussoirs(context, middle: 3, bottom: bottom, width: 3.3, height: 6.9, band: 0.42, cream, ARColor(0.50, 0.36, 0.29))
            let arch = archPath(middle: 3, bottom: bottom, width: 3.3, height: 6.9)
            lattice(context, in: arch, back: ARColor(0.20, 0.17, 0.15), bars: ARColor(0.42, 0.35, 0.28), pitch: 0.42)
            // Its lower part is closed with a dark door leaf between two slim columns.
            context.setFillColor(ARColor(0.17, 0.12, 0.09).cg)
            context.fill(CGRect(x: 1.55, y: bottom - 3.1, width: 2.9, height: 3.1))
            context.setFillColor(ARColor(0.55, 0.45, 0.30).cg)
            context.fill(CGRect(x: 1.35, y: bottom - 3.35, width: 3.3, height: 0.25))
            context.fill(CGRect(x: 2.96, y: bottom - 3.1, width: 0.08, height: 3.1))
            // The string course and the small windows over it.
            context.setFillColor(cream.cg)
            context.fill(CGRect(x: 0, y: 4.0, width: 6, height: 0.35))
            for x in [CGFloat(1.7), 3, 4.3] {
                fill(context, archPath(middle: x, bottom: 3.75, width: 0.95, height: 1.75), cream)
                fill(context, archPath(middle: x, bottom: 3.7, width: 0.66, height: 1.5), dark)
            }
            context.setFillColor(creamShade.cg)
            context.fill(CGRect(x: 0, y: 1.5, width: 6, height: 0.12))
            context.setFillColor(roseShade.mixed(with: .black, 0.15).cg)
            context.fill(CGRect(x: 0, y: size.height - 1.1, width: 6, height: 1.1))
            footShade(context, size, from: size.height * 0.45, 0.4)
        }
    }

    /// One doorway of a gate: a high pointed arch with a screen over the doors.
    fileprivate static func portalPicture() -> CGImage? {
        surface(CGSize(width: 8, height: 15), pixels: 384, rose) { context, size in
            courses(context, CGRect(origin: .zero, size: size), rose, high: 0.6, long: 1.6, seed: 21)
            let bottom = size.height - 0.3
            context.setFillColor(cream.cg)
            context.fill(CGRect(x: 0.9, y: 2.4, width: 6.2, height: size.height - 2.4))
            context.setFillColor(creamShade.cg)
            context.fill(CGRect(x: 1.1, y: 2.6, width: 5.8, height: 0.12))
            voussoirs(context, middle: 4, bottom: bottom, width: 4.4, height: 10.4, band: 0.6, ARColor(0.70, 0.66, 0.58), ARColor(0.42, 0.30, 0.24))
            let arch = archPath(middle: 4, bottom: bottom, width: 4.4, height: 10.4)
            lattice(context, in: arch, back: ARColor(0.10, 0.09, 0.09), bars: ARColor(0.38, 0.31, 0.22), pitch: 0.5)
            context.setFillColor(ARColor(0.20, 0.12, 0.08).cg)
            context.fill(CGRect(x: 1.95, y: bottom - 5.0, width: 4.1, height: 5.0))
            context.setFillColor(ARColor(0.66, 0.51, 0.25).cg)
            context.fill(CGRect(x: 1.8, y: bottom - 5.3, width: 4.4, height: 0.3))
            context.fill(CGRect(x: 3.95, y: bottom - 5.0, width: 0.1, height: 5.0))
            for x in [CGFloat(2.95), 5.05] {
                for y in [CGFloat(1.3), 2.6, 3.9] {
                    context.addPath(CGPath(rect: CGRect(x: x - 0.7, y: bottom - y - 0.45, width: 1.4, height: 1.0), transform: nil))
                }
            }
            context.setStrokeColor(ARColor(0.60, 0.46, 0.22).cg)
            context.setLineWidth(0.07)
            context.strokePath()
            footShade(context, size, from: size.height * 0.5, 0.35)
        }
    }

    /// One bay of the low arcade before the qiblah wall: a round-headed arch, its head filled with a screen.
    fileprivate static func arcadePicture() -> CGImage? {
        surface(CGSize(width: 4.545, height: 7.2), pixels: 384, ARColor(0.71, 0.66, 0.58)) { context, size in
            courses(context, CGRect(origin: .zero, size: size), ARColor(0.73, 0.68, 0.60), high: 0.45, long: 1.1, seed: 33)
            let middle = size.width / 2, bottom = size.height - 0.25
            let head = CGMutablePath()
            let spring: CGFloat = 3.1
            head.addArc(center: CGPoint(x: middle, y: spring), radius: 1.72, startAngle: 0, endAngle: .pi, clockwise: true)
            head.closeSubpath()
            let ring = CGMutablePath()
            ring.addArc(center: CGPoint(x: middle, y: spring), radius: 1.92, startAngle: 0, endAngle: .pi, clockwise: true)
            line(context, ring, ARColor(0.56, 0.49, 0.41), 0.10)
            context.setFillColor(ARColor(0.62, 0.57, 0.50).cg)
            context.fill(CGRect(x: middle - 1.72, y: spring, width: 3.44, height: bottom - spring))
            lattice(context, in: head, back: ARColor(0.27, 0.29, 0.31), bars: ARColor(0.62, 0.60, 0.55), pitch: 0.36)
            // The panel that fills the arch below its screen, and the bar between them.
            context.setFillColor(ARColor(0.68, 0.64, 0.57).cg)
            context.fill(CGRect(x: middle - 1.45, y: spring + 0.35, width: 2.9, height: bottom - spring - 0.35))
            context.setStrokeColor(ARColor(0.55, 0.50, 0.43).cg)
            context.setLineWidth(0.05)
            for x in [middle - 0.72, middle, middle + 0.72] {
                context.move(to: CGPoint(x: x, y: spring + 0.35))
                context.addLine(to: CGPoint(x: x, y: bottom))
            }
            context.stroke(CGRect(x: middle - 1.45, y: spring + 0.35, width: 2.9, height: bottom - spring - 0.35))
            context.strokePath()
            context.setFillColor(ARColor(0.76, 0.72, 0.65).cg)
            context.fill(CGRect(x: middle - 1.8, y: spring, width: 3.6, height: 0.22))
            // A small rosette in each spandrel.
            for x in [CGFloat(0), size.width] {
                for (radius, color) in [(CGFloat(0.34), ARColor(0.58, 0.51, 0.43)), (0.24, ARColor(0.76, 0.71, 0.63)), (0.09, ARColor(0.55, 0.48, 0.40))] {
                    context.setFillColor(color.cg)
                    context.fillEllipse(in: CGRect(x: x - radius, y: 1.72 - radius, width: radius * 2, height: radius * 2))
                }
            }
            footShade(context, size, from: size.height * 0.6, 0.3)
        }
    }

    /// The hall's own wall: fine rose courses, a moulding, and here and there a pair of narrow windows.
    fileprivate static func hallWallPicture() -> CGImage? {
        surface(CGSize(width: 9, height: 8), pixels: 512, ARColor(0.52, 0.42, 0.36)) { context, size in
            courses(context, CGRect(origin: .zero, size: size), ARColor(0.63, 0.51, 0.44), high: 0.4, long: 1.0, seed: 51)
            for y in [CGFloat(4.75), 7.9] {
                context.setFillColor(ARColor(0.70, 0.62, 0.54).cg)
                context.fill(CGRect(x: 0, y: y, width: 9, height: 0.16))
                context.setFillColor(ARColor(0.40, 0.31, 0.26).cg)
                context.fill(CGRect(x: 0, y: y + 0.16, width: 9, height: 0.07))
            }
            context.setFillColor(ARColor(0.58, 0.46, 0.39).cg)
            context.fill(CGRect(x: 3.1, y: 2.0, width: 2.8, height: 2.5))
            for x in [CGFloat(3.95), 5.05] {
                fill(context, archPath(middle: x, bottom: 4.4, width: 0.85, height: 2.0), ARColor(0.70, 0.62, 0.54))
                fill(context, archPath(middle: x, bottom: 4.35, width: 0.56, height: 1.75), ARColor(0.18, 0.14, 0.13))
            }
        }
    }

    /// One arch of the courts: stripes of dark and pale stone round a deep shade.
    fileprivate static func courtPicture() -> CGImage? {
        surface(CGSize(width: 5, height: 12.1), pixels: 256, ARColor(0.70, 0.66, 0.59)) { context, size in
            courses(context, CGRect(origin: .zero, size: size), ARColor(0.71, 0.67, 0.60), high: 0.5, long: 1.25, seed: 77)
            voussoirs(context, middle: 2.5, bottom: size.height, width: 3.5, height: 8.6, band: 0.62, ARColor(0.76, 0.73, 0.67), ARColor(0.24, 0.20, 0.19))
            fill(context, archPath(middle: 2.5, bottom: size.height, width: 3.5, height: 8.6), ARColor(0.13, 0.11, 0.10))
            context.setFillColor(ARColor(0.62, 0.58, 0.50).cg)
            for x in [CGFloat(0), 4.3] { context.fill(CGRect(x: x, y: 5.6, width: 0.7, height: 6.5)) }
            context.setFillColor(ARColor(0.55, 0.43, 0.22).cg)
            for x in [CGFloat(0), 4.25] { context.fill(CGRect(x: x, y: 5.3, width: 0.75, height: 0.5)) }
            context.setFillColor(ARColor(0.52, 0.42, 0.34).cg)
            context.fill(CGRect(x: 0, y: 1.9, width: 5, height: 0.14))
            context.fill(CGRect(x: 0, y: 0.9, width: 5, height: 0.14))
        }
    }

    /// The doorway of Bab as-Salam: one arch in a pale frame, panels left plain.
    fileprivate static func salamPicture() -> CGImage? {
        surface(CGSize(width: 9.2, height: 10.4), pixels: 512, cream) { context, size in
            courses(context, CGRect(origin: .zero, size: size), ARColor(0.75, 0.71, 0.63), high: 0.5, long: 1.3, seed: 91)
            context.setFillColor(ARColor(0.66, 0.60, 0.51).cg)
            context.fill(CGRect(x: 0.7, y: 0.8, width: 7.8, height: 1.3))
            context.setStrokeColor(ARColor(0.62, 0.48, 0.24).cg)
            context.setLineWidth(0.09)
            context.stroke(CGRect(x: 0.7, y: 0.8, width: 7.8, height: 1.3))
            context.stroke(CGRect(x: 0.95, y: 2.5, width: 7.3, height: 7.9))
            let bottom = size.height
            voussoirs(context, middle: 4.6, bottom: bottom, width: 4.2, height: 6.9, band: 0.65, ARColor(0.78, 0.75, 0.68), ARColor(0.40, 0.28, 0.23))
            let arch = archPath(middle: 4.6, bottom: bottom, width: 4.2, height: 6.9)
            lattice(context, in: arch, back: ARColor(0.12, 0.10, 0.09), bars: ARColor(0.46, 0.36, 0.20), pitch: 0.45)
            context.setFillColor(ARColor(0.22, 0.13, 0.08).cg)
            context.fill(CGRect(x: 2.55, y: bottom - 4.2, width: 4.1, height: 4.2))
            context.setFillColor(ARColor(0.68, 0.53, 0.26).cg)
            context.fill(CGRect(x: 2.5, y: bottom - 4.45, width: 4.2, height: 0.25))
            context.fill(CGRect(x: 4.56, y: bottom - 4.2, width: 0.08, height: 4.2))
            context.setStrokeColor(ARColor(0.62, 0.48, 0.23).cg)
            context.setLineWidth(0.06)
            for x in [CGFloat(3.55), 5.65] { for y in [CGFloat(0.5), 1.7, 2.9] { context.stroke(CGRect(x: x - 0.75, y: bottom - y - 1.0, width: 1.5, height: 1.0)) } }
        }
    }

    // MARK: Minarets

    /// Zigzags one above the other, filling `rect`: `across` of them side by side, `up` rows of the dark one.
    private static func zigzags(_ context: CGContext, _ rect: CGRect, across: Int, up: Int, _ dark: ARColor, _ pale: ARColor) {
        context.setFillColor(pale.cg)
        context.fill(rect)
        context.saveGState()
        context.clip(to: rect)
        let wide = rect.width / CGFloat(across), row = rect.height / CGFloat(up), rise = row * 0.75
        context.setFillColor(dark.cg)
        for r in -1 ... up {
            let y = rect.minY + CGFloat(r) * row
            context.move(to: CGPoint(x: rect.minX, y: y + rise))
            for i in 0 ..< across {
                context.addLine(to: CGPoint(x: rect.minX + (CGFloat(i) + 0.5) * wide, y: y))
                context.addLine(to: CGPoint(x: rect.minX + CGFloat(i + 1) * wide, y: y + rise))
            }
            for i in (0 ..< across).reversed() {
                context.addLine(to: CGPoint(x: rect.minX + CGFloat(i + 1) * wide, y: y + rise + row * 0.5))
                context.addLine(to: CGPoint(x: rect.minX + (CGFloat(i) + 0.5) * wide, y: y + row * 0.5))
            }
            context.addLine(to: CGPoint(x: rect.minX, y: y + rise + row * 0.5))
            context.closePath()
            context.fillPath()
        }
        context.restoreGState()
    }

    /// The stages of the Saudi minarets, one under the other. Across, it is a quarter of the way round.
    fileprivate static func shaftPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 512, height: 1024), scale: 1, opaque: true) { context, size in
            let stoneColor = ARColor(0.72, 0.67, 0.58), line2 = ARColor(0.56, 0.50, 0.42)
            let blue = ARColor(0.44, 0.49, 0.54)
            context.setFillColor(stoneColor.cg)
            context.fill(CGRect(origin: .zero, size: size))
            courses(context, CGRect(x: 0, y: 0, width: 512, height: 1024), stoneColor, high: 8, long: 64, seed: 5)
            // The square stage: a long sunk panel on each face, above the roof.
            for (inset, color) in [(CGFloat(0), ARColor(0.62, 0.56, 0.47)), (16, stoneColor)] {
                fill(context, archPath(middle: 256, bottom: 118 - inset * 0.2, width: 300 - inset * 2, height: 88 - inset * 0.6), color)
            }
            fill(context, archPath(middle: 256, bottom: 112, width: 90, height: 52), ARColor(0.24, 0.20, 0.18))
            context.setFillColor(line2.cg)
            for y in [CGFloat(20), 126, 134] { context.fill(CGRect(x: 0, y: y, width: 512, height: 3)) }
            // Eight sides: on each a tall opening, a roundel over it, an arch in relief under the gallery.
            for i in 0 ..< 2 {
                let m = CGFloat(i) * 256 + 128
                context.setFillColor(line2.cg)
                context.fill(CGRect(x: m - 128, y: 274, width: 5, height: 270))
                context.fill(CGRect(x: m + 123, y: 274, width: 5, height: 270))
                fill(context, archPath(middle: m, bottom: 532, width: 170, height: 96), ARColor(0.77, 0.73, 0.65))
                fill(context, archPath(middle: m, bottom: 530, width: 116, height: 80), ARColor(0.20, 0.17, 0.16))
                context.setFillColor(blue.cg)
                context.fill(CGRect(x: m - 118, y: 408, width: 236, height: 10))
                context.fillEllipse(in: CGRect(x: m - 62, y: 372, width: 124, height: 26))
                context.setFillColor(ARColor(0.25, 0.22, 0.21).cg)
                context.fillEllipse(in: CGRect(x: m - 34, y: 378, width: 68, height: 14))
                fill(context, archPath(middle: m, bottom: 356, width: 150, height: 66), ARColor(0.60, 0.54, 0.46))
                fill(context, archPath(middle: m, bottom: 354, width: 92, height: 50), ARColor(0.26, 0.22, 0.20))
            }
            // The round stage: bands of blue-grey, zigzags between them.
            zigzags(context, CGRect(x: 0, y: 584, width: 512, height: 188), across: 4, up: 11, blue, ARColor(0.77, 0.73, 0.65))
            for (y, h) in [(CGFloat(548), CGFloat(34)), (776, 34)] {
                context.setFillColor(blue.mixed(with: .black, 0.12).cg)
                context.fill(CGRect(x: 0, y: y, width: 512, height: h))
            }
            context.setFillColor(ARColor(0.78, 0.74, 0.66).cg)
            for y in [CGFloat(582), 772] { context.fill(CGRect(x: 0, y: y, width: 512, height: 4)) }
            // The slender stage: tall openings between slim columns.
            for i in 0 ..< 2 {
                let m = CGFloat(i) * 256 + 128
                fill(context, archPath(middle: m, bottom: 1000, width: 190, height: 160), ARColor(0.78, 0.74, 0.66))
                fill(context, archPath(middle: m, bottom: 1000, width: 142, height: 146), ARColor(0.21, 0.18, 0.17))
            }
        }
    }

    /// The stages of the two older minarets.
    fileprivate static func oldShaftPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 512, height: 1024), scale: 1, opaque: true) { context, size in
            let pale = ARColor(0.76, 0.72, 0.64), relief = ARColor(0.58, 0.51, 0.42), deep = ARColor(0.20, 0.17, 0.16)
            context.setFillColor(relief.cg)
            context.fill(CGRect(origin: .zero, size: size))
            courses(context, CGRect(x: 0, y: 0, width: 512, height: 1024), pale, high: 16, long: 62, seed: 13)
            // The square stage: a row of blind arches under the gallery, a balcony window, sunk panels.
            for i in 0 ..< 4 {
                let m = CGFloat(i) * 104 + 100
                fill(context, archPath(middle: m, bottom: 78, width: 82, height: 60), relief)
                fill(context, archPath(middle: m, bottom: 78, width: 60, height: 48), pale)
            }
            context.setFillColor(relief.cg)
            for y in [CGFloat(88), 250, 372] { context.fill(CGRect(x: 0, y: y, width: 512, height: 5)) }
            fill(context, archPath(middle: 256, bottom: 236, width: 190, height: 132), relief)
            fill(context, archPath(middle: 256, bottom: 236, width: 158, height: 118), ARColor(0.80, 0.77, 0.70))
            fill(context, archPath(middle: 256, bottom: 230, width: 78, height: 86), deep)
            for x in [CGFloat(82), 430] {
                context.setStrokeColor(relief.cg)
                context.setLineWidth(5)
                context.stroke(CGRect(x: x - 36, y: 116, width: 72, height: 112))
                context.strokeEllipse(in: CGRect(x: x - 20, y: 152, width: 40, height: 40))
            }
            context.stroke(CGRect(x: 60, y: 268, width: 392, height: 90))
            // Eight sides in charcoal and white, with an arch on each at the foot.
            zigzags(context, CGRect(x: 0, y: 388, width: 512, height: 160), across: 8, up: 8, ARColor(0.24, 0.20, 0.19), ARColor(0.80, 0.78, 0.73))
            context.setFillColor(pale.cg)
            context.fill(CGRect(x: 0, y: 548, width: 512, height: 82))
            for i in 0 ..< 2 {
                let m = CGFloat(i) * 256 + 128
                fill(context, archPath(middle: m, bottom: 626, width: 130, height: 70), relief)
                fill(context, archPath(middle: m, bottom: 626, width: 92, height: 58), deep)
            }
            // The next stage, with a door on each side.
            for i in 0 ..< 2 {
                let m = CGFloat(i) * 256 + 128
                fill(context, archPath(middle: m, bottom: 806, width: 160, height: 130), relief)
                fill(context, archPath(middle: m, bottom: 806, width: 130, height: 118), pale)
                fill(context, archPath(middle: m, bottom: 806, width: 88, height: 96), deep)
                context.setFillColor(relief.cg)
                context.fill(CGRect(x: m - 128, y: 650, width: 256, height: 6))
            }
            // And the last, narrow openings all round.
            for i in 0 ..< 2 {
                let m = CGFloat(i) * 256 + 128
                fill(context, archPath(middle: m, bottom: 1000, width: 150, height: 130), ARColor(0.80, 0.77, 0.70))
                fill(context, archPath(middle: m, bottom: 1000, width: 108, height: 114), deep)
            }
        }
    }

    // MARK: Domes and cloth

    /// A sliding dome from straight above: pale, with a blue-grey star of petals round its crown.
    fileprivate static func slidingDomePicture() -> CGImage? {
        ARDraw.image(CGSize(width: 512, height: 512), scale: 1, opaque: true) { context, size in
            context.setFillColor(ARColor(0.63, 0.61, 0.57).cg)
            context.fill(CGRect(origin: .zero, size: size))
            context.translateBy(x: 256, y: 256)
            let blue = ARColor(0.24, 0.32, 0.41), soft = ARColor(0.42, 0.48, 0.52), rib = ARColor(0.50, 0.47, 0.42)
            context.setStrokeColor(rib.cg)
            context.setLineWidth(2)
            for i in 0 ..< 24 {
                let t = CGFloat(i) / 24 * 2 * .pi
                context.move(to: CGPoint(x: cos(t) * 150, y: sin(t) * 150))
                context.addLine(to: CGPoint(x: cos(t) * 256, y: sin(t) * 256))
            }
            context.strokePath()
            func petals(_ count: Int, from: CGFloat, to: CGFloat, wide: CGFloat, turn: CGFloat, _ color: ARColor, stroke: CGFloat? = nil) {
                for i in 0 ..< count {
                    let t = (CGFloat(i) + turn) / CGFloat(count) * 2 * .pi
                    func p(_ r: CGFloat, _ side: CGFloat) -> CGPoint { CGPoint(x: cos(t) * r - sin(t) * side, y: sin(t) * r + cos(t) * side) }
                    let middle = from + (to - from) * 0.6
                    context.move(to: p(from, 0))
                    context.addLine(to: p(middle, wide))
                    context.addLine(to: p(to, 0))
                    context.addLine(to: p(middle, -wide))
                    context.closePath()
                }
                if let stroke {
                    context.setStrokeColor(color.cg)
                    context.setLineWidth(stroke)
                    context.strokePath()
                } else {
                    context.setFillColor(color.cg)
                    context.fillPath()
                }
            }
            petals(12, from: 30, to: 168, wide: 24, turn: 0, soft)
            petals(12, from: 46, to: 146, wide: 14, turn: 0, blue)
            petals(12, from: 104, to: 196, wide: 17, turn: 0.5, soft, stroke: 5)
            context.setStrokeColor(blue.cg)
            context.setLineWidth(6)
            context.strokeEllipse(in: CGRect(x: -214, y: -214, width: 428, height: 428))
            context.setLineWidth(2.5)
            context.strokeEllipse(in: CGRect(x: -226, y: -226, width: 452, height: 452))
            context.setFillColor(ARColor(0.62, 0.52, 0.30).cg)
            context.fillEllipse(in: CGRect(x: -24, y: -24, width: 48, height: 48))
        }
    }

    /// One eighth of the way round the Green Dome: six seams of lead over two rings of blind arches.
    fileprivate static func greenDomePicture() -> CGImage? {
        ARDraw.image(CGSize(width: 512, height: 1024), scale: 1, opaque: true) { context, size in
            let light = green.mixed(with: .white, 0.10), deep = green.mixed(with: .black, 0.38), darkest = green.mixed(with: .black, 0.68)
            context.setFillColor(green.cg)
            context.fill(CGRect(origin: .zero, size: size))
            // The paint is not perfectly even: long faint streaks down it.
            var scatter = Scatter(state: 3)
            for _ in 0 ..< 60 {
                let x = scatter.next() * 512, w = 3 + scatter.next() * 14
                context.setFillColor((scatter.next() > 0.5 ? light : deep).opacity(0.16).cg)
                context.fill(CGRect(x: x, y: scatter.next() * 300, width: w, height: 80 + scatter.next() * 180))
            }
            // The seams, each a dark line with its lit edge beside it, and the laps between sheets.
            for i in 0 ..< 6 {
                let x = (CGFloat(i) + 0.5) * 512 / 6
                context.setFillColor(deep.cg)
                context.fill(CGRect(x: x + 3, y: 0, width: 5, height: 512))
                context.setFillColor(light.cg)
                context.fill(CGRect(x: x - 3, y: 0, width: 5, height: 512))
            }
            context.setFillColor(deep.opacity(0.8).cg)
            for y in [CGFloat(250), 340, 424] { context.fill(CGRect(x: 0, y: y, width: 512, height: 3)) }
            // Little scallops where the dome springs.
            for i in 0 ..< 12 {
                let m = (CGFloat(i) + 0.5) * 512 / 12
                line(context, archPath(middle: m, bottom: 512, width: 34, height: 34), deep, 4)
            }
            /// A blind arch: its hollow, dark on the side the light comes from, and its raised edge.
            func niche(_ middle: CGFloat, bottom: CGFloat, width: CGFloat, height: CGFloat) {
                fill(context, archPath(middle: middle, bottom: bottom + 3, width: width + 20, height: height + 12), light)
                fill(context, archPath(middle: middle, bottom: bottom, width: width + 6, height: height + 3), deep)
                fill(context, archPath(middle: middle, bottom: bottom, width: width - 8, height: height - 8), darkest)
            }
            // The upper ring: small arches in pairs.
            for i in 0 ..< 2 {
                let m = CGFloat(i) * 256 + 128
                for d in [CGFloat(-44), 44] { niche(m + d, bottom: 712, width: 44, height: 92) }
                context.setFillColor(light.cg)
                context.fill(CGRect(x: m - 131, y: 540, width: 6, height: 222))
            }
            context.setFillColor(deep.cg)
            for y in [CGFloat(538), 586, 744] { context.fill(CGRect(x: 0, y: y, width: 512, height: 6)) }
            context.setFillColor(light.cg)
            for y in [CGFloat(544), 592, 750] { context.fill(CGRect(x: 0, y: y, width: 512, height: 4)) }
            // The lower ring: one broad arch to a bay, and a pier between two bays.
            for i in 0 ..< 2 {
                let m = CGFloat(i) * 256 + 128
                niche(m, bottom: 968, width: 86, height: 128)
                context.setFillColor(light.cg)
                context.fill(CGRect(x: m - 134, y: 772, width: 12, height: 226))
                context.setFillColor(deep.cg)
                context.fill(CGRect(x: m - 122, y: 772, width: 5, height: 226))
            }
            context.setFillColor(deep.cg)
            for y in [CGFloat(772), 806, 986] { context.fill(CGRect(x: 0, y: y, width: 512, height: 6)) }
            context.setFillColor(green.cg)
            context.fill(CGRect(x: 0, y: 1004, width: 512, height: 20))
        }
    }

    /// An umbrella from straight above: white cloth over sixteen arms, a ring of blue lozenges and a little
    /// gold round the mast.
    fileprivate static func canopyPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 512, height: 512), scale: 1, opaque: true) { context, size in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
            context.setFillColor(ARColor(0.68, 0.67, 0.64).cg)
            context.fill(CGRect(origin: .zero, size: size))
            context.translateBy(x: 256, y: 256)
            // The hollow in the middle is in its own shade.
            let shade = [ARColor(0.30, 0.27, 0.22, 0.75).cg, ARColor(0.45, 0.41, 0.35, 0.30).cg, ARColor(0.5, 0.46, 0.4, 0).cg] as CFArray
            if let fade = CGGradient(colorsSpace: space, colors: shade, locations: [0.1, 0.45, 1]) {
                context.drawRadialGradient(fade, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 130, options: [])
            }
            func edge(_ t: CGFloat) -> CGFloat { 1 / max(abs(cos(t)), abs(sin(t))) }
            for i in 0 ..< 32 {
                let t = CGFloat(i) / 32 * 2 * .pi, arm = i % 2 == 0
                context.setStrokeColor((arm ? ARColor(0.44, 0.39, 0.31) : ARColor(0.53, 0.50, 0.45)).cg)
                context.setLineWidth(arm ? 5 : 2)
                context.move(to: CGPoint(x: cos(t) * 24, y: sin(t) * 24))
                context.addLine(to: CGPoint(x: cos(t) * edge(t) * 256, y: sin(t) * edge(t) * 256))
                context.strokePath()
            }
            func lozenges(_ count: Int, at r: CGFloat, long: CGFloat, wide: CGFloat, turn: CGFloat, _ color: ARColor) {
                context.setFillColor(color.cg)
                for i in 0 ..< count {
                    let t = (CGFloat(i) + turn) / CGFloat(count) * 2 * .pi
                    func p(_ a: CGFloat, _ b: CGFloat) -> CGPoint { CGPoint(x: cos(t) * a - sin(t) * b, y: sin(t) * a + cos(t) * b) }
                    context.move(to: p(r - long, 0))
                    context.addLine(to: p(r, wide))
                    context.addLine(to: p(r + long, 0))
                    context.addLine(to: p(r, -wide))
                    context.closePath()
                }
                context.fillPath()
            }
            let blue = ARColor(0.13, 0.22, 0.44)
            lozenges(16, at: 104, long: 20, wide: 8, turn: 0.5, blue)
            lozenges(16, at: 72, long: 13, wide: 5, turn: 0, blue.mixed(with: .white, 0.15))
            lozenges(16, at: 48, long: 9, wide: 4, turn: 0.5, ARColor(0.70, 0.54, 0.24))
            context.setStrokeColor(ARColor(0.70, 0.54, 0.24).cg)
            context.setLineWidth(5)
            context.strokeEllipse(in: CGRect(x: -30, y: -30, width: 60, height: 60))
            // A narrow hem.
            context.setStrokeColor(ARColor(0.47, 0.46, 0.44).cg)
            context.setLineWidth(5)
            context.stroke(CGRect(x: -250, y: -250, width: 500, height: 500))
        }
    }

    // MARK: Paving, roofs and their shadows

    /// One square of the plaza's paving, with an umbrella's foot in the middle of it: pale granite, a darker
    /// band where two squares meet, a star at the corners.
    fileprivate static func pavingPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 512, height: 512), scale: 1, opaque: true) { context, size in
            let pale = ARColor(0.70, 0.68, 0.63), band = ARColor(0.52, 0.48, 0.43), rust = ARColor(0.50, 0.38, 0.32)
            context.setFillColor(ARColor(0.60, 0.57, 0.52).cg)
            context.fill(CGRect(origin: .zero, size: size))
            courses(context, CGRect(origin: .zero, size: size), pale, high: 32, long: 32, seed: 99)
            func frame(_ inset: CGFloat, _ width: CGFloat, _ color: ARColor) {
                context.setStrokeColor(color.cg)
                context.setLineWidth(width)
                context.stroke(CGRect(x: inset, y: inset, width: 512 - inset * 2, height: 512 - inset * 2))
            }
            frame(0, 44, band)
            frame(40, 5, rust)
            frame(136, 14, band)
            func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: ARColor) {
                context.setFillColor(color.cg)
                for turn in [CGFloat(0), .pi / 4] {
                    context.saveGState()
                    context.translateBy(x: x, y: y)
                    context.rotate(by: turn)
                    context.fill(CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
                    context.restoreGState()
                }
            }
            for x in [CGFloat(0), 512] { for y in [CGFloat(0), 512] {
                star(x, y, 40, rust)
                star(x, y, 26, pale)
            } }
            for p in [CGPoint(x: 256, y: 0), CGPoint(x: 256, y: 512), CGPoint(x: 0, y: 256), CGPoint(x: 512, y: 256)] { star(p.x, p.y, 20, pale) }
            star(256, 256, 44, rust)
            star(256, 256, 30, pale)
        }
    }

    /// The slabs of the roofs, 18 metres of them each way.
    fileprivate static func slabPicture() -> CGImage? {
        ARDraw.image(CGSize(width: 512, height: 512), scale: 1, opaque: true) { context, size in
            context.setFillColor(ARColor(0.74, 0.72, 0.68).cg)
            context.fill(CGRect(origin: .zero, size: size))
            courses(context, CGRect(origin: .zero, size: size), ARColor(0.86, 0.845, 0.81), high: 512 / 12, long: 512 / 12, seed: 41)
            context.setStrokeColor(ARColor(0.64, 0.61, 0.56).cg)
            context.setLineWidth(7)
            context.stroke(CGRect(origin: .zero, size: size))
        }
    }

    /// What falls on the plaza: the shadow of the building and of the umbrellas, all in one soft shape.
    fileprivate static func groundShade() -> CGImage? {
        let scale = CGFloat(1024) / CGFloat(groundX * 2)
        return ARDraw.image(CGSize(width: CGFloat(groundX * 2), height: CGFloat(groundZ * 2)), scale: scale, opaque: true) { context, size in
            context.setFillColor(ARColor.white.cg)
            context.fill(CGRect(origin: .zero, size: size))
            context.translateBy(x: size.width / 2, y: size.height / 2 + CGFloat(groundNorth))
            let shade = CGMutablePath()
            func box(_ x0: Float, _ x1: Float, _ z0: Float, _ z1: Float, grow: Float = 0) -> CGRect {
                CGRect(x: CGFloat(x0 - grow), y: CGFloat(z0 - grow), width: CGFloat(x1 - x0 + grow * 2), height: CGFloat(z1 - z0 + grow * 2))
            }
            // The umbrellas' shade, thrown a little north and west of each.
            for place in umbrellaPlaces {
                let p = place + shadow * 14
                shade.addRect(box(p.x - 12, p.x + 12, p.y - 12, p.y + 12))
            }
            context.saveGState()
            context.setShadow(offset: .zero, blur: 5, color: ARColor(0.25, 0.23, 0.25).cg)
            context.setFillColor(ARColor(0.52, 0.51, 0.54).cg)
            context.addPath(shade)
            context.fillPath()
            context.restoreGState()
            // The building's own, dark against the walls and off to the north and west.
            func cast(_ rect: (Float, Float, Float, Float), height: Float) {
                for step in stride(from: Float(0), through: 1, by: 0.25) {
                    let d = shadow * height * step
                    context.fill(box(rect.0 + d.x, rect.1 + d.x, rect.2 + d.y, rect.3 + d.y))
                }
            }
            context.saveGState()
            context.setShadow(offset: .zero, blur: 7, color: ARColor(0.20, 0.18, 0.20).cg)
            context.setFillColor(ARColor(0.42, 0.41, 0.44).cg)
            cast((-wingX, wingX, wingNorth, wingSouth), height: 14)
            cast((-oldX, oldX, 0, hallWall), height: 13)
            cast((-oldX, oldX, 0, oldSouth), height: 7)
            cast((-34, 34, -150, -120), height: 18)
            context.restoreGState()
        }
    }

    /// What lies on the roofs: the green strips the sliding domes run on, and the shadows of the domes and
    /// the minarets.
    fileprivate static func roofShade() -> CGImage? {
        ARDraw.image(CGSize(width: 400, height: 300), scale: 2.56, opaque: true) { context, size in
            context.setFillColor(ARColor(0.98, 0.98, 0.97).cg)
            context.fill(CGRect(origin: .zero, size: size))
            context.translateBy(x: 200, y: 150)
            func box(_ x0: Float, _ x1: Float, _ z0: Float, _ z1: Float) -> CGRect {
                CGRect(x: CGFloat(x0), y: CGFloat(z0), width: CGFloat(x1 - x0), height: CGFloat(z1 - z0))
            }
            // Each field of nine domes: a paler walk round it, green between the rows, rails along the green.
            for (x, z0, z1) in [(Float(-122), Float(-20), Float(80)), (122, -20, 80), (0, -122, -50)] {
                let rows = [z0, (x == 0 ? -86 : 30), z1]
                context.setFillColor(ARColor(0.89, 0.875, 0.84).cg)
                context.fill(box(x - 62, x + 62, z0 - 15, z1 + 15))
                context.setStrokeColor(ARColor(0.62, 0.58, 0.52).cg)
                context.setLineWidth(1)
                context.stroke(box(x - 62, x + 62, z0 - 15, z1 + 15))
                for z in rows {
                    context.setFillColor(ARColor(0.36, 0.50, 0.44).cg)
                    context.fill(box(x - 57, x + 57, z - 10.5, z + 10.5))
                    context.setFillColor(ARColor(0.80, 0.80, 0.76).cg)
                    for rail in [z - 9.2, z + 9.2] { context.fill(box(x - 57, x + 57, rail - 0.35, rail + 0.35)) }
                }
            }
            // The open terraces at the north corners: a border, and sunk lines in squares of three slabs' width.
            for x in [Float(-120), 120] {
                context.setFillColor(ARColor(0.90, 0.885, 0.85).cg)
                context.fill(box(x - 60, x + 60, -127, -43))
                for column in 0 ..< 6 {
                    for row in 0 ..< 4 {
                        let left = x - 57 + Float(column) * 19.2, top = -124 + Float(row) * 20
                        context.setFillColor(ARColor(0.99, 0.985, 0.97).cg)
                        context.fill(box(left, left + 17.6, top, top + 18))
                        context.setStrokeColor(ARColor(0.70, 0.67, 0.61).cg)
                        context.setLineWidth(0.6)
                        context.stroke(box(left + 2.6, left + 15, top + 2.8, top + 15.2))
                        context.setFillColor(ARColor(0.72, 0.74, 0.74).cg)
                        for turn in [CGFloat(0), .pi / 4] {
                            context.saveGState()
                            context.translateBy(x: CGFloat(left + 8.8), y: CGFloat(top + 9))
                            context.rotate(by: turn)
                            context.fill(CGRect(x: -2.1, y: -2.1, width: 4.2, height: 4.2))
                            context.restoreGState()
                        }
                    }
                }
            }
            // The courts lie deep: their floors are in half shade.
            context.setFillColor(ARColor(0.62, 0.60, 0.58).cg)
            for court in courts { context.fill(box(-courtX, courtX, court.north, court.south)) }
            // Between the small domes the hall's roof is always a little dark.
            context.setFillColor(ARColor(0.74, 0.74, 0.74).cg)
            context.fill(box(-oldX, oldX, hallNorth, hallWall))

            context.setShadow(offset: .zero, blur: 3, color: ARColor(0.22, 0.21, 0.24, 0.8).cg)
            context.setFillColor(ARColor(0.30, 0.30, 0.34, 0.55).cg)
            // One path, filled once: where two shadows cross it is no darker than either.
            let shade = CGMutablePath()
            for place in slidingDomes {
                shade.addRect(box(place.x - 9.1 + shadow.x * 4, place.x + 9.1, place.y - 9.1 + shadow.y * 4, place.y + 9.1))
                let p = place + shadow * 6
                shade.addEllipse(in: box(p.x - 8, p.x + 8, p.y - 8, p.y + 8))
            }
            func streak(_ place: simd_float2, _ height: Float, half: Float) {
                let end = place + shadow * height, side = simd_normalize(simd_float2(-shadow.y, shadow.x))
                shade.move(to: point(place + side * half))
                shade.addLine(to: point(end + side * half * 0.25))
                shade.addLine(to: point(end - side * half * 0.25))
                shade.addLine(to: point(place - side * half))
                shade.closeSubpath()
            }
            func point(_ p: simd_float2) -> CGPoint { CGPoint(x: CGFloat(p.x), y: CGFloat(p.y)) }
            for place in tallMinarets { streak(place, 105 - wingRoof, half: 3.4) }
            for place in middleMinarets { streak(place, 72 - wingRoof, half: 3) }
            for place in [mainMinaret, salamMinaret] { streak(place, 48 - hallRoof, half: 3) }
            for (place, r, h) in [(greenDome, Float(6.6), Float(10)), (silverDome, 4, 5)] {
                streak(place, h * 1.3, half: r)
                shade.addEllipse(in: box(place.x - r * 1.2, place.x + r * 1.2, place.y - r * 1.2, place.y + r * 1.2))
            }
            // Along the foot of every parapet that stands south or east of its roof.
            shade.addRect(box(-wingX, -oldX, wingSouth - 1.6, wingSouth))
            shade.addRect(box(oldX, wingX, wingSouth - 1.6, wingSouth))
            shade.addRect(box(-oldX, oldX, hallWall - 1.2, hallWall))
            shade.addRect(box(wingX - 1.6, wingX, wingNorth, wingSouth))
            context.addPath(shade)
            context.fillPath(using: .winding)
        }
    }
}

// MARK: - Shapes

/// Faces gathered into one geometry. Every corner carries its own colour, so a hundred things of plain
/// colours are one draw.
private struct Shape {
    private var points: [simd_float3] = []
    private var normals: [simd_float3] = []
    private var tints: [simd_float4] = []
    private var places: [simd_float2] = []
    private var seconds: [simd_float2] = []
    private var corners: [UInt32] = []

    /// Colours at the corners are taken as light, not as screen values, so they are turned into it here.
    private static func light(_ color: ARColor) -> simd_float4 {
        func f(_ c: CGFloat) -> Float { Float(c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)) }
        return simd_float4(f(color.red), f(color.green), f(color.blue), Float(color.alpha))
    }

    private mutating func corner(_ p: simd_float3, _ n: simd_float3, _ tint: simd_float4, _ place: simd_float2 = .zero) {
        points.append(p)
        normals.append(n)
        tints.append(tint)
        places.append(place)
    }

    private mutating func quad(_ first: UInt32) {
        corners.append(contentsOf: [first, first + 1, first + 2, first, first + 2, first + 3])
    }

    // MARK: Flat things

    /// Four corners, anticlockwise as seen from the side that shows.
    mutating func face(_ a: simd_float3, _ b: simd_float3, _ c: simd_float3, _ d: simd_float3, _ color: ARColor) {
        face(a, b, c, d, [color, color, color, color])
    }

    mutating func face(_ a: simd_float3, _ b: simd_float3, _ c: simd_float3, _ d: simd_float3, _ colors: [ARColor]) {
        let across = simd_cross(c - a, d - b), n = simd_length(across) < 1e-9 ? simd_float3(0, 1, 0) : simd_normalize(across)
        let first = UInt32(points.count)
        corner(a, n, Self.light(colors[0])); corner(b, n, Self.light(colors[1]))
        corner(c, n, Self.light(colors[2])); corner(d, n, Self.light(colors[3]))
        quad(first)
    }

    mutating func triangle(_ a: simd_float3, _ b: simd_float3, _ c: simd_float3, _ color: ARColor) {
        let n = simd_normalize(simd_cross(b - a, c - a)), tint = Self.light(color), first = UInt32(points.count)
        corner(a, n, tint); corner(b, n, tint); corner(c, n, tint)
        corners.append(contentsOf: [first, first + 1, first + 2])
    }

    /// An upright wall with a picture on it, from its left end to its right as seen from outside.
    mutating func wall(_ a: simd_float2, _ b: simd_float2, _ y0: Float, _ y1: Float, u: ClosedRange<Float>, v: ClosedRange<Float> = 0 ... 1) {
        let along = simd_normalize(b - a), n = simd_float3(-along.y, 0, along.x), white = simd_float4(1, 1, 1, 1)
        let first = UInt32(points.count)
        corner(simd_float3(a.x, y0, a.y), n, white, simd_float2(u.lowerBound, v.upperBound))
        corner(simd_float3(b.x, y0, b.y), n, white, simd_float2(u.upperBound, v.upperBound))
        corner(simd_float3(b.x, y1, b.y), n, white, simd_float2(u.upperBound, v.lowerBound))
        corner(simd_float3(a.x, y1, a.y), n, white, simd_float2(u.lowerBound, v.lowerBound))
        quad(first)
    }

    /// A round plate, for a small window.
    mutating func disc(_ centre: simd_float3, facing: simd_float3, radius: Float, sides: Int, _ color: ARColor) {
        let n = simd_normalize(facing), right = simd_normalize(simd_cross(simd_float3(0, 1, 0), n)), up = simd_cross(n, right)
        fan(centre, n, (0 ..< sides).map { i in
            let t = Float(i) / Float(sides) * 2 * .pi
            return centre + right * (cos(t) * radius) + up * (sin(t) * radius)
        }, color)
    }

    /// A round-headed opening standing on `foot`.
    mutating func arch(_ foot: simd_float3, facing: simd_float3, width: Float, height: Float, _ color: ARColor) {
        let n = simd_normalize(facing), right = simd_normalize(simd_cross(simd_float3(0, 1, 0), n)), up = simd_float3(0, 1, 0)
        let half = width / 2, spring = height - half
        var rim = [foot - right * half, foot + right * half]
        for i in 0 ... 8 {
            let t = Float(i) / 8 * .pi
            rim.append(foot + up * (spring + sin(t) * half) + right * (cos(t) * half))
        }
        fan(foot + up * (height * 0.4), n, rim, color)
    }

    private mutating func fan(_ centre: simd_float3, _ n: simd_float3, _ rim: [simd_float3], _ color: ARColor) {
        let tint = Self.light(color), first = UInt32(points.count), count = UInt32(rim.count)
        corner(centre, n, tint)
        for p in rim { corner(p, n, tint) }
        for i in 0 ..< count { corners.append(contentsOf: [first, first + 1 + i, first + 1 + (i + 1) % count]) }
    }

    // MARK: Solid things

    /// An upright block, its middle given on the plan and its width lying along `along`. It has no underside.
    mutating func block(_ middle: simd_float2, along: simd_float2, width: Float, depth: Float, _ y0: Float, _ y1: Float,
                        _ color: ARColor, below: ARColor? = nil, top: ARColor? = nil) {
        let right = along * (width / 2), out = simd_float2(-along.y, along.x) * (depth / 2)
        let tint = Self.light(color), foot = below.map(Self.light) ?? tint, lid = top.map(Self.light) ?? tint
        let plan = [middle - right + out, middle + right + out, middle + right - out, middle - right - out]
        func up(_ p: simd_float2, _ y: Float) -> simd_float3 { simd_float3(p.x, y, p.y) }
        let ways = [simd_float2(-along.y, along.x), along, simd_float2(along.y, -along.x), -along]
        for i in 0 ..< 4 {
            let a = plan[i], b = plan[(i + 1) % 4], n = simd_float3(ways[i].x, 0, ways[i].y), first = UInt32(points.count)
            corner(up(a, y0), n, foot); corner(up(b, y0), n, foot); corner(up(b, y1), n, tint); corner(up(a, y1), n, tint)
            quad(first)
        }
        let first = UInt32(points.count), n = simd_float3(0, 1, 0)
        for p in plan { corner(up(p, y1), n, lid) }
        quad(first)
    }

    /// An outline of (how far out, how high) turned about an upright line: a dome, a shaft, a finial, or with
    /// few sides and `faceted` a square or eight sided stage. `rounded` smooths the outline too. `gores`
    /// draws the surface in along that many seams.
    mutating func turned(_ outline: [(Float, Float)], sides: Int, at foot: simd_float3, turn: Float = 0, faceted: Bool = false, rounded: Bool = false,
                         gores: Int = 0, color: ARColor, below: ARColor? = nil, u: ClosedRange<Float> = 0 ... 1, v: ClosedRange<Float> = 0 ... 1) {
        guard outline.count > 1 else { return }
        let tint = Self.light(color), low = below.map(Self.light) ?? tint
        var lengths: [Float] = [0]
        var slopes: [simd_float2] = []     // which way each piece of the outline faces: out, up
        for k in 1 ..< outline.count {
            let d = simd_float2(outline[k].0 - outline[k - 1].0, outline[k].1 - outline[k - 1].1), l = max(simd_length(d), 1e-6)
            lengths.append(lengths[k - 1] + l)
            slopes.append(simd_float2(d.y, -d.x) / l)
        }
        let whole = lengths[outline.count - 1]
        func facing(_ k: Int, _ point: Int) -> simd_float2 {
            guard rounded else { return slopes[k] }
            let other = point == k ? k - 1 : k + 1
            guard slopes.indices.contains(other) else { return slopes[k] }
            let sum = slopes[k] + slopes[other]
            return simd_length(sum) < 1e-5 ? slopes[k] : simd_normalize(sum)
        }
        let ways: [simd_float2] = (0 ... sides).map { i in
            let t = turn + Float(i) / Float(sides) * 2 * .pi
            return simd_float2(sin(t), cos(t))
        }
        /// How much a gore's seam draws the surface in at this side, and which way that leans it.
        func seam(_ i: Int) -> (pull: Float, lean: Float) {
            guard gores > 0 else { return (1, 0) }
            let t = Float(i) / Float(sides) * Float(gores), f = t - t.rounded(.down)
            return (1 - 0.022 * pow(abs(2 * f - 1), 2), f == 0 ? 0 : (f - 0.5) * 0.7)
        }
        for k in slopes.indices {
            let p0 = outline[k], p1 = outline[k + 1]
            let n0 = facing(k, k), n1 = facing(k, k + 1)
            let v0 = v.upperBound - (v.upperBound - v.lowerBound) * lengths[k] / whole
            let v1 = v.upperBound - (v.upperBound - v.lowerBound) * lengths[k + 1] / whole
            let c0 = low + (tint - low) * (lengths[k] / whole), c1 = low + (tint - low) * (lengths[k + 1] / whole)
            func put(_ i: Int, _ normal: simd_float2, _ p: (Float, Float), _ n: simd_float2, _ c: simd_float4, _ v: Float) {
                let s = seam(i)
                var out = simd_float3(normal.x * n.x, n.y, normal.y * n.x)
                if s.lean != 0 { out = simd_normalize(out + simd_float3(normal.y, 0, -normal.x) * s.lean) }
                corner(foot + simd_float3(ways[i].x * p.0 * s.pull, p.1, ways[i].y * p.0 * s.pull), out, c,
                       simd_float2(u.lowerBound + (u.upperBound - u.lowerBound) * Float(i) / Float(sides), v))
            }
            if faceted {
                for i in 0 ..< sides {
                    let normal = simd_normalize(ways[i] + ways[i + 1]), first = UInt32(points.count)
                    put(i, normal, p0, n0, c0, v0); put(i + 1, normal, p0, n0, c0, v0)
                    put(i + 1, normal, p1, n1, c1, v1); put(i, normal, p1, n1, c1, v1)
                    quad(first)
                }
            } else {
                let first = UInt32(points.count), row = UInt32(sides + 1)
                for i in 0 ... sides { put(i, ways[i], p0, n0, c0, v0) }
                for i in 0 ... sides { put(i, ways[i], p1, n1, c1, v1) }
                for i in 0 ..< UInt32(sides) {
                    let a = first + i, b = a + 1, c = b + row, d = a + row
                    if p0.0 > 1e-3 { corners.append(contentsOf: [a, b, c]) }
                    if p1.0 > 1e-3 { corners.append(contentsOf: [a, c, d]) }
                }
            }
        }
    }

    // MARK: Putting shapes together

    /// Another shape, set down at a place.
    mutating func add(_ other: Shape, at place: simd_float3) {
        let first = UInt32(points.count)
        points.reserveCapacity(points.count + other.points.count)
        for p in other.points { points.append(p + place) }
        normals.append(contentsOf: other.normals)
        tints.append(contentsOf: other.tints)
        places.append(contentsOf: other.places)
        for c in other.corners { corners.append(c + first) }
    }

    /// Lays a picture over the shape by where each corner is.
    mutating func placePicture(_ rule: (simd_float3) -> simd_float2) { places = points.map(rule) }
    mutating func placeSecond(_ rule: (simd_float3) -> simd_float2) { seconds = points.map(rule) }

    /// Makes corners that touch share one direction, so a cloth of flat pieces is shaded as one sweep.
    mutating func smoothNormals() {
        var sums: [simd_int3: simd_float3] = [:]
        func key(_ p: simd_float3) -> simd_int3 { simd_int3(Int32((p.x * 50).rounded()), Int32((p.y * 50).rounded()), Int32((p.z * 50).rounded())) }
        for i in points.indices { sums[key(points[i]), default: .zero] += normals[i] }
        for i in points.indices { if let sum = sums[key(points[i])], simd_length(sum) > 1e-5 { normals[i] = simd_normalize(sum) } }
    }

    func geometry(_ material: SCNMaterial) -> SCNGeometry {
        func source<T>(_ values: [T], _ semantic: SCNGeometrySource.Semantic, _ components: Int) -> SCNGeometrySource {
            SCNGeometrySource(data: values.withUnsafeBufferPointer { Data(buffer: $0) }, semantic: semantic, vectorCount: values.count,
                              usesFloatComponents: true, componentsPerVector: components, bytesPerComponent: MemoryLayout<Float>.size,
                              dataOffset: 0, dataStride: MemoryLayout<T>.stride)
        }
        var sources = [source(points, .vertex, 3), source(normals, .normal, 3), source(tints, .color, 4), source(places, .texcoord, 2)]
        if !seconds.isEmpty { sources.append(source(seconds, .texcoord, 2)) }
        let element = SCNGeometryElement(indices: corners, primitiveType: .triangles)
        let geometry = SCNGeometry(sources: sources, elements: [element])
        geometry.materials = [material]
        return geometry
    }
}
