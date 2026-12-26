// The Kaaba, built in code: a model to walk round in AR, to turn over in 3D, and to stand small on the
// horizon of the Qiblah view. No file is loaded: the walls are boxes and the cloth is drawn with Core
// Graphics, so it weighs nothing in the download and can be drawn at any size.
//
// Measures are in metres and are the commonly published ones, rounded: about 13.1 high, the wall with the
// door about 11.7 long and the wall on the Hijr's side about 9.9. The model squares the plan up (a true
// rectangle of 11.86 by 10.04, the averages of facing walls); the real building is a little off square.
//
// Nothing is written on it. The real band (the hizam) and door curtain carry ayat in embroidery, and a
// made-up imitation of that writing would be worse than none, so the band is drawn as plain gold panels.
//
// Axes: +x is the wall with the door (it faces north-east), +z the wall between the Black Stone and the
// Yemeni corner (south-east), -z the wall the Hijr lies against (north-west). y is up from the ground.
import Foundation
import SceneKit
import simd

enum KaabaModel {
    static let height: Float = 13.1
    /// Along z: the door's wall and the one behind it.
    static let longWall: Float = 11.86
    /// Along x: the Hijr's wall and the one opposite it.
    static let shortWall: Float = 10.04
    /// The compass bearing the door's wall faces, to the nearest few degrees.
    static let doorWallAzimuth = 60.0
    /// How far out the marble floor round it is drawn.
    static let floorRadius: Float = 24

    private static var halfX: Float { shortWall / 2 }
    private static var halfZ: Float { longWall / 2 }

    /// The door: about 1.7 wide and 3.1 high, its sill about 2.2 above the ground, about 2 from the Black Stone.
    private static let doorWidth: Float = 1.7
    private static let doorHeight: Float = 3.1
    private static let doorSill: Float = 2.2
    private static var doorCentreZ: Float { halfZ - 2.0 - doorWidth / 2 }

    /// The places on and round it that have a name. A wall is seen from in front, a corner from either of its
    /// two walls, the Hijr from anywhere but behind the building; the Station of Ibrahim stands in the open
    /// and is seen from all round.
    static let parts: [SitePart] = [
        SitePart(id: "blackStone", position: simd_float3(halfX + 0.25, 1.5, halfZ + 0.25), rank: 0,
                 facing: simd_normalize(simd_float3(1, 0, 1)), facingLimit: -0.68),
        SitePart(id: "door", position: simd_float3(halfX + 0.1, doorSill + doorHeight + 0.2, doorCentreZ), rank: 1,
                 facing: simd_float3(1, 0, 0)),
        SitePart(id: "hijr", position: simd_float3(0, 1.5, -halfZ - 9.2), rank: 2, facing: simd_float3(0, 0, -1), facingLimit: -0.5),
        SitePart(id: "maqam", position: simd_float3(halfX + 11.5, 3.3, doorCentreZ), rank: 3),
        SitePart(id: "mizab", position: simd_float3(0, height + 0.2, -halfZ - 2.0), rank: 4, facing: simd_float3(0, 0, -1)),
        SitePart(id: "yemeniCorner", position: simd_float3(-halfX - 0.2, 1.6, halfZ + 0.2), rank: 5,
                 facing: simd_normalize(simd_float3(-1, 0, 1)), facingLimit: -0.68),
        SitePart(id: "multazam", position: simd_float3(halfX + 0.1, 1.7, halfZ - 1.0), rank: 6, facing: simd_float3(1, 0, 0)),
        SitePart(id: "kiswah", position: simd_float3(-1.5, 6.0, halfZ + 0.1), rank: 7, facing: simd_float3(0, 0, 1)),
        SitePart(id: "iraqiCorner", position: simd_float3(halfX + 0.2, 1.6, -halfZ - 0.2), rank: 8,
                 facing: simd_normalize(simd_float3(1, 0, -1)), facingLimit: -0.68),
        SitePart(id: "shamiCorner", position: simd_float3(-halfX - 0.2, 1.6, -halfZ - 0.2), rank: 9,
                 facing: simd_normalize(simd_float3(-1, 0, -1)), facingLimit: -0.68),
    ]

