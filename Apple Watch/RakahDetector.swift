import Foundation

/// Counts rakahs from the watch's motion: Core Motion's `deviceMotion.gravity` (in g, in the watch's own
/// axes: x along the forearm, z out of the screen) and the size of its `rotationRate` (radians a second).
/// Plain Swift with no Core Motion, so the whole rule runs on made-up or recorded samples
/// (UnitTests/RakahDetectorTests.swift). The live side is RakahCounterView.swift.
///
/// Abu, 2026-12-01: "Apple Watch islamic resource rakah counter, uses the gyroscope to measure movement".
/// Abu, 2026-12-22, after praying with it: "never got going", "Redo it all". The first version counted a
/// rakah only when it had recognised a ruku by its angle AND then a sujood, so one unrecognised bow lost
/// the rakah, and the number on the screen went back by one whenever the watch was looked at while
/// standing. This one leans on what the wrist cannot get wrong.
///
/// Which way the watch FACES tells the postures apart, and the gravity vector gives exactly that:
///
/// - Standing (hands folded or at the sides), ruku, rising: the screen faces forward, sideways or a
///   little down, so z is near 0 or above.
/// - Sujood, and the sitting between and after: the hand lies palm down on the floor or the thigh, so
///   the screen faces up and z is negative. Every school puts the hands there.
///
/// How negative is the number the first version had wrong. It wanted z under -0.5, a screen within 60
/// degrees of straight up. Measured on thirty people (Jahan and others, IEEE Access 2023, a watch on
/// the left wrist; their medians, turned into Core Motion's gravity) the screen is NOT flat in either:
///
///     standing, hands folded   x 0.20   z +0.15
///     ruku                     x 0.87   z +0.46
///     standing after ruku      x 0.92   z -0.20
///     sujood                   x 0.41   z -0.51
///     sitting                  x 0.46   z -0.61
///
/// So half of all wrists never reached the old line in sujood. On z alone the two groups are only 0.3
/// apart (-0.20 standing after ruku, -0.51 in sujood). The forearm separates them better: it hangs
/// down while standing (x 0.92) and lies nearly level on the floor or the thigh (x 0.41, 0.46). So the
/// posture is read from z + x / 2, where the standing postures are 0.25 and above and the sitting and
/// sujood are -0.30 and below, and an arm hanging straight down is standing whatever the screen says.
///
/// So the prayer, from the wrist, is long stretches UP and long stretches DOWN, one of each per rakah.
/// A rakah is counted when a DOWN stretch has held for a few seconds after at least `standingAtLeast`
/// of UP since the last one. That needs no ruku, so a bow it cannot recognise costs nothing.
///
/// Looking at the watch also turns the screen up. Two things keep a look from counting:
///
/// - It is short. Without a ruku seen first the down stretch must hold for `downWithoutRuku`, longer
///   than a look and shorter than sujood, sitting, sujood.
/// - A ruku seen first (a still bow: fingers pointing down the shins) shortens the wait to
///   `downAfterRuku`, so the tap on the wrist comes early in the first sujood. It only ever speeds a
///   count up; it never decides one.
///
/// A sajdah of recitation has no ruku before it and is usually shorter than `downWithoutRuku`, so it
/// mostly adds nothing. Sujood as-sahw never stands up first, so it never counts.
struct RakahDetector {
    /// What the wrist says the body is doing.
    enum Posture: Equatable {
        /// Standing, bowing, or rising: the screen is on its side or facing down.
        case up
        /// Sujood or sitting: the screen faces up.
        case down
    }

    struct Tuning {
        /// The posture is read from z plus this much of the forearm's share of gravity...
        var forearmWeight = 0.5
        /// ...which must fall under this to begin a down stretch...
        var downBelow = -0.13
        /// ...and come back above this to end one. The gap between the two keeps a wobble at the
        /// edge from flipping the posture back and forth.
        var upAbove = 0.07
        /// With the forearm's share over this the arm hangs at the side: standing.
        var armHangsAbove = 0.9
        /// How long the new posture must hold before it is believed: longer than a hand moving from
        /// the floor to the thigh.
        var downHold: TimeInterval = 0.8
        var upHold: TimeInterval = 0.8
        /// Upright this long since the last rakah before the next can count. The shortest standing
        /// is a quick Fatihah and a ruku, well over this; a hand lifted in the sitting is under it.
        var standingAtLeast: TimeInterval = 8
        /// How long the screen must face up before the rakah is counted: after a ruku was seen...
        var downAfterRuku: TimeInterval = 2
        /// ...and without one. Sujood, sitting and sujood together are longer; a look at the watch
        /// and most sajdahs of recitation are shorter.
        var downWithoutRuku: TimeInterval = 5
        /// A bow: the fingers pointing down the shins (the forearm's share of gravity above this)
        /// with the screen turned a little toward the floor (z above `bowScreenAbove`). An arm
        /// hanging at the side points down as well, but its screen faces sideways...
        var bowForearm = 0.6
        var bowScreenAbove = 0.15
        /// ...held still (turning slower than `stillBelow`, radians a second) for `bowHold`.
        var stillBelow = 0.8
        var bowHold: TimeInterval = 0.8
        /// The gravity vector is smoothed over about this long before any of the above is checked.
        var smoothing: TimeInterval = 0.25
        /// Samples farther apart than this mean the app was not running in between.
        var gap: TimeInterval = 2
    }

    let tuning: Tuning

