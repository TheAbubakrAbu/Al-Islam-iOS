// The Qiblah on the floor: a line of chevrons running from your feet toward Makkah, a compass ring round
// where you stand, and the Kaaba itself small on the horizon at the end of the line, under a beam of light.
//
// The scene is laid out in the north frame with its origin on the floor under the eye. The stage keeps it
// there as the person walks, so the line always starts at their feet, and turns it by the angle the north
// finder gives. A prayer mat can be laid down too; that one stays where it was put.
import Foundation
import SceneKit
import simd

final class ARQiblaScene {
    let root = SCNNode()
    /// The way to Makkah, in degrees clockwise from true north.
    let qiblaAzimuth: Double
    private(set) var marks: [ARMark] = []

    private let path = SCNNode()
    private let line = SCNNode()
    private let marker = SCNNode()
    private let beam = SCNNode()
    private var chevrons: [SCNNode] = []
    private var isFacing = false

    /// How far away the small Kaaba stands, and how tall it is drawn there: about five degrees.
    static let markerDistance: Float = 42
    static let markerHeight: Float = 3.7
    static let facingColor = ARColor(0.30, 0.85, 0.45)

    private var forward: simd_float3 {
        let d: simd_float3 = ARMath.direction(azimuth: qiblaAzimuth, altitude: 0)
        return d
    }

    /// - Parameters:
    ///   - kaabaFaceAzimuth: the bearing, in this scene, that the Kaaba's door wall should face, so the side
    ///     turned toward the viewer is the side they really face from where they are. See `doorWallBearing`.
    ///   - winds: the letters for north, east, south and west, in the reader's language.
    init(qiblaAzimuth: Double, kaabaFaceAzimuth: Double, winds: [String] = ["N", "E", "S", "W"], color: ARColor = .gold) {
        self.qiblaAzimuth = qiblaAzimuth
        root.name = "qibla"
        buildRose(winds: winds)
        buildPath(color: color)
        buildMarker(faceAzimuth: kaabaFaceAzimuth, color: color)
    }

    /// The bearing the door's wall is drawn facing, for a viewer whose way to Makkah sets out on `initial` and
    /// arrives on `final` (both compass bearings). The Earth is round: the way there bends, so the side of the
    /// Kaaba someone faces is not the one a flat map suggests. From New York the line arrives heading
    /// south-east, onto the wall the Hijr lies against.
    static func doorWallBearing(initial: Double, final: Double) -> Double {
        ARMath.wrapped(KaabaModel.doorWallAzimuth + initial - final)
    }

    /// The wall or corner of the Kaaba that someone arriving on this bearing faces.
    enum FacedPart: String {
        case doorWall, blackStoneCorner, southEastWall, yemeniCorner, backWall, shamiCorner, hijrWall, iraqiCorner
    }

    /// Which part that is. A wall is named unless the line arrives within `cornerSpan` degrees of a corner:
    /// the building's bearing is known to a few degrees, not to one.
    static func facedPart(finalBearing: Double, cornerSpan: Double = 12) -> FacedPart {
        // The outward side they see looks back along the way they came.
        let seen = ARMath.wrapped(finalBearing + 180)
        let fromDoorWall = ARMath.wrapped(seen - KaabaModel.doorWallAzimuth)
        // Seen from above and going clockwise from the middle of the door's wall, the corners come at these angles.
        let corner = ARMath.degrees(atan2(Double(KaabaModel.longWall), Double(KaabaModel.shortWall)))
        let corners: [(Double, FacedPart)] = [(corner, .blackStoneCorner), (180 - corner, .yemeniCorner),
                                              (180 + corner, .shamiCorner), (360 - corner, .iraqiCorner)]
        for (angle, part) in corners where abs(ARMath.turn(from: angle, to: fromDoorWall)) <= cornerSpan { return part }
        switch fromDoorWall {
        case corner ..< 180 - corner: return .southEastWall
        case 180 - corner ..< 180 + corner: return .backWall
        case 180 + corner ..< 360 - corner: return .hijrWall
        default: return .doorWall
        }
    }

    // MARK: Building

