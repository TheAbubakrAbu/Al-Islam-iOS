// A stick stood on the floor, and the shadow the sun gives it: the way Dhuhr and Asr are told.
//
// The shadow is worked out, not cast by a light: it lies away from the sun, and it is as long as the stick
// is tall divided by the tangent of the sun's height. Under it is the line its tip draws across the floor
// from morning to evening, with a bead at every hour and a ring where the tip stands at Dhuhr and at Asr.
// Played through the day, the shadow shrinks to its shortest, passes Dhuhr, and grows out to Asr.
//
// A green line from the foot shows the Qiblah, and a green ring the moment the shadow lies along it or
// straight away from it: the Adhan tab's Qiblah by the Sun, seen happening.
//
// Everything is in the north frame (ARMath.swift) with the stick's foot at the origin. Whoever stands it
// somewhere keeps it turned to north.
import Foundation
import SceneKit
import simd

final class ARShadowStick {
    /// A time of day to ring on the line the tip draws.
    struct Stop: Equatable {
        let id: String
        let date: Date
        /// A moment the sun lines up with the Qiblah, ringed in the Qiblah line's green, not a prayer's gold.
        var isQibla = false
    }

    /// The stick's height in metres: short, so that an afternoon's shadow still lies inside a room.
    static let height: Float = 0.5
    /// How far from the foot anything is drawn. A longer shadow runs off the plate.
    static let reach: Float = 6
    /// How far the stone reaches from the foot in the drawn world: a little past the longest shadow.
    static let stoneRadius: Float = reach * 1.08

    let root = SCNNode()
    private(set) var marks: [ARMark] = []
    /// How many times the stick's height its shadow is right now: nil while the sun gives it none.
    private(set) var ratioNow: Double?
    /// Whether the tip of the shadow is near enough to be drawn.
    private(set) var tipIsInReach = false

    private let plate = SCNNode()
    private let day = SCNNode()
    private let shadow = SCNNode()
    private let band = SCNNode()
    private let blot = SCNNode()

    // MARK: The arithmetic

    /// How many times its own height a thing's shadow is, with the sun `altitude` degrees up. Nil while
    /// the sun is down or so near the horizon that the shadow has no end worth the name.
    static func ratio(altitude: Double) -> Double? {
        guard altitude > 0.5 else { return nil }
        return 1 / tan(ARMath.radians(altitude))
    }

    /// Where the tip of the shadow lies from the foot of a stick `height` tall, in the north frame.
    static func tip(azimuth: Double, altitude: Double, height: Float = ARShadowStick.height) -> simd_float3? {
        guard let ratio = ratio(altitude: altitude) else { return nil }
        // Away from the sun.
        let away: simd_float3 = ARMath.direction(azimuth: azimuth + 180, altitude: 0)
        return away * (height * Float(ratio))
    }

    // MARK: Building

    init() {
        root.name = "shadowStick"

        let face = SCNPlane(width: 2, height: 2)
        face.materials = [ARDraw.flat(Self.platePicture() as Any)]
        plate.geometry = face
        plate.simdEulerAngles = simd_float3(-.pi / 2, 0, 0)
        plate.simdPosition = simd_float3(0, 0.002, 0)
        // After everything in the sky, so that what is under the horizon does not show through the stone.
        plate.renderingOrder = 40
        root.addChildNode(plate)

        day.name = "shadowDay"
        root.addChildNode(day)

        // The shadow: a band from the foot, one metre long toward north until it is turned and stretched,
        // and the blot of the ball at its end.
        let half: Float = 0.016
        band.geometry = ARDraw.floorShape([simd_float2(-half, 0), simd_float2(half, 0), simd_float2(half, -1), simd_float2(-half, -1)],
                                          color: ARColor(0, 0, 0, 0.62))
        band.simdPosition = simd_float3(0, 0.010, 0)
        band.renderingOrder = 44
        shadow.addChildNode(band)
        let spot = SCNPlane(width: 0.11, height: 0.11)
        spot.materials = [ARDraw.flat(ARDraw.glow(ARColor(0, 0, 0, 0.7), core: 0.45, pixels: 96) as Any)]
        blot.geometry = spot
        blot.simdEulerAngles = simd_float3(-.pi / 2, 0, 0)
        blot.renderingOrder = 44
        shadow.addChildNode(blot)
        shadow.isHidden = true
        root.addChildNode(shadow)

        // The stick itself: a pale rod on a bronze foot, a gold ball on top to give the shadow an end.
        let rod = SCNCylinder(radius: 0.011, height: CGFloat(Self.height))
        rod.materials = [ARDraw.lit(ARColor(0.90, 0.84, 0.70).platform, roughness: 0.65)]
        root.adding(SCNNode(geometry: rod), at: simd_float3(0, Self.height / 2, 0), named: "rod").renderingOrder = 39
        let foot = SCNCylinder(radius: 0.05, height: 0.012)
        foot.materials = [ARDraw.lit(ARColor(0.36, 0.27, 0.14).platform, roughness: 0.5, metalness: 0.6)]
        root.adding(SCNNode(geometry: foot), at: simd_float3(0, 0.006, 0), named: "foot").renderingOrder = 39
        let ball = SCNSphere(radius: 0.028)
        ball.materials = [ARDraw.lit(ARColor.gold.platform, roughness: 0.35, metalness: 0.85)]
        root.adding(SCNNode(geometry: ball), at: simd_float3(0, Self.height, 0), named: "ball").renderingOrder = 39

        setWorld(drawn: true)
    }