    enum Detail {
        /// Everything: the floor, the Hijr, the Station of Ibrahim.
        case full
        /// The building alone, for the small one on the horizon.
        case building
    }

    /// The model, in metres, standing on y = 0 with its middle at the origin.
    static func make(_ detail: Detail = .full) -> SCNNode {
        let root = SCNNode()
        root.name = "kaaba"

        let marble = ARDraw.lit(ARColor(0.90, 0.88, 0.84).platform, roughness: 0.45)
        let gold = ARDraw.lit(ARColor.gold.platform, roughness: 0.28, metalness: 1)
        let silver = ARDraw.lit(ARColor(0.86, 0.87, 0.90).platform, roughness: 0.25, metalness: 1)

        // The marble footing the walls stand in (the shadharwan), sloped at its edge.
        let footing = ARDraw.box(CGFloat(shortWall) + 0.9, 0.45, CGFloat(longWall) + 0.9, chamfer: 0.18, [marble])
        root.adding(footing, at: simd_float3(0, 0.225, 0), named: "footing")

        // The walls in their cloth. SceneKit's order of faces: +z, +x, -z, -x, top, bottom.
        let plain = cloth(wallWidth: CGFloat(shortWall), door: nil)
        let long = cloth(wallWidth: CGFloat(longWall), door: nil)
        let withDoor = cloth(wallWidth: CGFloat(longWall), door: CGFloat(halfZ - doorCentreZ))
        let roof = ARDraw.lit(ARColor(0.36, 0.35, 0.33).platform, roughness: 0.8)
        let wallHeight = CGFloat(height) - 0.3
        let walls = ARDraw.box(CGFloat(shortWall), wallHeight, CGFloat(longWall), chamfer: 0.04,
                               [plain, withDoor, plain, long, roof, roof].map { $0 })
        root.adding(walls, at: simd_float3(0, 0.3 + Float(wallHeight) / 2, 0), named: "walls")

        // The door stands a little proud of the cloth, so it catches the light as gold does.
        let door = ARDraw.box(0.08, CGFloat(doorHeight), CGFloat(doorWidth), chamfer: 0.02, [gold])
        root.adding(door, at: simd_float3(halfX + 0.03, doorSill + doorHeight / 2, doorCentreZ), named: "door")
        for (dz, dy) in [(Float(-0.42), Float(0.7)), (0.42, 0.7), (-0.42, -0.7), (0.42, -0.7)] {
            let panel = ARDraw.box(0.03, 1.15, 0.66, chamfer: 0.015, [ARDraw.lit(ARColor.deepGold.platform, roughness: 0.35, metalness: 1)])
            root.adding(panel, at: simd_float3(halfX + 0.075, doorSill + doorHeight / 2 + dy, doorCentreZ + dz))
        }

        // The Black Stone in its silver frame, set in the corner about a metre and a half up.
        let frame = SCNNode(geometry: SCNSphere(radius: 0.34))
        frame.geometry?.materials = [silver]
        frame.simdScale = simd_float3(1, 1.2, 0.5)
        let stone = SCNNode(geometry: SCNSphere(radius: 0.17))
        stone.geometry?.materials = [ARDraw.lit(ARColor(0.05, 0.03, 0.03).platform, roughness: 0.35)]
        stone.simdPosition = simd_float3(0, 0, 0.22)
        stone.simdScale = simd_float3(1, 1, 0.6)
        frame.addChildNode(stone)
        frame.simdEulerAngles = simd_float3(0, .pi / 4, 0)
        root.adding(frame, at: simd_float3(halfX - 0.02, 1.5, halfZ - 0.02), named: "blackStone")

        // The spout that carries rain off the roof (the mizab), over the Hijr.
        let spout = ARDraw.box(0.3, 0.24, 2.1, chamfer: 0.03, [gold])
        root.adding(spout, at: simd_float3(0, height - 0.2, -halfZ - 0.95), named: "mizab")

        guard detail == .full else { return root }

        root.adding(floor(), at: simd_float3(0, 0.004, 0), named: "floor")
        root.adding(hijr(marble), named: "hijr")
        root.adding(maqam(marble: marble, gold: gold), at: simd_float3(halfX + 11.5, 0, doorCentreZ), named: "maqam")
        return root
    }

    // MARK: The parts

