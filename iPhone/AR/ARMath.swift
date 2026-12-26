// The arithmetic under the AR views: directions, and where true north is in the room the camera sees.
//
// Everything the AR views draw is laid out in ONE frame, "the north frame": x is east, y is up and z is south,
// so north is -z. A direction in the sky is an azimuth (degrees clockwise from true north) and an altitude
// (degrees above the horizon). The camera's own world (ARKit's, which starts wherever the phone happened to
// point) is turned onto that frame by one angle about the vertical, and `ARNorthFinder` is what finds it.
//
// No UIKit, ARKit or SceneKit here, so all of it is tested without a phone (UnitTests/ARMathTests.swift).
import Foundation
import simd

enum ARMath {
    static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }
    static func degrees(_ radians: Double) -> Double { radians * 180 / .pi }

    /// An angle brought into 0 ..< 360.
    static func wrapped(_ degrees: Double) -> Double {
        let r = degrees.truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }

    /// The shortest turn from one bearing to another, in -180 ... 180. Positive is clockwise (to the right).
    static func turn(from: Double, to: Double) -> Double {
        var d = (to - from).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }

    /// The unit vector, in the north frame, toward a place in the sky.
    static func direction(azimuth: Double, altitude: Double) -> simd_double3 {
        let a = radians(azimuth), h = radians(altitude)
        return simd_double3(cos(h) * sin(a), sin(h), -cos(h) * cos(a))
    }

    static func direction(azimuth: Double, altitude: Double) -> simd_float3 {
        let d: simd_double3 = direction(azimuth: azimuth, altitude: altitude)
        return simd_float3(Float(d.x), Float(d.y), Float(d.z))
    }

    /// The azimuth and altitude a north-frame vector points to. Straight up or down has no azimuth: 0 is given.
    static func bearing(of vector: simd_double3) -> (azimuth: Double, altitude: Double) {
        let length = simd_length(vector)
        guard length > 0 else { return (0, 0) }
        let v = vector / length
        let altitude = degrees(asin(max(-1, min(1, v.y))))
        guard abs(v.x) > 1e-9 || abs(v.z) > 1e-9 else { return (0, altitude) }
        return (wrapped(degrees(atan2(v.x, -v.z))), altitude)
    }

    /// The angle between two directions in the sky, in degrees.
    static func separation(azimuth a1: Double, altitude h1: Double, azimuth a2: Double, altitude h2: Double) -> Double {
        let d1: simd_double3 = direction(azimuth: a1, altitude: h1)
        let d2: simd_double3 = direction(azimuth: a2, altitude: h2)
        return degrees(acos(max(-1, min(1, simd_dot(d1, d2)))))
    }
}

// MARK: - Where true north is in the camera's world

/// What the motion sensors say about how the phone is held, as Core Motion gives it with a reference frame
/// whose x is north and whose z is up (`xTrueNorthZVertical` or its magnetic twin).
struct ARDeviceAttitude {
    /// The three rows of `CMAttitude.rotationMatrix`: (m11, m12, m13), (m21, m22, m23), (m31, m32, m33).
    var row1: simd_double3
    var row2: simd_double3
    var row3: simd_double3
    /// `CMDeviceMotion.gravity`: which way is down, along the phone's own right, top and face.
    var gravity: simd_double3
}

/// Finds the one angle the AR views need: how far the camera's world is turned from the north frame.
///
/// The compass is noisy from one reading to the next, and the camera's sense of the room is steady. So every
/// reading is one vote for where north is in the room, and the votes are averaged: the line on the floor
/// holds still while the phone moves, which a compass needle never does. A reading that jumps and stays
/// jumped (the compass was recalibrated, or the camera lost the room and started again) wins after a
/// moment instead of being averaged away over half a minute.
///
/// Two conventions here cannot be checked without a phone in hand, so neither is trusted: which way round
/// Core Motion's matrix goes, and which side of the phone the camera calls "right". Gravity is known in
/// every frame involved, so each reading says which reading of the convention it agrees with
/// (`matrixIsReferenceToDevice`, `quarterTurnVotes`), and that one is used.
struct ARNorthFinder {
    /// The turn about the vertical, in radians, that carries the north frame onto the camera's world: the
    /// value for the root node's `eulerAngles.y`. Nil until the first usable reading.
    private(set) var yaw: Double?
    /// How many readings have been taken in.
    private(set) var samples = 0

    private var fast: Double?
    private var disagreeingSince: TimeInterval?
    private var lastTime: TimeInterval?
    private var startTime: TimeInterval?
    /// How well each of the four ways the camera could sit on the phone has agreed with gravity so far.
    private(set) var quarterTurnVotes = [0.0, 0.0, 0.0, 0.0]

