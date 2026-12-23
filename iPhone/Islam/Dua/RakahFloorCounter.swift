import Foundation

// The phone's Rakah Counter, the counting alone: no camera, no SwiftUI, so every rule here runs in a
// unit test on made-up readings (UnitTests/RakahFloorCounterTests.swift). The camera that feeds it and
// the screens are in RakahCounterPhoneView.swift.
//
// Abu, 2026-12-22, after praying with the first version on a phone and on a watch: "Rakah counter sucks
// doesn't really work", both "never got going", "Redo it all". That version counted single sujood from
// one number (the share of the view closer than 60 cm), behind a gate that only opened once a depth
// frame said the view was clear. Three things were wrong with the shape of it, whatever the numbers:
//
// 1. Nothing moved unless a depth frame arrived. With no frames it sat on its red waiting screen for the
//    whole prayer, and said nothing. `RakahFloorCounter` still needs readings, but the session that owns
//    it watches for silence and changes to another way of counting (RakahCounterPhoneView.swift).
// 2. A point the camera cannot measure has no distance at all, and it was read as FAR. That is what a
//    sujood looks like: the camera measures from about 15 cm, a chest comes down to 20 or 30 cm with
//    loose clothes hanging lower, black cloth cannot be measured at any distance, and with something on
//    the lens the camera can stop sending frames altogether. `FloorCover` asks the opposite question
//    where it can: how much of the far view (the ceiling, the room) can no longer be seen.
// 3. One missed or doubled sujood moved every rakah after it. `RakahFloorCounter` counts a rakah as a
//    GROUP of sujood close together, and a new group needs a real standing between.

// MARK: - One reading

/// One look up from the floor, as numbers.
struct FloorReading: Equatable {
    /// What the depth camera measured, as shares of its view. What is left over could not be measured:
    /// too far (a high ceiling, the sky), too close, or too dark a cloth.
    struct Depth: Equatable {
        /// Measured, and closer than `FloorCover.nearDistance`.
        var near: Double
        /// Measured, and farther.
        var far: Double
        /// How far the near part is on average, in metres. 0 when there is none.
        var nearMetres: Double
    }

    /// How bright the view is.
    struct Light: Equatable {
        /// In stops: each 1 is twice the light.
        var stops: Double
        /// The camera has no exposure left, so anything darker reads the same.
        var isAtLimit: Bool
    }

    var time: TimeInterval
    /// nil when the depth camera gave nothing for this reading (an iPhone without one, or one that has
    /// stopped answering).
    var depth: Depth?
    var light: Light?
}

// MARK: - Is something over the phone?

/// Turns a reading into one number, 0 (the view is clear) to 1 (something covers it).
///
/// By depth where there is depth, in one of two ways:
///
/// - `.view`: standing clear, most of the view was measured as far (a ceiling within range). Then
///   whatever hides that far view is over the phone, measured or not. This is the idea of Belal's app
///   (how much of the standing view the body hides) done with distance, and it is the only way a body
///   too close to measure, or in black, can be told from an empty room. The clear view is what HELD
///   for `steadyFor`, not what one frame showed: the worshipper's own back, bowing a metre over the
///   phone, is measured as far too, and where no ceiling can be measured it is the only far thing
///   there is. A far view that is gone with nothing near and no less light was that, not a body.
/// - `.near`: the clear view could not be measured (outdoors, a high ceiling). Then what is measured
///   as near counts; a body that came too close is remembered for a few seconds; and where most of
///   the view cannot be measured, the light is asked as well.
///
/// The camera can stop answering with something right on the lens. Depth that goes quiet while the
/// view was covered is read as still covered, for `tooCloseFor`.
///
/// By light alone when there is no depth: covered is two stops darker than the clear view. That cannot
/// tell a ruku under a lamp from a sujood, which is why depth comes first, and why rakahs are counted
/// in groups.
struct FloorCover {
    /// The view reads covered at this much, and clear again under `clearBelow`. The gap between the
    /// two keeps a reading that hovers near one line from flickering.
    static let coveredAbove = 0.45
    static let clearBelow = 0.25
    /// Closer than this is over the phone, in metres. The head in ruku is about a metre up, and a body
    /// leaning over to stand passes at half a metre or more.
    static let nearDistance = 0.5
    /// The far view must have filled this much of the clear picture to be judged by.
    static let farViewNeeded = 0.5
    /// Nearer than this is at the edge of what the camera measures.
    static let tooClose = 0.22
    /// A body remembered as too close, or a camera gone quiet over one, is believed this long.
    static let tooCloseFor: TimeInterval = 8
    /// The clear view's far share is what four fifths of this long, uncovered, showed. A standing is
    /// a Fatihah at least; a bow is a few seconds.
    static let steadyFor: TimeInterval = 8
    /// Each far view that turned out not to be the clear one doubles the wait, up to this.
    static let steadyForAtMost: TimeInterval = 32
    /// With no light to ask, a far view hidden with nothing near is believed this long: a sujood
    /// right on the lens in a dark room. Past it, the far view was never the clear one.
    static let unseenFor: TimeInterval = 20