    private func buildPath(color: ARColor) {
        path.name = "qiblaPath"
        // The chevron points along -z; the path is turned so that -z is the Qiblah.
        let half: Float = 0.26, depth: Float = 0.24, thickness: Float = 0.12
        let outline: [simd_float2] = [
            simd_float2(0, -depth / 2), simd_float2(half, depth / 2), simd_float2(half, depth / 2 + thickness),
            simd_float2(0, -depth / 2 + thickness * 1.5), simd_float2(-half, depth / 2 + thickness), simd_float2(-half, depth / 2),
        ]
        let count = 18
        for i in 0 ..< count {
            let shape = ARDraw.floorShape(outline, color: color)
            let chevron = SCNNode(geometry: shape)
            let distance = 0.75 + Float(i) * 0.46
            chevron.simdPosition = simd_float3(0, 0.012, -distance)
            let rest = CGFloat(max(0.16, 1 - Float(i) / Float(count) * 0.9))
            chevron.opacity = rest * 0.55
            // A wave of light runs out along the line, away from the feet.
            let wave = SCNAction.sequence([
                .wait(duration: Double(i) * 0.085),
                .repeatForever(.sequence([
                    .fadeOpacity(to: rest, duration: 0.28),
                    .fadeOpacity(to: rest * 0.45, duration: 0.6),
                    .wait(duration: Double(count) * 0.085 - 0.88 + 0.5),
                ])),
            ])
            if !ARDraw.holdsStill { chevron.runAction(wave) }
            path.addChildNode(chevron)
            chevrons.append(chevron)
        }
        // And one unbroken line on to the Kaaba, thinning into the distance.
        var points: [simd_float3] = [], colors: [simd_float4] = []
        for step in 0 ... 40 {
            let t = Float(step) / 40
            let distance = 0.5 + t * t * (Self.markerDistance - 0.5)
            points.append(simd_float3(0, 0.008, -distance))
            colors.append(color.opacity(CGFloat(0.75 * (1 - t * 0.75))).vector)
        }
        if let geometry = ARDraw.ribbon(points, colors: colors, width: 0.045, side: ARDraw.floorSide) {
            line.geometry = geometry
        }
        path.addChildNode(line)
        // Yaw carries -z (north) round to the Qiblah: north goes to azimuth -yaw.
        path.simdEulerAngles = simd_float3(0, Float(-ARMath.radians(qiblaAzimuth)), 0)
        root.addChildNode(path)
    }

    private func buildMarker(faceAzimuth: Double, color: ARColor) {
        marker.name = "qiblaMarker"
        let model = KaabaModel.make(.building)
        let scale = Self.markerHeight / KaabaModel.height
        model.simdScale = simd_float3(repeating: scale)
        // The model's door wall is its +x, which is azimuth 90 before any turn; a yaw turns azimuths back by itself.
        model.simdEulerAngles = simd_float3(0, Float(ARMath.radians(90 - faceAzimuth)), 0)
        marker.addChildNode(model)

        // A beam standing over it, to find it by from across a room.
        let picture = ARDraw.image(CGSize(width: 32, height: 256), scale: 1) { context, size in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let gradient = CGGradient(colorsSpace: space, colors: [color.opacity(0).cg, color.opacity(0.10).cg, color.opacity(0.55).cg] as CFArray, locations: [0, 0.55, 1])
            else { return }
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            // Soft at its edges.
            context.setBlendMode(.destinationIn)
            if let across = CGGradient(colorsSpace: space, colors: [ARColor(1, 1, 1, 0).cg, ARColor.white.cg, ARColor(1, 1, 1, 0).cg] as CFArray, locations: [0, 0.5, 1]) {
                context.drawLinearGradient(across, start: .zero, end: CGPoint(x: size.width, y: 0), options: [])
            }
        }
        let plane = SCNPlane(width: 2.6, height: 34)
        plane.materials = [ARDraw.flat(picture as Any, additive: true)]
        beam.geometry = plane
        beam.simdPosition = simd_float3(0, Self.markerHeight + 17, 0)
        let turn = SCNBillboardConstraint()
        turn.freeAxes = .Y
        beam.constraints = [turn]
        marker.addChildNode(beam)

        marker.simdPosition = forward * Self.markerDistance
        root.addChildNode(marker)
        marks.append(ARMark(id: "makkah", node: marker, local: simd_float3(0, Self.markerHeight + 1.6, 0), rank: 0))
    }