    /// The low curved wall of the Hijr, as a run of short straight pieces.
    private static func hijr(_ marble: SCNMaterial) -> SCNNode {
        let node = SCNNode()
        let pieces = 30
        let a: Float = 4.6, b: Float = 6.9, z0 = -halfZ - 2.3
        func point(_ i: Int) -> simd_float3 {
            let t = Float(i) / Float(pieces) * .pi
            return simd_float3(a * cos(t), 0, z0 - b * sin(t))
        }
        for i in 0 ..< pieces {
            let p = point(i), q = point(i + 1)
            let length = simd_length(q - p)
            let piece = ARDraw.box(CGFloat(length) + 0.25, 1.32, 1.5, chamfer: 0.06, [marble])
            piece.simdPosition = (p + q) / 2 + simd_float3(0, 0.66, 0)
            piece.simdEulerAngles = simd_float3(0, -atan2(q.z - p.z, q.x - p.x), 0)
            node.addChildNode(piece)
        }
        return node
    }

    /// The Station of Ibrahim: a small gold and glass case on a marble foot.
    private static func maqam(marble: SCNMaterial, gold: SCNMaterial) -> SCNNode {
        let node = SCNNode()
        let foot = SCNNode(geometry: SCNCylinder(radius: 0.95, height: 0.7))
        foot.geometry?.materials = [marble]
        node.adding(foot, at: simd_float3(0, 0.35, 0))
        let glass = ARDraw.lit(ARColor(0.78, 0.70, 0.42, 0.55).platform, roughness: 0.1, metalness: 0.6)
        glass.transparencyMode = .dualLayer
        let caseNode = SCNNode(geometry: SCNCylinder(radius: 0.55, height: 1.5))
        caseNode.geometry?.materials = [glass]
        node.adding(caseNode, at: simd_float3(0, 1.45, 0))
        for i in 0 ..< 8 {
            let bar = SCNNode(geometry: SCNCylinder(radius: 0.03, height: 1.5))
            bar.geometry?.materials = [gold]
            let t = Float(i) / 8 * 2 * .pi
            node.adding(bar, at: simd_float3(0.56 * cos(t), 1.45, 0.56 * sin(t)))
        }
        let dome = SCNNode(geometry: SCNSphere(radius: 0.6))
        dome.geometry?.materials = [gold]
        dome.simdScale = simd_float3(1, 0.8, 1)
        node.adding(dome, at: simd_float3(0, 2.2, 0))
        let finial = SCNNode(geometry: SCNSphere(radius: 0.1))
        finial.geometry?.materials = [gold]
        node.adding(finial, at: simd_float3(0, 2.78, 0))
        return node
    }