    enum Basis: String, Equatable {
        /// Nothing to judge by.
        case none
        /// The far view, and how much of it is hidden.
        case view
        /// What is measured as near.
        case near
        /// The light.
        case light
    }

    private(set) var basis: Basis = .none

    /// The far share of the clear view: what held for `steadyNeeded` while nothing was over the
    /// phone. Left alone while covered, and until a view has held that long.
    private var clearFar = 0.0
    /// The far shares read since the view was last covered, oldest first, none older than
    /// `steadyNeeded`, and when that stretch began.
    private var farSeen: [(time: TimeInterval, far: Double)] = []
    private var farSeenSince: TimeInterval?
    private var steadyNeeded = FloorCover.steadyFor
    /// The far view has been hidden with nothing near and no light to ask, since then.
    private var unseenSince: TimeInterval?
    /// The light of the clear view, kept the same way.
    private var clearLight: Double?
    private var clearLightAtLimit = true
    private var lastDepth: FloorReading.Depth?
    /// When depth last answered, and how covered it read then.
    private var depthTime: TimeInterval?
    private var depthShare = 0.0
    private var tooCloseSince: TimeInterval?
    private var lastTime: TimeInterval?

    /// How covered the view reads, 0 to 1, or nil when nothing can tell. `isCovered` is the counter's
    /// own settled answer: while it holds, the picture of the clear view is left alone.
    mutating func add(_ reading: FloorReading, isCovered: Bool) -> Double? {
        let elapsed = lastTime.map { max(0, min(reading.time - $0, 1)) } ?? 0
        lastTime = reading.time
        let byLight = lightShare(reading.light, isCovered: isCovered, elapsed: elapsed)

        if let depth = reading.depth {
            defer { lastDepth = depth }
            learnClearView(depth.far, at: reading.time, isCovered: isCovered)
            let near = nearShare(depth, byLight: byLight, at: reading.time)

            var share = near
            if clearFar >= Self.farViewNeeded {
                basis = .view
                share = 1 - min(depth.far / clearFar, 1)
                if share >= Self.clearBelow, near < Self.clearBelow {
                    // The far view is hidden and nothing is measured near. A body too close or too
                    // dark to measure, or a far view that was never the clear one (a long bow)?
                    if let byLight {
                        // Under a body it is darker. As bright as the clear view: nothing is there.
                        if byLight < Self.clearBelow { share = near }
                        unseenSince = nil
                    } else {
                        let since = unseenSince ?? reading.time
                        unseenSince = since
                        if reading.time - since > Self.unseenFor {
                            dropClearView(to: depth.far)
                            share = near
                        }
                    }
                } else {
                    unseenSince = nil
                }
            } else {
                basis = .near
                unseenSince = nil
            }
            depthTime = reading.time
            depthShare = share
            return share
        }

        lastDepth = nil
        tooCloseSince = nil
        unseenSince = nil
        // Depth went quiet: what it read before is no steady view of anything.
        farSeen.removeAll(keepingCapacity: true)
        farSeenSince = nil
        if let last = depthTime, depthShare >= Self.coveredAbove, reading.time - last <= Self.tooCloseFor {
            // Covered when the camera went quiet: something is on the lens. The basis stays.
            return max(depthShare, byLight ?? 0)
        }
        guard let byLight else {
            // No depth, and too dark a room (or no light reading): covered and clear look the same.
            basis = .none
            return nil
        }
        basis = .light
        return byLight
    }