    /// The compass on the floor: a ring round the feet with a tick every 30 degrees and the four winds.
    private func buildRose(winds: [String]) {
        let rose = SCNNode()
        rose.name = "rose"
        let radius: Float = 1.05
        var points: [simd_float3] = [], colors: [simd_float4] = []
        for step in 0 ... 72 {
            let d: simd_float3 = ARMath.direction(azimuth: Double(step) * 5, altitude: 0)
            points.append(d * radius + simd_float3(0, 0.006, 0))
            colors.append(ARColor(1, 1, 1, 0.5).vector)
        }
        if let ring = ARDraw.ribbon(points, colors: colors, width: 0.014, side: ARDraw.floorSide) {
            rose.addChildNode(SCNNode(geometry: ring))
        }
        for step in 0 ..< 12 {
            let d: simd_float3 = ARMath.direction(azimuth: Double(step) * 30, altitude: 0)
            let long: Float = step % 3 == 0 ? 0.13 : 0.06
            let tick = [d * (radius - long) + simd_float3(0, 0.006, 0), d * radius + simd_float3(0, 0.006, 0)]
            let shade = ARColor(1, 1, 1, step % 3 == 0 ? 0.85 : 0.5).vector
            if let geometry = ARDraw.ribbon(tick, colors: [shade, shade], width: step % 3 == 0 ? 0.022 : 0.012, side: ARDraw.floorSide) {
                rose.addChildNode(SCNNode(geometry: geometry))
            }
        }
        // The letters lie on the floor outside the ring, their feet toward the middle, so they read from it.
        for (index, wind) in winds.prefix(4).enumerated() {
            guard let picture = ARDraw.text(wind, points: 40, weight: 0.5, color: ARColor(1, 1, 1, index == 0 ? 0.95 : 0.7)) else { continue }
            let height: CGFloat = 0.16
            let plane = SCNPlane(width: height * picture.size.width / picture.size.height, height: height)
            plane.materials = [ARDraw.flat(picture.image)]
            let letter = SCNNode(geometry: plane)
            let azimuth = Double(index) * 90
            let d: simd_float3 = ARMath.direction(azimuth: azimuth, altitude: 0)
            letter.simdPosition = d * (radius + 0.17) + simd_float3(0, 0.007, 0)
            // Laid flat, then turned so its top points away from the middle.
            let flat = simd_quatf(angle: -.pi / 2, axis: simd_float3(1, 0, 0))
            let turn = simd_quatf(angle: Float(-ARMath.radians(azimuth)), axis: simd_float3(0, 1, 0))
            letter.simdOrientation = turn * flat
            rose.addChildNode(letter)
        }
        root.addChildNode(rose)
    }

    /// The line turns green while the phone is pointed along it.
    func setFacing(_ facing: Bool, color: ARColor = .gold) {
        guard facing != isFacing else { return }
        isFacing = facing
        let shade = (facing ? Self.facingColor : color).platform
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.25
        for chevron in chevrons { chevron.geometry?.firstMaterial?.diffuse.contents = shade }
        SCNTransaction.commit()
    }

    // MARK: The prayer mat

    static let matSize = simd_float2(0.70, 1.15)