    /// The camera's axes are the phone's turned a quarter about the screen: its right is the phone's bottom
    /// edge, its up is the phone's right edge (the picture is upright with the phone on its left side).
    static let expectedQuarterTurn = 1

    /// Seconds over which the steady value follows the compass, once settled.
    static let settledSpan = 4.0
    /// The first second follows quickly, so the line does not swing in from wherever the phone woke up.
    static let openingSpan = 0.25
    /// A quick average kept beside the steady one, to notice a real jump.
    static let fastSpan = 0.5
    /// How far the two may differ, and for how long, before the steady one gives way.
    static let jumpDegrees = 12.0
    static let jumpSeconds = 1.2
    /// A reading whose "up" is this far from the camera's is from a different moment than the camera frame.
    static let maximumTiltMismatchDegrees = 8.0

    mutating func reset() {
        self = ARNorthFinder()
    }

    /// Takes one reading in. `camera` is the rotation part of the camera's transform (camera to world), and
    /// `time` any clock in seconds. Returns false when the reading was set aside.
    @discardableResult
    mutating func add(_ attitude: ARDeviceAttitude, camera: simd_double3x3, at time: TimeInterval) -> Bool {
        vote(attitude, camera: camera)
        guard let reading = Self.northYaw(attitude, camera: camera, quarterTurn: quarterTurn),
              reading.tiltMismatch <= Self.maximumTiltMismatchDegrees else { return false }
        let theta = reading.yaw
        samples += 1

        guard let steady = yaw, let quick = fast, let last = lastTime, let start = startTime else {
            yaw = theta
            fast = theta
            lastTime = time
            startTime = time
            return true
        }
        let dt = max(0, min(0.25, time - last))
        lastTime = time

        let newQuick = Self.follow(quick, toward: theta, dt: dt, span: Self.fastSpan)
        fast = newQuick
        let span = time - start < 1 ? Self.openingSpan : Self.settledSpan
        var newSteady = Self.follow(steady, toward: theta, dt: dt, span: span)

        if abs(Self.delta(from: newSteady, to: newQuick)) > ARMath.radians(Self.jumpDegrees) {
            let since = disagreeingSince ?? time
            disagreeingSince = since
            if time - since >= Self.jumpSeconds {
                newSteady = newQuick
                disagreeingSince = nil
            }
        } else {
            disagreeingSince = nil
        }
        yaw = newSteady
        return true
    }

    /// Which of the four seatings of the camera on the phone to use: the expected one, unless gravity has
    /// plainly voted for another.
    var quarterTurn: Int {
        let expected = quarterTurnVotes[Self.expectedQuarterTurn]
        guard let best = quarterTurnVotes.indices.max(by: { quarterTurnVotes[$0] < quarterTurnVotes[$1] }),
              best != Self.expectedQuarterTurn, quarterTurnVotes[best] > 20, quarterTurnVotes[best] > expected + 10
        else { return Self.expectedQuarterTurn }
        return best
    }

    private mutating func vote(_ attitude: ARDeviceAttitude, camera: simd_double3x3) {
        // World "down" as the camera sees it, and as the phone feels it. Only the part lying in the screen
        // says anything about a turn about the screen, so a phone lying flat casts no vote.
        let downInCamera = camera.transpose * simd_double3(0, -1, 0)
        let g = attitude.gravity
        guard simd_length(g) > 0.5 else { return }
        for k in 0 ..< 4 {
            let seen = Self.deviceToCamera(simd_normalize(g), quarterTurn: k)
            quarterTurnVotes[k] += seen.x * downInCamera.x + seen.y * downInCamera.y
        }
    }

    // MARK: The arithmetic, pure

    /// A vector's parts along the phone's right, top and face, as parts along the camera's right, up and back.
    static func deviceToCamera(_ v: simd_double3, quarterTurn: Int) -> simd_double3 {
        switch ((quarterTurn % 4) + 4) % 4 {
        case 0: return simd_double3(v.x, v.y, v.z)
        case 1: return simd_double3(-v.y, v.x, v.z)
        case 2: return simd_double3(-v.x, -v.y, v.z)
        default: return simd_double3(v.y, -v.x, v.z)
        }
    }