    /// The pale round the shadow falls on: stone under a painted sky, a faint wash over a real floor,
    /// where it is only there so that a dark shadow shows on a dark floor.
    func setWorld(drawn: Bool) {
        let radius: Float = drawn ? Self.stoneRadius : 2.4
        plate.simdScale = simd_float3(radius, radius, 1)
        plate.opacity = drawn ? 1 : 0.3
    }

    /// Lays down the day: the line the tip follows, a bead at each hour, a ring at each stop, and the way
    /// to the Qiblah.
    func rebuild(dayStart: Date, latitude: Double, longitude: Double, stops: [Stop], qiblaAzimuth: Double? = nil) {
        day.childNodes.forEach { $0.removeFromParentNode() }
        marks = []

        if let qiblaAzimuth {
            // From just clear of the foot to its head, a metre and a half out.
            let way: simd_float3 = ARMath.direction(azimuth: qiblaAzimuth, altitude: 0)
            let across = simd_normalize(simd_cross(simd_float3(0, 1, 0), way))
            // A ribbon's colours are taken as linear light: darkened to come out as the head's green.
            let green = simd_float4(0.004, 0.19, 0.056, 1)
            let reach: Float = 1.5
            if let ribbon = ARDraw.ribbon([way * 0.09, way * (reach - 0.1)], colors: [green, green], width: 0.018, side: ARDraw.floorSide) {
                let node = SCNNode(geometry: ribbon)
                node.simdPosition = simd_float3(0, 0.005, 0)
                node.renderingOrder = 41
                day.addChildNode(node)
            }
            let tip = way * reach, back = way * (reach - 0.13)
            let head = SCNNode(geometry: ARDraw.floorShape([tip, back + across * 0.06, back - across * 0.06].map { simd_float2($0.x, $0.z) },
                                                           color: Self.qiblaGreen))
            head.simdPosition = simd_float3(0, 0.005, 0)
            head.renderingOrder = 41
            day.addChildNode(head)
            marks.append(ARMark(id: "shadow.qibla", node: root, local: tip + simd_float3(0, 0.03, 0), rank: 7))
        }

        /// Full near the foot, gone at the edge of the plate.
        func strength(_ point: simd_float3) -> Float {
            let far = simd_length(point) / Self.reach
            return max(0, min(1, (1 - far) / 0.45))
        }
        // Dark enough to read on the pale plate.
        let gold = ARColor.deepGold.vector
        var run: [simd_float3] = []
        func flush() {
            defer { run = [] }
            guard run.count >= 2 else { return }
            let colors = run.map { simd_float4(gold.x, gold.y, gold.z, 0.95 * strength($0)) }
            guard let ribbon = ARDraw.ribbon(run, colors: colors, width: 0.014, side: ARDraw.floorSide) else { return }
            let node = SCNNode(geometry: ribbon)
            node.simdPosition = simd_float3(0, 0.006, 0)
            node.renderingOrder = 41
            day.addChildNode(node)
        }
        let bead = ARDraw.floorShape((0 ..< 14).map { i -> simd_float2 in
            let t = Float(i) / 14 * 2 * .pi
            return simd_float2(cos(t), sin(t)) * 0.02
        }, color: ARColor(0.42, 0.29, 0.06))
        var seconds: TimeInterval = 0
        while seconds <= 86_400 {
            let sun = Celestial.sun(at: dayStart.addingTimeInterval(seconds), latitude: latitude, longitude: longitude)
            if let tip = Self.tip(azimuth: sun.azimuth, altitude: sun.altitude), simd_length(tip) <= Self.reach {
                run.append(tip)
                if Int(seconds) % 3_600 == 0 {
                    let node = SCNNode(geometry: bead)
                    node.simdPosition = tip + simd_float3(0, 0.007, 0)
                    node.opacity = CGFloat(strength(tip))
                    node.renderingOrder = 42
                    day.addChildNode(node)
                }
            } else {
                flush()
            }
            seconds += 300
        }
        flush()

        let ring = Self.ringPicture(fill: ARColor.gold, line: ARColor(0.42, 0.29, 0.06))
        let qiblaRing = Self.ringPicture(fill: Self.qiblaGreen.mixed(with: .white, 0.45), line: Self.qiblaGreen)
        for stop in stops {
            let sun = Celestial.sun(at: stop.date, latitude: latitude, longitude: longitude)
            guard let tip = Self.tip(azimuth: sun.azimuth, altitude: sun.altitude), simd_length(tip) <= Self.reach else { continue }
            let plane = SCNPlane(width: 0.17, height: 0.17)
            plane.materials = [ARDraw.flat((stop.isQibla ? qiblaRing : ring) as Any)]
            let node = SCNNode(geometry: plane)
            node.name = "shadow.\(stop.id)"
            node.simdEulerAngles = simd_float3(-.pi / 2, 0, 0)
            node.simdPosition = tip + simd_float3(0, 0.008, 0)
            node.renderingOrder = 43
            day.addChildNode(node)
            marks.append(ARMark(id: "shadow.\(stop.id)", node: root, local: tip + simd_float3(0, 0.03, 0), rank: stop.isQibla ? 6 : 5))
        }
    }