    /// Keeps the picture of the clear view: the far share that at least four fifths of the last
    /// `steadyNeeded`, uncovered, showed. One frame is not believed, and neither is a bow.
    private mutating func learnClearView(_ far: Double, at time: TimeInterval, isCovered: Bool) {
        guard !isCovered else {
            farSeen.removeAll(keepingCapacity: true)
            farSeenSince = nil
            return
        }
        farSeenSince = farSeenSince ?? time
        if let last = farSeen.last, time - last.time < 0.05 {
            // Thirty frames a second are kept as twenty at most, the lower of two close together.
            farSeen[farSeen.count - 1].far = min(last.far, far)
        } else {
            farSeen.append((time, far))
        }
        if let first = farSeen.firstIndex(where: { time - $0.time <= steadyNeeded }), first > 0 {
            farSeen.removeFirst(first)
        }
        guard let since = farSeenSince, time - since >= steadyNeeded else { return }
        let sorted = farSeen.map(\.far).sorted()
        clearFar = sorted[sorted.count / 5]
        if clearFar < Self.farViewNeeded { unseenSince = nil }
    }

    /// The far view believed in was not the clear one: start from what is there now, and ask the
    /// next one to hold for twice as long.
    private mutating func dropClearView(to far: Double) {
        clearFar = far
        farSeen.removeAll(keepingCapacity: true)
        farSeenSince = nil
        unseenSince = nil
        steadyNeeded = min(steadyNeeded * 2, Self.steadyForAtMost)
        basis = clearFar >= Self.farViewNeeded ? .view : .near
    }

    /// What is measured as near. A body that came too close to measure is remembered for a while,
    /// and where most of the view cannot be measured (black cloth, or the open sky?) the light is
    /// asked as well.
    private mutating func nearShare(_ depth: FloorReading.Depth, byLight: Double?, at time: TimeInterval) -> Double {
        if let last = lastDepth, last.near >= 0.5, last.nearMetres < Self.tooClose,
           depth.near < 0.5, depth.far < 0.3 {
            // It was nearly on the lens and now cannot be measured: closer still, not gone.
            tooCloseSince = time
        }
        if depth.far >= 0.3 || (depth.near >= 0.2 && depth.nearMetres >= 0.3) {
            tooCloseSince = nil
        }
        if let since = tooCloseSince, time - since > Self.tooCloseFor {
            tooCloseSince = nil
        }
        var share = tooCloseSince == nil ? depth.near : max(depth.near, 0.9)
        if depth.near + depth.far < 0.5, let byLight { share = max(share, byLight) }
        return share
    }

    /// The light's answer, keeping its picture of the clear view up to date. One stop darker than
    /// clear is the line it clears at, two stops the line it covers at.
    private mutating func lightShare(_ light: FloorReading.Light?, isCovered: Bool, elapsed: TimeInterval) -> Double? {
        guard let light else { return nil }
        if !isCovered {
            let kept = clearLight.map { $0 - 0.1 * elapsed } ?? light.stops
            if light.stops >= kept {
                clearLight = light.stops
                clearLightAtLimit = light.isAtLimit
            } else {
                clearLight = kept
            }
        }
        guard let clear = clearLight, !clearLightAtLimit else { return nil }
        let darker = clear - light.stops
        return min(max(Self.clearBelow + (darker - 1) * (Self.coveredAbove - Self.clearBelow), 0), 1)
    }