    /// A prayer mat lying on the floor, its head (the arch) toward -z. The stage turns it to the Qiblah.
    static func prayerMat() -> SCNNode {
        let size = CGSize(width: CGFloat(matSize.x) * 400, height: CGFloat(matSize.y) * 400)
        let picture = ARDraw.image(size, scale: 2, opaque: true) { context, size in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
            let field = ARColor(0.06, 0.33, 0.30), deep = ARColor(0.03, 0.20, 0.19)
            let gold = ARColor(0.88, 0.72, 0.36), cream = ARColor(0.95, 0.90, 0.78)
            if let gradient = CGGradient(colorsSpace: space, colors: [field.cg, deep.cg] as CFArray, locations: [0, 1]) {
                context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
            // Borders, one inside the other.
            context.setStrokeColor(gold.cg)
            context.setLineWidth(9)
            context.stroke(CGRect(origin: .zero, size: size).insetBy(dx: 12, dy: 12))
            context.setStrokeColor(cream.opacity(0.8).cg)
            context.setLineWidth(2.5)
            context.stroke(CGRect(origin: .zero, size: size).insetBy(dx: 26, dy: 26))
            // A row of small diamonds down each long side.
            context.setFillColor(gold.opacity(0.85).cg)
            for i in 0 ..< 13 {
                let y = 46 + CGFloat(i) * (size.height - 92) / 12
                for x in [CGFloat(19), size.width - 19] {
                    context.move(to: CGPoint(x: x, y: y - 5)); context.addLine(to: CGPoint(x: x + 4, y: y))
                    context.addLine(to: CGPoint(x: x, y: y + 5)); context.addLine(to: CGPoint(x: x - 4, y: y))
                    context.closePath(); context.fillPath()
                }
            }
            // The arch at the head: where the forehead goes, pointing the way.
            let left: CGFloat = 52, right = size.width - 52, top: CGFloat = 54, foot = size.height - 60
            let arch = CGMutablePath()
            arch.move(to: CGPoint(x: left, y: foot))
            arch.addLine(to: CGPoint(x: left, y: top + 120))
            arch.addCurve(to: CGPoint(x: size.width / 2, y: top), control1: CGPoint(x: left, y: top + 55), control2: CGPoint(x: size.width / 2 - 34, y: top + 34))
            arch.addCurve(to: CGPoint(x: right, y: top + 120), control1: CGPoint(x: size.width / 2 + 34, y: top + 34), control2: CGPoint(x: right, y: top + 55))
            arch.addLine(to: CGPoint(x: right, y: foot))
            arch.closeSubpath()
            context.setFillColor(ARColor(0.09, 0.42, 0.38).cg)
            context.addPath(arch); context.fillPath()
            context.setStrokeColor(gold.cg)
            context.setLineWidth(4)
            context.addPath(arch); context.strokePath()
            // A lamp hanging in the arch, as on many mats.
            let lamp = CGPoint(x: size.width / 2, y: top + 118)
            context.setStrokeColor(gold.opacity(0.9).cg)
            context.setLineWidth(2)
            context.move(to: CGPoint(x: lamp.x, y: top + 22)); context.addLine(to: CGPoint(x: lamp.x, y: lamp.y - 22)); context.strokePath()
            context.setFillColor(gold.cg)
            context.move(to: CGPoint(x: lamp.x, y: lamp.y - 24))
            context.addQuadCurve(to: CGPoint(x: lamp.x, y: lamp.y + 26), control: CGPoint(x: lamp.x + 30, y: lamp.y + 4))
            context.addQuadCurve(to: CGPoint(x: lamp.x, y: lamp.y - 24), control: CGPoint(x: lamp.x - 30, y: lamp.y + 4))
            context.fillPath()
            // Where the feet stand.
            context.setStrokeColor(cream.opacity(0.35).cg)
            context.setLineWidth(2)
            context.move(to: CGPoint(x: left + 26, y: foot - 54)); context.addLine(to: CGPoint(x: right - 26, y: foot - 54)); context.strokePath()
        }
        let plane = SCNPlane(width: CGFloat(matSize.x), height: CGFloat(matSize.y))
        plane.cornerRadius = 0.012
        // Its own colours whatever the light, and solid: it hides the line that runs under it.
        let material = ARDraw.flat(picture as Any, doubleSided: true, depth: true)
        plane.materials = [material]
        let cloth = SCNNode(geometry: plane)
        // Laid flat: the picture's top becomes -z.
        cloth.simdEulerAngles = simd_float3(-.pi / 2, 0, 0)
        cloth.simdPosition = simd_float3(0, 0.02, 0)
        cloth.renderingOrder = -1
        let mat = SCNNode()
        mat.name = "prayerMat"
        mat.addChildNode(cloth)
        // A little shade round it, so it sits on the floor instead of floating over it.
        let shade = SCNPlane(width: CGFloat(matSize.x) + 0.16, height: CGFloat(matSize.y) + 0.16)
        let soft = ARDraw.image(CGSize(width: 64, height: 96), scale: 1) { context, size in
            context.setShadow(offset: .zero, blur: 9, color: ARColor(0, 0, 0, 0.7).cg)
            context.setFillColor(ARColor(0, 0, 0, 0.55).cg)
            context.fill(CGRect(origin: .zero, size: size).insetBy(dx: 12, dy: 12))
        }
        shade.materials = [ARDraw.flat(soft as Any)]
        let shadow = SCNNode(geometry: shade)
        shadow.simdEulerAngles = simd_float3(-.pi / 2, 0, 0)
        shadow.simdPosition = simd_float3(0, 0.002, 0)
        mat.addChildNode(shadow)
        return mat
    }

    /// A floor to stand on when there is no camera: fine rings and spokes fading out round the feet.
    static func drawnFloor(radius: CGFloat = 30) -> SCNNode {
        let picture = ARDraw.image(CGSize(width: 512, height: 512), scale: 2) { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let perMetre = size.width / (radius * 2)
            for ring in stride(from: 2.0, through: Double(radius), by: 2.0) {
                let alpha = 0.22 * max(0, 1 - ring / Double(radius))
                context.setStrokeColor(ARColor(1, 1, 1, alpha).cg)
                context.setLineWidth(0.7)
                let r = CGFloat(ring) * perMetre
                context.strokeEllipse(in: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2))
            }
            for spoke in 0 ..< 24 {
                let t = CGFloat(spoke) / 24 * 2 * .pi
                context.setStrokeColor(ARColor(1, 1, 1, 0.07).cg)
                context.setLineWidth(0.6)
                context.move(to: CGPoint(x: centre.x + cos(t) * 2 * perMetre, y: centre.y + sin(t) * 2 * perMetre))
                context.addLine(to: CGPoint(x: centre.x + cos(t) * radius * 0.8 * perMetre, y: centre.y + sin(t) * radius * 0.8 * perMetre))
                context.strokePath()
            }
        }
        let plane = SCNPlane(width: radius * 2, height: radius * 2)
        plane.materials = [ARDraw.flat(picture as Any)]
        let node = SCNNode(geometry: plane)
        node.simdEulerAngles = simd_float3(-.pi / 2, 0, 0)
        node.name = "drawnFloor"
        node.renderingOrder = -20
        return node
    }
}