    /// Whether Core Motion's matrix takes the reference frame's vectors to the phone's (true) or the phone's
    /// to the reference frame's (false), judged by which one puts gravity where the phone feels it.
    static func matrixIsReferenceToDevice(_ a: ARDeviceAttitude) -> Bool {
        let g = simd_length(a.gravity) > 0 ? simd_normalize(a.gravity) : a.gravity
        let downIfReferenceToDevice = -simd_double3(a.row1.z, a.row2.z, a.row3.z)
        let downIfDeviceToReference = -a.row3
        return simd_dot(g, downIfReferenceToDevice) >= simd_dot(g, downIfDeviceToReference)
    }

    /// North and up along the phone's own axes.
    static func northAndUp(_ a: ARDeviceAttitude) -> (north: simd_double3, up: simd_double3) {
        if matrixIsReferenceToDevice(a) {
            return (simd_double3(a.row1.x, a.row2.x, a.row3.x), simd_double3(a.row1.z, a.row2.z, a.row3.z))
        }
        return (a.row1, a.row3)
    }

    /// The phone's own right, top and face as directions in the north frame (the columns, in that order).
    /// This is the whole of how the phone is held, for drawing the world with no camera behind it.
    static func deviceAxes(_ a: ARDeviceAttitude) -> simd_double3x3 {
        // Core Motion's frame is x north, y west, z up; the north frame is x east, y up, z south.
        func northFrame(_ v: simd_double3) -> simd_double3 { simd_double3(-v.y, v.z, -v.x) }
        if matrixIsReferenceToDevice(a) {
            // Reference to phone: each ROW is one of the phone's axes, written in the reference frame.
            return simd_double3x3(columns: (northFrame(a.row1), northFrame(a.row2), northFrame(a.row3)))
        }
        return simd_double3x3(columns: (northFrame(simd_double3(a.row1.x, a.row2.x, a.row3.x)),
                                        northFrame(simd_double3(a.row1.y, a.row2.y, a.row3.y)),
                                        northFrame(simd_double3(a.row1.z, a.row2.z, a.row3.z))))
    }

    /// One reading's answer: the yaw that carries the north frame onto the camera's world, and how far the
    /// phone's "up" is from the camera world's (degrees), which should be next to nothing.
    static func northYaw(_ attitude: ARDeviceAttitude, camera: simd_double3x3,
                         quarterTurn: Int = expectedQuarterTurn) -> (yaw: Double, tiltMismatch: Double)? {
        let (north, up) = northAndUp(attitude)
        let northInWorld = camera * deviceToCamera(north, quarterTurn: quarterTurn)
        let upInWorld = camera * deviceToCamera(up, quarterTurn: quarterTurn)
        let flat = simd_double2(northInWorld.x, northInWorld.z)
        guard simd_length(flat) > 0.2 else { return nil }
        // A turn of yaw about +y carries the frame's north, (0, 0, -1), to (-sin yaw, 0, -cos yaw).
        let yaw = atan2(-northInWorld.x, -northInWorld.z)
        let mismatch = ARMath.degrees(acos(max(-1, min(1, upInWorld.y / max(simd_length(upInWorld), 1e-9)))))
        return (yaw, mismatch)
    }

    /// The shortest way from one angle to another, in radians.
    static func delta(from: Double, to: Double) -> Double {
        var d = (to - from).truncatingRemainder(dividingBy: 2 * .pi)
        if d > .pi { d -= 2 * .pi }
        if d < -.pi { d += 2 * .pi }
        return d
    }

    private static func follow(_ value: Double, toward target: Double, dt: Double, span: Double) -> Double {
        let k = 1 - exp(-dt / span)
        return value + k * delta(from: value, to: target)
    }

    /// The yaw that puts a known thing in the sky (the sun, the moon) exactly where the camera is pointing
    /// at it: `forward` is the camera's line of sight in its own world. Nil when the camera is not within
    /// `tolerance` degrees of that thing's height above the horizon, which is how a lamp is told from the sun.
    static func yaw(sighting forward: simd_double3, ofAzimuth azimuth: Double, altitude: Double,
                    tolerance: Double = 6) -> Double? {
        let length = simd_length(forward)
        guard length > 0 else { return nil }
        let f = forward / length
        let seenAltitude = ARMath.degrees(asin(max(-1, min(1, f.y))))
        guard abs(seenAltitude - altitude) <= tolerance, abs(altitude) < 80 else { return nil }
        // In the north frame the thing is at `azimuth`; in the world the camera sees it along `f`.
        // yaw carries north-frame (sin A, -cos A) onto world (f.x, f.z).
        let a = ARMath.radians(azimuth)
        let frameAngle = atan2(-sin(a), cos(a))      // angle of the frame vector, measured like yaw
        let worldAngle = atan2(-f.x, -f.z)
        return delta(from: 0, to: worldAngle - frameAngle)
    }
}