    /// The clear view is learned again from the next reading (the phone was moved).
    mutating func forgetClearView() {
        clearFar = 0
        farSeen.removeAll(keepingCapacity: true)
        farSeenSince = nil
        steadyNeeded = Self.steadyFor
        unseenSince = nil
        clearLight = nil
        clearLightAtLimit = true
        lastDepth = nil
        depthTime = nil
        depthShare = 0
        tooCloseSince = nil
        basis = .none
    }
}

// MARK: - Counting

/// Counts rakahs from readings, one at a time.
///
/// A SUJOOD is the view covered for a second or more. A RAKAH is a group of sujood with less than
/// `groupGap` between them: the sitting between the two sujood is a few seconds, and the standing
/// between two rakahs is a Fatihah at least. So:
///
/// - two sujood counted: the rakah is done as the second one ends, and the number moves on;
/// - the two read as one long sujood (the sitting never cleared the view), or one was missed: the
///   rakah is done once the view has stayed clear for `groupGap`;
/// - anything more inside the same group (a sujood read as two, a ruku that darkened the view, a lean
///   over the phone on the way up) adds nothing;
/// - a short cover on its own (leaning over the phone to stand from the tashahhud) is no rakah.
struct RakahFloorCounter {
    enum Phase: Equatable {
        /// The phone is not lying face up: nothing is counted (it is in a hand).
        case notFlat
        /// Flat, with something over it: it waits for the worshipper to stand back.
        case blocked
        /// Flat and clear: counting starts in a moment.
        case settling
        /// Counting.
        case counting
    }

    /// How long a new answer must hold before it is believed.
    static let settleTime: TimeInterval = 0.3
    /// Covered at least this long is a sujood. A hand or a sleeve passing over is quicker.
    static let sujoodAtLeast: TimeInterval = 1.0
    /// Sujood closer together than this are one rakah.
    static let groupGap: TimeInterval = 10
    /// A group with a single sujood is a rakah only if the view was covered this long in all: a real
    /// sujood, or two that ran together. A lean over the phone is about a second (Belal's recordings:
    /// a sujood covers for 1.4 to 2.7 seconds, a lean for about 1.0).
    static let loneSujoodAtLeast: TimeInterval = 1.5
    /// Flat and clear for this long before counting starts.
    static let readyAfter: TimeInterval = 1.2

    let target: Int
    private(set) var phase: Phase = .notFlat
    private(set) var rakahsDone = 0
    /// Sujood seen in the rakah being prayed, 0 to 2.
    private(set) var sujoodInRakah = 0
    /// Something is over the phone now.
    private(set) var isCovered = false
    /// How covered the view last read, 0 to 1 (0 when nothing can tell).
    private(set) var coverShare = 0.0
    private(set) var cover = FloorCover()

    private var clearSince: TimeInterval?
    /// When the answer first differed from `isCovered`, until it settles or goes back.
    private var changeSince: TimeInterval?
    private var coveredSince: TimeInterval = 0
    /// The cover under way began before a correction from the buttons: it counts for nothing.
    private var coverIsVoid = false

    /// The open group: its sujood, how long they covered the view, when the last one ended, and
    /// whether its rakah has been counted already.
    private var groupSujood = 0
    private var groupCovered: TimeInterval = 0
    private var groupEnded: TimeInterval?
    private var groupCounted = false

    init(target: Int) {
        self.target = target
    }

    var isComplete: Bool { rakahsDone >= target }
    /// The rakah to show: the one being prayed, or the last one once the prayer is complete.
    var current: Int { min(rakahsDone + 1, target) }
    /// Between the second rakah and the first sujood of the third: the middle tashahhud, and the
    /// standing after it.
    var isAfterMiddleTashahhud: Bool { target > 2 && rakahsDone == 2 && sujoodInRakah == 0 && !isCovered }
    /// What the cover is being judged by.
    var basis: FloorCover.Basis { cover.basis }