    /// Rakahs counted so far.
    private(set) var rakahs = 0
    /// Starts as down: the counter is started while looking at the screen, and that must not read as
    /// a sujood.
    private(set) var posture: Posture = .down
    /// The worshipper has been upright since Start.
    private(set) var hasStood = false
    /// A ruku has been seen since the last counted rakah.
    private(set) var sawRuku = false
    /// The wrist is at the bowing angle right now, still or not (for the posture label).
    private(set) var isBowing = false
    /// Time lost to gaps between samples since the worshipper first stood: the app was paused with
    /// the wrist down, and what happened then was not seen.
    private(set) var unseen: TimeInterval = 0

    /// Upright time gathered since the last counted rakah. A look at the watch in between is not
    /// added and does not start it over.
    private var standing: TimeInterval = 0
    /// The worshipper has been upright since the last counted rakah.
    private var stoodSinceCount = false
    private var downSince: TimeInterval?
    private var countedThisStretch = false

    private var pendingSince: TimeInterval?
    private var bowSince: TimeInterval?
    private var lastTime: TimeInterval?
    private var smoothed: (x: Double, y: Double, z: Double)?

    /// Which end of the x axis the fingers are on. It depends on the wrist the watch is worn on and which
    /// side the crown faces, so it is learned instead: in sujood and sitting the fingers are lower than
    /// the elbow, so gravity's x there points the way the fingers do. Until the first counted rakah both
    /// ends count.
    private var fingersEvidence = 0.0
    private var inCountedStretch = false

    init(tuning: Tuning = Tuning()) {
        self.tuning = tuning
    }

    /// The rakah being prayed: the one after the last counted once the worshipper has stood again.
    var current: Int { stoodSinceCount ? rakahs + 1 : max(rakahs, 1) }

    /// Feeds one sample: gravity in g, and how fast the watch is turning in radians a second. Returns true
    /// when this sample completed a rakah.
    @discardableResult
    mutating func add(x: Double, y: Double, z: Double, rotation: Double, at time: TimeInterval) -> Bool {
        // One sample that is not a number would stay in the smoothing for good.
        guard x.isFinite, y.isFinite, z.isFinite, time.isFinite else { return false }
        var elapsed = lastTime.map { time - $0 } ?? 0
        if elapsed > tuning.gap {
            // The app was paused. Nothing half-seen before the gap is believed after it, and the
            // time not seen is not time held down: a look at the watch before the pause would
            // otherwise count as a sujood the moment the app ran again.
            if hasStood { unseen += elapsed }
            pendingSince = nil
            bowSince = nil
            if downSince != nil { downSince = time }
            elapsed = 0
        }
        elapsed = max(0, elapsed)
        let g = smooth(x: x, y: y, z: z, at: time)

        if inCountedStretch {
            fingersEvidence += g.x * elapsed
        }

        isBowing = fingersDown(g.x) > tuning.bowForearm && g.z > tuning.bowScreenAbove
        let arm = abs(g.x)
        let lift = g.z + tuning.forearmWeight * arm
        let readsUp = lift > tuning.upAbove || arm > tuning.armHangsAbove
        let readsDown = !readsUp && lift < tuning.downBelow
        if posture == .up && isBowing && rotation < tuning.stillBelow {
            if bowSince == nil { bowSince = time }
            if let since = bowSince, time - since >= tuning.bowHold { sawRuku = true }
        } else {
            bowSince = nil
        }

        switch posture {
        case .up:
            standing += elapsed
            guard readsDown else { pendingSince = nil; return false }
            if pendingSince == nil { pendingSince = time }
            guard let since = pendingSince, time - since >= tuning.downHold else { return false }
            posture = .down
            pendingSince = nil
            bowSince = nil
            downSince = since
            countedThisStretch = false
            return countIfHeld(at: time)
        case .down:
            if readsUp {
                if pendingSince == nil { pendingSince = time }
                if let since = pendingSince, time - since >= tuning.upHold {
                    posture = .up
                    pendingSince = nil
                    downSince = nil
                    inCountedStretch = false
                    hasStood = true
                    stoodSinceCount = true
                    return false
                }
            } else {
                pendingSince = nil
            }
            return countIfHeld(at: time)
        }
    }

    /// Down long enough, after standing long enough: one rakah, once per down stretch.
    private mutating func countIfHeld(at time: TimeInterval) -> Bool {
        guard !countedThisStretch, let since = downSince, standing >= tuning.standingAtLeast else { return false }
        guard time - since >= (sawRuku ? tuning.downAfterRuku : tuning.downWithoutRuku) else { return false }
        countedThisStretch = true
        inCountedStretch = true
        standing = 0
        stoodSinceCount = false
        sawRuku = false
        rakahs += 1
        return true
    }

    /// A correction from the screen's minus and plus. The posture is left alone.
    mutating func adjust(by delta: Int) {
        // The first plus, with nothing counted yet (2026-12-25): the screen shows the rakah being prayed,
        // which is the first both with none counted and with one counted and the worshipper still down,
        // so the tap changed nothing to look at. A plus there says one is done and the second has begun.
        if delta > 0, rakahs == 0, !stoodSinceCount { stoodSinceCount = true }
        rakahs = max(0, rakahs + delta)
    }

    /// How far the fingers point down: gravity's share along the forearm, toward the fingers once a
    /// counted stretch has shown which end that is (a second's worth of clear slope), either end before.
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
        let alpha = dt > tuning.gap ? 1 : dt / (tuning.smoothing + dt)
        let next = (x: previous.x + alpha * (x - previous.x),
                    y: previous.y + alpha * (y - previous.y),
                    z: previous.z + alpha * (z - previous.z))
        smoothed = next
        return next
    }

    #if DEBUG
    /// `-rakahCounterPreview N`: standing in rakah N, for screenshots on a simulator, which has no
    /// motion to drive it.
    mutating func preview(standingIn rakah: Int) {
        rakahs = max(0, rakah - 1)
        posture = .up
        hasStood = true
        stoodSinceCount = true
    }
    #endif
}
