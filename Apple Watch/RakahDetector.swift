import Foundation

/// Counts rakahs from the watch's motion: Core Motion's `deviceMotion.gravity` (in g, in the watch's own
/// axes: x along the forearm, z out of the screen) and the size of its `rotationRate` (radians a second).
/// Plain Swift with no Core Motion, so the whole rule can be run on made-up or recorded samples (Abu,
/// 2026-12-01: "Apple Watch islamic resource rakah counter, uses the gyroscope to measure movement").
///
/// Which way the watch FACES is what tells the postures apart, and the gravity vector (the accelerometer
/// and gyroscope fused) gives exactly that:
///
/// - Standing with the hands folded: the screen faces forward, so z is near 0.
/// - Ruku, hands on the knees: the forearm hangs with the fingers down, and the screen faces forward or a
///   little down (z near 0 or above).
/// - Sujood, and the sitting between and after: the hand is flat, palm down, so the screen faces up
///   (z is strongly negative).
///
/// Every rakah has exactly one ruku, and the sujood comes after it. So a rakah is counted when a ruku is
/// followed by the screen facing up. Sujood, the sitting between the two sujood, and the tashahhud all
/// look the same from the wrist, and that is fine: they make one "down" stretch per rakah. Requiring the
/// ruku first is what keeps a glance at the watch while standing, or a sajdah of recitation, from
/// counting. Sujood as-sahw at the end never stands up, so it never counts either.
///
/// The gyroscope's part: a ruku is HELD, hands resting on the knees, while kneeling down into a sajdah of
/// recitation passes through the same angle on the move. Only a still bow counts as a ruku.
struct RakahDetector {
    /// What the wrist says the body is doing.
    enum Posture: Equatable {
        /// Standing, bowing, or rising from ruku: the screen is on its side or facing down.
        case up
        /// Sujood or sitting: the screen faces up.
        case down
    }

    struct Tuning {
        /// The screen faces up past this (z below it) to begin a down stretch...
        var downBelow = -0.5
        /// ...and must come back above this to end one. The gap between the two keeps a wobble at
        /// the edge from flipping the posture back and forth.
        var upAbove = -0.3
        /// How long the new posture must hold before it is believed. A sujood lasts two seconds or
        /// more; a hand moving from the floor to the thigh is under one.
        var downHold: TimeInterval = 1.2
        var upHold: TimeInterval = 1.0
        /// A bow: the fingers pointing down (the forearm's share of gravity above this) with the
        /// screen not facing up (z above `bowScreenAbove`)...
        var bowForearm = 0.55
        var bowScreenAbove = -0.35
        /// ...held still (turning slower than `stillBelow`, radians a second) for `bowHold`. The
        /// shortest calm ruku, one "subhaana rabbiyal-adheem", is about a second and a half.
        var stillBelow = 0.6
        var bowHold: TimeInterval = 1.2
        /// The gravity vector is smoothed over about this long before any of the above is checked.
        var smoothing: TimeInterval = 0.25
    }

    let tuning: Tuning

    /// Rakahs counted so far.
    private(set) var rakahs = 0
    /// Starts as down: the counter is started while looking at the screen, and that must not read as
    /// a sujood.
    private(set) var posture: Posture = .down
    /// A ruku has been seen since the last counted rakah.
    private(set) var sawRuku = false
    /// The wrist is at the bowing angle right now, still or not (for the posture label).
    private(set) var isBowing = false

    private var pendingSince: TimeInterval?
    private var bowSince: TimeInterval?
    private var lastTime: TimeInterval?
    private var smoothed: (x: Double, y: Double, z: Double)?

    /// Which end of the x axis the fingers are on. It depends on the wrist the watch is worn on and which
    /// side the crown faces, so it is learned instead: in a counted sujood the fingers are always lower
    /// than the elbow, so gravity's x there points the way the fingers do. Until the first sujood both
    /// ends count, which only matters if the hands are raised for takbir AND a glance follows before the
    /// first ruku.
    private var fingersEvidence = 0.0
    private var inCountedSujood = false

    init(tuning: Tuning = Tuning()) {
        self.tuning = tuning
    }

    /// Feeds one sample: gravity in g, and how fast the watch is turning in radians a second. Returns true
    /// when this sample completed a rakah.
    @discardableResult
    mutating func add(x: Double, y: Double, z: Double, rotation: Double, at time: TimeInterval) -> Bool {
        let dt = lastTime.map { time - $0 } ?? 0
        let g = smooth(x: x, y: y, z: z, at: time)

        if inCountedSujood && dt > 0 && dt < 1 {
            fingersEvidence += g.x * dt
        }

        isBowing = fingersDown(g.x) > tuning.bowForearm && g.z > tuning.bowScreenAbove
        if posture == .up && isBowing && rotation < tuning.stillBelow {
            if bowSince == nil { bowSince = time }
            if let since = bowSince, time - since >= tuning.bowHold { sawRuku = true }
        } else {
            bowSince = nil
        }

        switch posture {
        case .up:
            guard g.z < tuning.downBelow else { pendingSince = nil; return false }
            if pendingSince == nil { pendingSince = time }
            guard let since = pendingSince, time - since >= tuning.downHold else { return false }
            posture = .down
            pendingSince = nil
            bowSince = nil
            // Down without a ruku first: a glance at the watch, or a sajdah of recitation. It changes
            // the posture but counts nothing, and the ruku still to come is still waited for.
            guard sawRuku else { return false }
            sawRuku = false
            inCountedSujood = true
            rakahs += 1
            return true
        case .down:
            guard g.z > tuning.upAbove else { pendingSince = nil; return false }
            if pendingSince == nil { pendingSince = time }
            guard let since = pendingSince, time - since >= tuning.upHold else { return false }
            posture = .up
            pendingSince = nil
            inCountedSujood = false
            return false
        }
    }

    /// A correction from the screen's minus and plus. The posture is left alone.
    mutating func adjust(by delta: Int) {
        rakahs = max(0, rakahs + delta)
    }

    /// How far the fingers point down: gravity's share along the forearm, toward the fingers once a
    /// sujood has shown which end that is (a second's worth of clear slope), either end before.
    private func fingersDown(_ x: Double) -> Double {
        guard abs(fingersEvidence) > 0.5 else { return abs(x) }
        return fingersEvidence > 0 ? x : -x
    }

    private mutating func smooth(x: Double, y: Double, z: Double, at time: TimeInterval) -> (x: Double, y: Double, z: Double) {
        defer { lastTime = time }
        guard let previous = smoothed, let last = lastTime, time > last else {
            smoothed = (x, y, z)
            return (x, y, z)
        }
        // A gap (the app was paused) starts the smoothing over rather than dragging in a stale value.
        let dt = time - last
        let alpha = dt > 2 ? 1 : dt / (tuning.smoothing + dt)
        let next = (x: previous.x + alpha * (x - previous.x),
                    y: previous.y + alpha * (y - previous.y),
                    z: previous.z + alpha * (z - previous.z))
        smoothed = next
        return next
    }
}