    /// The marble floor people walk round on (the mataf), fading out at its rim so that in a room it melts
    /// into the real floor, with a soft shadow where the building stands.
    private static func floor() -> SCNNode {
        let side = CGFloat(floorRadius * 2)
        let picture = ARDraw.image(CGSize(width: 512, height: 512), scale: 2) { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let perMetre = size.width / side
            guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
            let stone = ARColor(0.84, 0.82, 0.78)
            if let fade = CGGradient(colorsSpace: space, colors: [stone.cg, stone.cg, stone.opacity(0).cg] as CFArray, locations: [0, 0.78, 1]) {
                context.drawRadialGradient(fade, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: size.width / 2, options: [])
            }
            // Rings of paving, and the lines between its slabs.
            context.setLineWidth(0.6)
            for ring in stride(from: 9.0, through: Double(floorRadius) - 3, by: 2.5) {
                let alpha = 0.5 * (1 - (ring - 9) / Double(floorRadius))
                context.setStrokeColor(ARColor(0.50, 0.47, 0.41, alpha).cg)
                let r = CGFloat(ring) * perMetre
                context.strokeEllipse(in: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2))
            }
            for spoke in 0 ..< 48 {
                let t = CGFloat(spoke) / 48 * 2 * .pi
                context.setStrokeColor(ARColor(0.50, 0.47, 0.41, 0.22).cg)
                context.move(to: CGPoint(x: centre.x + cos(t) * 9 * perMetre, y: centre.y + sin(t) * 9 * perMetre))
                context.addLine(to: CGPoint(x: centre.x + cos(t) * 19 * perMetre, y: centre.y + sin(t) * 19 * perMetre))
                context.strokePath()
            }
            // The building's shadow on its own floor: darkest against the walls.
            let shadow = [ARColor(0, 0, 0, 0.42).cg, ARColor(0, 0, 0, 0.16).cg, ARColor(0, 0, 0, 0).cg] as CFArray
            if let gradient = CGGradient(colorsSpace: space, colors: shadow, locations: [0, 0.55, 1]) {
                context.saveGState()
                context.translateBy(x: centre.x, y: centre.y)
                context.scaleBy(x: CGFloat(shortWall) / CGFloat(longWall), y: 1)
                context.drawRadialGradient(gradient, startCenter: .zero, startRadius: CGFloat(halfZ) * perMetre * 0.9,
                                           endCenter: .zero, endRadius: CGFloat(halfZ) * perMetre * 1.75, options: [.drawsBeforeStartLocation])
                context.restoreGState()
            }
        }
        let plane = SCNPlane(width: side, height: side)
        // Its own colour whatever the light: under two lights a pale floor burns out to plain white, and its
        // paving and the shadow drawn on it are lost.
        let material = ARDraw.flat(picture as Any, doubleSided: true)
        plane.materials = [material]
        let node = SCNNode(geometry: plane)
        // The picture's top is the model's -z... a plane's y runs up the picture, and laid flat that is -z.
        node.simdEulerAngles = simd_float3(-.pi / 2, 0, 0)
        node.renderingOrder = -10
        return node
    }

    // MARK: The cloth

    /// One wall's cloth (the kiswah) as a picture: black, with its weave, the gold band two thirds of the way
    /// up, and on the door's wall the curtain round the door. `door` is how far the door's middle is from the
    /// picture's left edge, in metres.
    private static func cloth(wallWidth: CGFloat, door: CGFloat?) -> SCNMaterial {
        let wallHeight = CGFloat(height) - 0.3
        let picture = ARDraw.image(CGSize(width: wallWidth, height: wallHeight), scale: 80, opaque: true) { context, size in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
            context.setFillColor(ARColor(0.030, 0.030, 0.036).cg)
            context.fill(CGRect(origin: .zero, size: size))

            // The weave: rows of shallow chevrons, a shade off the black, as the real cloth shows in the light.
            context.setStrokeColor(ARColor(0.105, 0.105, 0.115).cg)
            context.setLineWidth(0.035)
            let pitch: CGFloat = 0.62, rise: CGFloat = 0.30
            var y: CGFloat = 0.2
            while y < size.height {
                context.move(to: CGPoint(x: 0, y: y))
                var x: CGFloat = 0
                var up = true
                while x < size.width {
                    x += pitch
                    context.addLine(to: CGPoint(x: x, y: y + (up ? -rise : 0)))
                    up.toggle()
                }
                context.strokePath()
                y += 0.36
            }

            // The band, its middle about nine metres up.
            let bandHeight: CGFloat = 0.95
            let bandTop = size.height - (9.0 - 0.3) - bandHeight / 2
            let band = CGRect(x: 0, y: bandTop, width: size.width, height: bandHeight)
            let bright = ARColor(0.96, 0.80, 0.36), deep = ARColor(0.66, 0.47, 0.14)
            if let gradient = CGGradient(colorsSpace: space, colors: [bright.cg, ARColor.gold.cg, deep.cg] as CFArray, locations: [0, 0.5, 1]) {
                context.saveGState()
                context.clip(to: band)
                context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: band.minY), end: CGPoint(x: 0, y: band.maxY), options: [])
                context.restoreGState()
            }
            context.setStrokeColor(ARColor(0.36, 0.24, 0.05).cg)
            context.setLineWidth(0.03)
            context.stroke(band.insetBy(dx: -0.1, dy: 0.07))
            // Panels along it, where the writing is on the real one.
            let panels = max(3, Int((size.width / 2.3).rounded()))
            let panelWidth = size.width / CGFloat(panels)
            for i in 0 ..< panels {
                let rect = CGRect(x: CGFloat(i) * panelWidth + 0.16, y: band.minY + 0.17, width: panelWidth - 0.32, height: bandHeight - 0.34)
                let path = CGPath(roundedRect: rect, cornerWidth: 0.2, cornerHeight: 0.2, transform: nil)
                context.setFillColor(ARColor(0.50, 0.34, 0.08, 0.55).cg)
                context.addPath(path)
                context.fillPath()
                context.setStrokeColor(ARColor(1.0, 0.90, 0.58, 0.9).cg)
                context.setLineWidth(0.025)
                context.addPath(path)
                context.strokePath()
                context.setFillColor(bright.cg)
                context.fillEllipse(in: CGRect(x: CGFloat(i) * panelWidth - 0.07, y: band.midY - 0.07, width: 0.14, height: 0.14))
            }

            // Below the band, a row of small gold lozenges.
            context.setStrokeColor(ARColor(0.86, 0.68, 0.28, 0.85).cg)
            context.setLineWidth(0.03)
            let lozenges = max(3, Int((size.width / 2.0).rounded()))
            for i in 0 ..< lozenges {
                let cx = (CGFloat(i) + 0.5) * size.width / CGFloat(lozenges), cy = band.maxY + 0.95
                context.move(to: CGPoint(x: cx, y: cy - 0.34))
                context.addLine(to: CGPoint(x: cx + 0.2, y: cy))
                context.addLine(to: CGPoint(x: cx, y: cy + 0.34))
                context.addLine(to: CGPoint(x: cx - 0.2, y: cy))
                context.closePath()
                context.strokePath()
            }

            // The curtain over the door: gold frames one inside the other, an arch over the doorway.
            if let door {
                let curtainWidth: CGFloat = 3.3
                let top = band.maxY + 0.25, bottom = size.height - (CGFloat(doorSill) - 0.3) + 0.15
                let curtain = CGRect(x: door - curtainWidth / 2, y: top, width: curtainWidth, height: bottom - top)
                context.setFillColor(ARColor(0.045, 0.040, 0.035).cg)
                context.fill(curtain)
                for (inset, width, alpha) in [(CGFloat(0), CGFloat(0.07), CGFloat(1)), (0.2, 0.03, 0.9), (0.34, 0.05, 1)] {
                    context.setStrokeColor(ARColor(0.93, 0.74, 0.30, alpha).cg)
                    context.setLineWidth(width)
                    context.stroke(curtain.insetBy(dx: inset, dy: inset))
                }
                // Panels down the upper part of the curtain.
                var panelY = curtain.minY + 0.55
                for index in 0 ..< 3 {
                    let rect = CGRect(x: curtain.minX + 0.55, y: panelY, width: curtainWidth - 1.1, height: index == 1 ? 0.75 : 0.5)
                    let path = CGPath(roundedRect: rect, cornerWidth: 0.16, cornerHeight: 0.16, transform: nil)
                    context.setFillColor(ARColor(0.56, 0.40, 0.11, 0.6).cg)
                    context.addPath(path)
                    context.fillPath()
                    context.setStrokeColor(ARColor(1.0, 0.90, 0.58, 0.9).cg)
                    context.setLineWidth(0.025)
                    context.addPath(path)
                    context.strokePath()
                    panelY += rect.height + 0.22
                }
                // The arch over the doorway.
                let doorTop = size.height - (CGFloat(doorSill + doorHeight) - 0.3)
                let archWidth = CGFloat(doorWidth) + 0.5
                context.setStrokeColor(ARColor(0.96, 0.80, 0.36).cg)
                context.setLineWidth(0.06)
                context.move(to: CGPoint(x: door - archWidth / 2, y: curtain.maxY - 0.2))
                context.addLine(to: CGPoint(x: door - archWidth / 2, y: doorTop))
                context.addQuadCurve(to: CGPoint(x: door, y: doorTop - 0.75), control: CGPoint(x: door - archWidth / 2, y: doorTop - 0.6))
                context.addQuadCurve(to: CGPoint(x: door + archWidth / 2, y: doorTop), control: CGPoint(x: door + archWidth / 2, y: doorTop - 0.6))
                context.addLine(to: CGPoint(x: door + archWidth / 2, y: curtain.maxY - 0.2))
                context.strokePath()
            }
        }
        let material = ARDraw.lit(picture as Any, roughness: 0.82)
        material.diffuse.mipFilter = .linear
        return material
    }

    // MARK: Round it

    /// The way round: a ring of chevrons on the floor, moving the way people walk, with the Kaaba on their
    /// left. Seen from above that is anticlockwise.
    static func tawafRing(radius: Float = 18.5, color: ARColor = .gold) -> SCNNode {
        let ring = SCNNode()
        ring.name = "tawaf"
        let count = 36
        let half: Float = 0.75, depth: Float = 0.8, thickness: Float = 0.34
        // A chevron pointing along -z, drawn tip first so a fan from the tip fills it.
        let outline: [simd_float2] = [
            simd_float2(0, -depth / 2), simd_float2(half, depth / 2), simd_float2(half, depth / 2 + thickness),
            simd_float2(0, -depth / 2 + thickness * 1.4), simd_float2(-half, depth / 2 + thickness), simd_float2(-half, depth / 2),
        ]
        let shape = ARDraw.floorShape(outline, color: color)
        for i in 0 ..< count {
            let t = Float(i) / Float(count) * 2 * .pi
            let chevron = SCNNode(geometry: shape)
            chevron.simdPosition = simd_float3(radius * cos(t), 0.02, -radius * sin(t))
            // At t = 0 the walker is on +x heading toward -z, which is how the chevron is drawn.
            chevron.simdEulerAngles = simd_float3(0, t, 0)
            chevron.opacity = 0.85
            ring.addChildNode(chevron)
        }
        // The arrows already say which way the walk goes; the slow turn only shows it.
        if !ARDraw.holdsStill { ring.runAction(.repeatForever(.rotateBy(x: 0, y: 2 * .pi, z: 0, duration: 48))) }
        return ring
    }

    /// A light to see the model by when the room's own light is not known, and the sky it reflects: the gold
    /// is metal, and metal with nothing to reflect is black.
    static func studioLights() -> SCNNode {
        let node = SCNNode()
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 330
        ambient.color = ARColor(1, 0.98, 0.95).platform
        // Not on the moon: its phase is what the sun alone lights, and any other light fills the dark side in.
        ambient.categoryBitMask = ~ARSkyScene.moonCategory
        node.light = ambient
        let key = SCNLight()
        key.type = .directional
        key.intensity = 1150
        key.color = ARColor(1, 0.97, 0.92).platform
        key.categoryBitMask = ~ARSkyScene.moonCategory
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.simdEulerAngles = simd_float3(-0.95, 0.75, 0)
        node.addChildNode(keyNode)
        return node
    }

    /// A plain sky for metal to reflect: bright above, warm at the horizon, dim below.
    /// Where an eye rests to see the whole of it: the door's wall and the Hijr together, as it is most often drawn.
    static let restTarget = simd_float3(0, 5.5, 0)
    static let restDistance: Float = 54
    static let restAzimuth: Float = 118
    static let restAltitude: Float = 15
    /// How far to either side of the middle the building and the Hijr reach as seen from there, with room
    /// for the Hijr's name beside it, in metres.
    static let restHalfWidth: Float = 17.5

    /// A quiet ground for the model to stand in when no room is behind it: dark, a little lighter low down.
    static func studioBackdrop() -> CGImage? {
        ARDraw.image(CGSize(width: 8, height: 256), scale: 1, opaque: true) { context, size in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let gradient = CGGradient(colorsSpace: space,
                                            colors: [ARColor(0.03, 0.04, 0.06).cg, ARColor(0.07, 0.09, 0.12).cg, ARColor(0.13, 0.14, 0.16).cg] as CFArray,
                                            locations: [0, 0.55, 1])
            else { return }
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
    }

    static func studioEnvironment() -> CGImage? {
        ARDraw.image(CGSize(width: 256, height: 128), scale: 1, opaque: true) { context, size in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let gradient = CGGradient(colorsSpace: space, colors: [
                      ARColor(0.95, 0.97, 1.0).cg, ARColor(0.80, 0.86, 0.95).cg, ARColor(1.0, 0.93, 0.80).cg,
                      ARColor(0.42, 0.38, 0.33).cg, ARColor(0.20, 0.19, 0.18).cg,
                  ] as CFArray, locations: [0, 0.3, 0.5, 0.56, 1])
            else { return }
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
    }
}