    /// Turns and stretches the shadow for where the sun is.
    func setMoment(_ sun: CelestialPoint) {
        // A stone floor is bright by day and dim at night. Darkened, not thinned: thinned, what is under
        // the horizon would show through it.
        let light = CGFloat(max(0.34, min(1, (sun.altitude + 6) / 12)))
        plate.geometry?.firstMaterial?.multiply.contents = ARColor(white: light).platform

        guard let ratio = Self.ratio(altitude: sun.altitude),
              let tip = Self.tip(azimuth: sun.azimuth, altitude: sun.altitude) else {
            ratioNow = nil
            tipIsInReach = false
            shadow.isHidden = true
            return
        }
        let length = Self.height * Float(ratio)
        ratioNow = ratio
        tipIsInReach = length <= Self.reach
        shadow.isHidden = false
        // A low sun gives a long, soft shadow.
        shadow.opacity = CGFloat(0.35 + 0.65 * max(0, min(1, (sun.altitude - 0.5) / 10)))
        band.simdEulerAngles = simd_float3(0, -Float(ARMath.radians(sun.azimuth + 180)), 0)
        band.simdScale = simd_float3(1, 1, min(length, Self.reach))
        blot.isHidden = !tipIsInReach
        blot.simdPosition = tip + simd_float3(0, 0.011, 0)
    }

    // MARK: Pictures

    private static func platePicture() -> CGImage? {
        ARDraw.image(CGSize(width: 512, height: 512), scale: 1) { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let stone = ARColor(0.90, 0.86, 0.77)
            let colors = [stone.cg, stone.cg, stone.opacity(0).cg] as CFArray
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 0.55, 1]) else { return }
            context.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre,
                                       endRadius: size.width / 2, options: [])
        }
    }

    /// The Qiblah line's green: dark enough to read on the pale plate.
    private static let qiblaGreen = ARColor(0.07, 0.47, 0.27)

    private static func ringPicture(fill: ARColor, line: ARColor) -> CGImage? {
        ARDraw.image(CGSize(width: 96, height: 96), scale: 1) { context, size in
            let circle = CGRect(origin: .zero, size: size).insetBy(dx: 12, dy: 12)
            context.setFillColor(fill.opacity(0.28).cg)
            context.fillEllipse(in: circle)
            context.setStrokeColor(line.cg)
            context.setLineWidth(9)
            context.strokeEllipse(in: circle)
        }
    }
}