    /// One reading, and whether the phone lies flat. True when the rakah or the sujood shown changed.
    @discardableResult
    mutating func add(_ reading: FloorReading, flat: Bool) -> Bool {
        let before = (rakahsDone, sujoodInRakah)
        take(reading, flat: flat)
        return before != (rakahsDone, sujoodInRakah)
    }

    private mutating func take(_ reading: FloorReading, flat: Bool) {
        let time = reading.time
        guard flat else {
            // Lifted: pause. The count stays, a sujood under way is dropped, and the clear view is
            // learned again wherever the phone is put down.
            if phase != .notFlat { cover.forgetClearView() }
            phase = .notFlat
            clearSince = nil
            changeSince = nil
            isCovered = false
            coverIsVoid = false
            coverShare = 0
            return
        }

        let share = cover.add(reading, isCovered: phase == .counting && isCovered)
        coverShare = share ?? 0

        guard phase == .counting else {
            guard share != nil else {
                // Nothing to judge by: the count does not start on a guess. A camera that is slow
                // to wake would otherwise find the worshipper still bent over the phone, counting
                // already, and take that for a sujood. What to do when no sensor ever can tell is
                // the session's to decide.
                clearSince = nil
                phase = .settling
                return
            }
            if coverShare < FloorCover.clearBelow {
                let since = clearSince ?? time
                clearSince = since
                phase = time - since >= Self.readyAfter ? .counting : .settling
            } else {
                clearSince = nil
                phase = .blocked
            }
            return
        }

        closeGroupIfOver(at: time)

        let reads = isCovered ? coverShare > FloorCover.clearBelow : coverShare >= FloorCover.coveredAbove
        guard reads != isCovered else {
            changeSince = nil
            return
        }
        let since = changeSince ?? time
        changeSince = since
        guard time - since >= Self.settleTime else { return }
        changeSince = nil
        isCovered = reads
        if reads {
            coveredSince = since
            coverIsVoid = false
        } else if !coverIsVoid {
            coverEnded(lasting: since - coveredSince, at: since)
        }
    }

    private mutating func coverEnded(lasting length: TimeInterval, at time: TimeInterval) {
        guard length >= Self.sujoodAtLeast, !isComplete else { return }
        groupSujood += 1
        groupCovered += length
        groupEnded = time
        guard !groupCounted else { return }
        if groupSujood >= 2 {
            countRakah()
        } else {
            sujoodInRakah = 1
        }
    }

    /// The view has been clear for `groupGap` since the group's last sujood: the worshipper stood up.
    private mutating func closeGroupIfOver(at time: TimeInterval) {
        guard let ended = groupEnded, !isCovered, time - ended >= Self.groupGap else { return }
        if !groupCounted && groupCovered >= Self.loneSujoodAtLeast && !isComplete {
            countRakah()
        }
        groupSujood = 0
        groupCovered = 0
        groupEnded = nil
        groupCounted = false
        sujoodInRakah = isComplete ? 2 : 0
    }

    private mutating func countRakah() {
        rakahsDone = min(rakahsDone + 1, target)
        groupCounted = true
        sujoodInRakah = isComplete ? 2 : 0
    }

    /// The minus and plus: a whole rakah either way, starting it afresh (no sujood made in it yet).
    mutating func adjust(by delta: Int) {
        rakahsDone = min(max(rakahsDone + delta, 0), target)
        groupSujood = 0
        groupCovered = 0
        groupEnded = nil
        groupCounted = false
        sujoodInRakah = isComplete ? 2 : 0
        changeSince = nil
        coverIsVoid = isCovered
    }

    #if DEBUG
    /// `-rakahCounterPreview N`: counting, with N sujood made, for screenshots on a simulator, which
    /// has no camera.
    mutating func preview(sujood: Int) {
        phase = .counting
        rakahsDone = min(sujood / 2, target)
        sujoodInRakah = isComplete ? 2 : sujood % 2
    }
    #endif
}
