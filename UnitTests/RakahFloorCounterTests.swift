import XCTest
@testable import iPhone

/// The phone's Rakah Counter (redone 2026-12-22), fed made-up readings ten a second: a simulator has
/// no camera, so these are the only runs the counting rules get off a device. The scenes are a room
/// (a ceiling the depth camera can measure), the open air (it cannot), and light alone (no depth).
final class RakahFloorCounterTests: XCTestCase {
    private var counter = RakahFloorCounter(target: 4)
    private var time: TimeInterval = 0

    override func setUp() {
        super.setUp()
        counter = RakahFloorCounter(target: 4)
        time = 0
    }

    // MARK: Scenes

    private typealias Depth = FloorReading.Depth

    /// Indoors: standing, bowing (the head a metre up reads as far) and sitting leave the ceiling in
    /// view; a sujood hides it, measured or not.
    private let roomClear = Depth(near: 0.02, far: 0.9, nearMetres: 0.4)
    private let roomSitting = Depth(near: 0.1, far: 0.75, nearMetres: 0.45)
    private let roomSujood = Depth(near: 0.85, far: 0.05, nearMetres: 0.28)
    /// Loose clothes on the lens: nothing can be measured at all.
    private let roomTooClose = Depth(near: 0.03, far: 0.02, nearMetres: 0.2)

    /// Outdoors: the clear view is all unmeasured.
    private let airClear = Depth(near: 0, far: 0.05, nearMetres: 0)
    private let airSujood = Depth(near: 0.85, far: 0, nearMetres: 0.3)

    private func feed(_ depth: Depth?, light: Double? = nil, atLimit: Bool = false,
                      for seconds: TimeInterval, flat: Bool = true) {
        for _ in 0..<Int((seconds * 10).rounded()) {
            time += 0.1
            let reading = FloorReading(time: time, depth: depth,
                                       light: light.map { FloorReading.Light(stops: $0, isAtLimit: atLimit) })
            counter.add(reading, flat: flat)
        }
    }

    /// Lay the phone down and stand clear until it counts.
    private func settle(_ clear: Depth? = nil) {
        feed(clear ?? roomClear, for: 2)
        XCTAssertEqual(counter.phase, .counting)
    }

    /// One rakah in a room: standing and ruku, sujood, sitting, sujood.
    private func rakah(standing: TimeInterval = 15, sujood: TimeInterval = 3, sitting: TimeInterval = 2) {
        feed(roomClear, for: standing)
        feed(roomSujood, for: sujood)
        feed(roomSitting, for: sitting)
        feed(roomSujood, for: sujood)
        feed(roomSitting, for: 1)
    }

    // MARK: Getting ready

    func testWaitsForTheFloorAndAClearView() {
        feed(roomClear, for: 3, flat: false)
        XCTAssertEqual(counter.phase, .notFlat)
        feed(roomSujood, for: 1)
        XCTAssertEqual(counter.phase, .blocked)
        feed(roomClear, for: 0.5)
        XCTAssertEqual(counter.phase, .settling)
        feed(roomClear, for: 1.5)
        XCTAssertEqual(counter.phase, .counting)
        // The ceiling is believed once it has held (FloorCover.steadyFor).
        XCTAssertEqual(counter.basis, .near)
        feed(roomClear, for: 7)
        XCTAssertEqual(counter.basis, .view)
    }

    func testNothingCountsBeforeItIsReady() {
        feed(roomSujood, for: 5)
        feed(roomClear, for: 0.5)
        XCTAssertEqual(counter.rakahsDone, 0)
        XCTAssertEqual(counter.sujoodInRakah, 0)
    }

    // MARK: A rakah

    func testTwoSujoodMakeARakahAsTheSecondEnds() {
        settle()
        feed(roomClear, for: 15)
        feed(roomSujood, for: 3)
        XCTAssertTrue(counter.isCovered)
        feed(roomSitting, for: 2)
        XCTAssertFalse(counter.isCovered)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        XCTAssertEqual(counter.current, 1)
        feed(roomSujood, for: 3)
        feed(roomClear, for: 1)
        XCTAssertEqual(counter.rakahsDone, 1)
        XCTAssertEqual(counter.current, 2)
        XCTAssertEqual(counter.sujoodInRakah, 0)
    }

    func testASujoodTooCloseToMeasureStillCounts() {
        settle()
        feed(roomClear, for: 15)
        // The chest comes down through the measured range and on to the lens.
        feed(roomSujood, for: 0.3)
        feed(roomTooClose, for: 3)
        feed(roomSujood, for: 0.3)
        feed(roomSitting, for: 2)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        feed(roomTooClose, for: 3)
        feed(roomClear, for: 1)
        XCTAssertEqual(counter.rakahsDone, 1)
    }

    func testTheCameraGoingQuietInASujoodIsStillASujood() {
        settle()
        feed(roomClear, for: 15)
        // With something on the lens the camera can stop sending frames altogether.
        feed(roomSujood, for: 0.3)
        feed(nil, for: 3)
        feed(roomSujood, for: 0.3)
        feed(roomSitting, for: 2)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        XCTAssertEqual(counter.basis, .view)
    }

    func testAQuietCameraIsNotBelievedForever() {
        settle()
        feed(roomSujood, for: 0.5)
        feed(nil, for: 7)
        XCTAssertTrue(counter.isCovered)
        feed(nil, for: 2)
        XCTAssertFalse(counter.isCovered)
        XCTAssertEqual(counter.basis, .none)
    }

    func testWhenDepthStopsWhileClearTheLightTakesOver() {
        feed(roomClear, light: -3, for: 9)
        XCTAssertEqual(counter.basis, .view)
        feed(nil, light: -3, for: 3)
        XCTAssertEqual(counter.basis, .light)
        XCTAssertFalse(counter.isCovered)
        feed(nil, light: -8, for: 3)
        XCTAssertTrue(counter.isCovered)
        feed(nil, light: -3, for: 1)
        XCTAssertEqual(counter.sujoodInRakah, 1)
    }

    func testAFlickerInsideASujoodDoesNotSplitIt() {
        settle()
        feed(roomSujood, for: 1.5)
        feed(roomClear, for: 0.1)
        feed(roomSujood, for: 1.5)
        feed(roomClear, for: 1)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        XCTAssertEqual(counter.rakahsDone, 0)
    }

    func testAHandPassingOverIsNothing() {
        settle()
        feed(roomSujood, for: 0.6)
        feed(roomClear, for: 12)
        XCTAssertEqual(counter.sujoodInRakah, 0)
        XCTAssertEqual(counter.rakahsDone, 0)
    }

    // MARK: Groups: what a miss or an extra costs

    func testTwoSujoodReadAsOneAreStillOneRakah() {
        settle()
        feed(roomClear, for: 15)
        // The sitting never cleared the view: one cover, eight seconds long.
        feed(roomSujood, for: 8)
        feed(roomClear, for: 9)
        XCTAssertEqual(counter.rakahsDone, 0)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        // Standing for the next rakah: the group is over, and it was a rakah.
        feed(roomClear, for: 2)
        XCTAssertEqual(counter.rakahsDone, 1)
        XCTAssertEqual(counter.sujoodInRakah, 0)
    }

    func testAMissedSujoodIsStillOneRakah() {
        settle()
        feed(roomClear, for: 15)
        feed(roomSujood, for: 3)
        feed(roomClear, for: 20)
        XCTAssertEqual(counter.rakahsDone, 1)
        rakah()
        XCTAssertEqual(counter.rakahsDone, 2)
    }

    func testASujoodReadAsTwoDoesNotStartTheNextRakah() {
        settle()
        feed(roomClear, for: 15)
        // The first sujood breaks in the middle and reads as two.
        feed(roomSujood, for: 1.5)
        feed(roomClear, for: 0.6)
        feed(roomSujood, for: 1.5)
        feed(roomSitting, for: 2)
        XCTAssertEqual(counter.rakahsDone, 1)
        // The real second sujood belongs to the same rakah.
        feed(roomSujood, for: 3)
        feed(roomSitting, for: 1)
        XCTAssertEqual(counter.rakahsDone, 1)
        XCTAssertEqual(counter.sujoodInRakah, 0)
        rakah()
        XCTAssertEqual(counter.rakahsDone, 2)
    }

    func testALeanOverThePhoneOnItsOwnIsNoRakah() {
        settle()
        rakah()
        rakah()
        // The tashahhud, then leaning over the phone to stand.
        feed(roomSitting, for: 20)
        feed(roomSujood, for: 1.3)
        XCTAssertEqual(counter.rakahsDone, 2)
        feed(roomClear, for: 0.5)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        feed(roomClear, for: 11)
        XCTAssertEqual(counter.rakahsDone, 2)
        XCTAssertEqual(counter.sujoodInRakah, 0)
        rakah(standing: 6)
        XCTAssertEqual(counter.rakahsDone, 3)
    }

    // MARK: A whole prayer

    func testFourRakahsThenSujoodAsSahwAddsNothing() {
        settle()
        rakah()
        rakah()
        XCTAssertEqual(counter.current, 3)
        XCTAssertTrue(counter.isAfterMiddleTashahhud)
        feed(roomSitting, for: 20)
        rakah()
        XCTAssertFalse(counter.isAfterMiddleTashahhud)
        XCTAssertEqual(counter.current, 4)
        rakah()
        XCTAssertTrue(counter.isComplete)
        XCTAssertEqual(counter.current, 4)
        XCTAssertEqual(counter.sujoodInRakah, 2)
        feed(roomSitting, for: 30)
        feed(roomSujood, for: 3)
        feed(roomSitting, for: 2)
        feed(roomSujood, for: 3)
        feed(roomSitting, for: 15)
        XCTAssertEqual(counter.rakahsDone, 4)
        XCTAssertEqual(counter.sujoodInRakah, 2)
    }

    func testAFastPrayerAndASlowOne() {
        settle()
        for _ in 0..<4 { rakah(standing: 12, sujood: 1.6, sitting: 1) }
        XCTAssertEqual(counter.rakahsDone, 4)

        counter = RakahFloorCounter(target: 4)
        settle()
        for _ in 0..<4 { rakah(standing: 90, sujood: 12, sitting: 7) }
        XCTAssertEqual(counter.rakahsDone, 4)
    }

    func testAMaghribSitsAfterItsSecondAndEndsAfterItsThird() {
        counter = RakahFloorCounter(target: 3)
        settle()
        rakah()
        rakah()
        XCTAssertTrue(counter.isAfterMiddleTashahhud)
        XCTAssertEqual(counter.current, 3)
        rakah()
        XCTAssertTrue(counter.isComplete)
    }

    func testAFajrHasNoMiddleTashahhud() {
        counter = RakahFloorCounter(target: 2)
        settle()
        rakah()
        XCTAssertFalse(counter.isAfterMiddleTashahhud)
        rakah()
        XCTAssertTrue(counter.isComplete)
        XCTAssertFalse(counter.isAfterMiddleTashahhud)
    }

    // MARK: The phone moved, and the buttons

    func testLiftingThePhonePausesAndKeepsTheCount() {
        settle()
        rakah()
        feed(roomSujood, for: 3, flat: false)
        XCTAssertEqual(counter.phase, .notFlat)
        XCTAssertFalse(counter.isCovered)
        XCTAssertEqual(counter.rakahsDone, 1)
        settle()
        XCTAssertEqual(counter.rakahsDone, 1)
        rakah()
        XCTAssertEqual(counter.rakahsDone, 2)
    }

    func testMinusAndPlusMoveWholeRakahs() {
        settle()
        feed(roomSujood, for: 3)
        feed(roomSitting, for: 1)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        counter.adjust(by: 1)
        XCTAssertEqual(counter.rakahsDone, 1)
        XCTAssertEqual(counter.sujoodInRakah, 0)
        counter.adjust(by: -5)
        XCTAssertEqual(counter.rakahsDone, 0)
        counter.adjust(by: 9)
        XCTAssertEqual(counter.rakahsDone, 4)
        XCTAssertTrue(counter.isComplete)
    }

    func testACorrectionDuringASujoodDropsThatSujood() {
        settle()
        feed(roomSujood, for: 2)
        counter.adjust(by: 1)
        feed(roomSujood, for: 2)
        feed(roomSitting, for: 1)
        XCTAssertEqual(counter.rakahsDone, 1)
        XCTAssertEqual(counter.sujoodInRakah, 0)
    }

    // MARK: No far view to judge by

    func testOutdoorsItCountsWhatIsMeasuredNear() {
        settle(airClear)
        XCTAssertEqual(counter.basis, .near)
        for _ in 0..<2 {
            feed(airClear, for: 15)
            feed(airSujood, for: 3)
            feed(airClear, for: 2)
            feed(airSujood, for: 3)
            feed(airClear, for: 1)
        }
        XCTAssertEqual(counter.rakahsDone, 2)
    }

    func testOutdoorsABodyThatCameTooCloseIsRemembered() {
        settle(airClear)
        feed(airClear, for: 15)
        // Down to the edge of what can be measured, then nothing, then up through it again.
        feed(Depth(near: 0.9, far: 0, nearMetres: 0.2), for: 0.3)
        feed(Depth(near: 0.02, far: 0, nearMetres: 0.2), for: 2.5)
        XCTAssertTrue(counter.isCovered)
        feed(Depth(near: 0.8, far: 0, nearMetres: 0.35), for: 0.3)
        feed(airClear, for: 1)
        XCTAssertFalse(counter.isCovered)
        XCTAssertEqual(counter.sujoodInRakah, 1)
    }

    func testOutdoorsBlackClothIsSeenByItsShadow() {
        feed(airClear, light: -1, for: 2)
        XCTAssertEqual(counter.phase, .counting)
        feed(airClear, light: -1, for: 15)
        // Black cloth cannot be measured at any distance: the whole view goes blank, and dark.
        feed(Depth(near: 0, far: 0, nearMetres: 0), light: -6, for: 3)
        XCTAssertTrue(counter.isCovered)
        feed(airClear, light: -1, for: 2)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        // The open sky is blank too, and bright: nothing.
        feed(Depth(near: 0, far: 0, nearMetres: 0), light: -1, for: 3)
        XCTAssertFalse(counter.isCovered)
    }

    func testOutdoorsAnEmptyViewIsNotRememberedForever() {
        settle(airClear)
        feed(Depth(near: 0.9, far: 0, nearMetres: 0.2), for: 0.3)
        feed(airClear, for: 9)
        XCTAssertFalse(counter.isCovered)
    }

    // MARK: Light alone

    func testByLightASujoodIsTwoStopsDarker() {
        feed(nil, light: -3, for: 2)
        XCTAssertEqual(counter.phase, .counting)
        XCTAssertEqual(counter.basis, .light)
        for _ in 0..<2 {
            feed(nil, light: -3, for: 15)
            feed(nil, light: -8, for: 3)
            feed(nil, light: -3.4, for: 2)
            feed(nil, light: -8, for: 3)
            feed(nil, light: -3, for: 1)
        }
        XCTAssertEqual(counter.rakahsDone, 2)
    }

    func testByLightAShadowInRukuIsNoSujoodAndADeepOneIsTheSameRakah() {
        feed(nil, light: -3, for: 2)
        feed(nil, light: -3, for: 15)
        // A stop and a half darker: under the line.
        feed(nil, light: -4.5, for: 4)
        XCTAssertFalse(counter.isCovered)
        feed(nil, light: -3, for: 15)
        // Bowing right under the lamp: as dark as a sujood, three seconds before the real ones.
        feed(nil, light: -7, for: 3)
        feed(nil, light: -3, for: 2)
        feed(nil, light: -8, for: 3)
        feed(nil, light: -3.3, for: 2)
        feed(nil, light: -8, for: 3)
        feed(nil, light: -3, for: 12)
        XCTAssertEqual(counter.rakahsDone, 1)
    }

    func testByLightTheRoomGrowingBrighterIsFollowed() {
        feed(nil, light: -6, for: 2)
        // Counting began while still bent over the phone; standing back shows the room.
        feed(nil, light: -3, for: 5)
        XCTAssertFalse(counter.isCovered)
        feed(nil, light: -8, for: 3)
        XCTAssertTrue(counter.isCovered)
    }

    func testInTheDarkLightCannotTell() {
        feed(nil, light: -11, atLimit: true, for: 3)
        XCTAssertEqual(counter.basis, .none)
        feed(nil, light: -11.5, atLimit: true, for: 5)
        XCTAssertFalse(counter.isCovered)
        XCTAssertEqual(counter.sujoodInRakah, 0)
    }

    func testWithNothingToReadItCannotTell() {
        feed(nil, for: 3)
        XCTAssertEqual(counter.basis, .none)
        XCTAssertEqual(counter.rakahsDone, 0)
    }

    // MARK: What the clear view is learned from (the review of 2026-12-22)

    /// Bowing over the phone where no ceiling can be measured: the back is a metre up, measured as
    /// far, and fills the view. It is the one thing in a prayer that looks like a ceiling.
    private let airBow = Depth(near: 0, far: 0.7, nearMetres: 0)

    func testTheClearViewIsLearnedFromAViewThatHolds() {
        settle()
        XCTAssertEqual(counter.basis, .near)
        feed(roomClear, for: 8)
        XCTAssertEqual(counter.basis, .view)
    }

    func testOutdoorsABowOverThePhoneIsNotTheClearView() {
        settle(airClear)
        feed(airClear, for: 15)
        feed(airBow, for: 4)
        // Standing up from it: the view is as empty as it was before, and that is no cover.
        feed(airClear, for: 2)
        XCTAssertFalse(counter.isCovered)
        XCTAssertEqual(counter.basis, .near)
        feed(airSujood, for: 3)
        feed(airClear, for: 2)
        feed(airSujood, for: 3)
        feed(airClear, for: 1)
        XCTAssertEqual(counter.rakahsDone, 1)
    }

    func testOutdoorsALongBowIsSeenThroughByTheLight() {
        feed(airClear, light: -1, for: 22)
        // Bowed for twelve seconds: long enough to be taken for the clear view.
        feed(airBow, light: -2.5, for: 12)
        XCTAssertEqual(counter.basis, .view)
        // Standing again: the far view is gone, nothing is near, and it is as bright as before.
        feed(airClear, light: -1, for: 2)
        XCTAssertFalse(counter.isCovered)
        feed(airSujood, light: -6, for: 3)
        XCTAssertTrue(counter.isCovered)
        feed(airClear, light: -1, for: 2)
        XCTAssertFalse(counter.isCovered)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        feed(airSujood, light: -6, for: 3)
        feed(airClear, light: -1, for: 1)
        XCTAssertEqual(counter.rakahsDone, 1)
        // The mistaken view is dropped once the real one has held.
        feed(airClear, light: -1, for: 9)
        XCTAssertEqual(counter.basis, .near)
    }

    func testOutdoorsInTheDarkALongBowCostsADelayNotThePrayer() {
        settle(airClear)
        // No light to ask: the first long bow is believed, and its rakah is counted late.
        feed(airClear, for: 40)
        feed(airBow, for: 10)
        feed(airClear, for: 2)
        feed(airSujood, for: 3)
        feed(airClear, for: 2)
        feed(airSujood, for: 3)
        feed(airClear, for: 40)
        XCTAssertEqual(counter.rakahsDone, 1)
        // It has learned to ask for more: the second bow is not taken for the clear view.
        feed(airBow, for: 10)
        feed(airClear, for: 2)
        XCTAssertFalse(counter.isCovered)
        feed(airSujood, for: 3)
        feed(airClear, for: 2)
        feed(airSujood, for: 3)
        feed(airClear, for: 1)
        XCTAssertEqual(counter.rakahsDone, 2)
    }

    func testInARoomASittingThatHidesHalfTheCeilingIsNoSujood() {
        feed(roomClear, light: -3, for: 17)
        XCTAssertEqual(counter.basis, .view)
        feed(roomSujood, light: -7, for: 3)
        // Sitting back with a knee and a sleeve in the view: half the ceiling gone, nothing close,
        // and as bright as standing.
        feed(Depth(near: 0.1, far: 0.4, nearMetres: 0.45), light: -3.2, for: 2)
        XCTAssertFalse(counter.isCovered)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        feed(roomSujood, light: -7, for: 3)
        feed(roomClear, light: -3, for: 1)
        XCTAssertEqual(counter.rakahsDone, 1)
    }

    func testInARoomALongSujoodOnTheLensIsBelievedByItsShadow() {
        feed(roomClear, light: -3, for: 17)
        feed(roomSujood, light: -6, for: 0.3)
        feed(roomTooClose, light: -9, for: 25)
        XCTAssertTrue(counter.isCovered)
        feed(roomSitting, light: -3, for: 2)
        XCTAssertEqual(counter.sujoodInRakah, 1)
    }

    func testInARoomWithNoLightAHiddenViewIsBelievedForTwentySeconds() {
        settle()
        feed(roomClear, for: 15)
        feed(roomSujood, for: 0.3)
        feed(roomTooClose, for: 15)
        XCTAssertTrue(counter.isCovered)
        feed(roomTooClose, for: 7)
        XCTAssertFalse(counter.isCovered)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        // Standing again shows the ceiling, and it is learned again.
        feed(roomClear, for: 17)
        XCTAssertEqual(counter.basis, .view)
        XCTAssertFalse(counter.isCovered)
    }

    // MARK: Nothing to judge by

    func testWithNothingToJudgeByTheCountDoesNotStart() {
        feed(nil, for: 3)
        XCTAssertEqual(counter.phase, .settling)
        // The camera wakes with the worshipper still bent over the phone.
        feed(roomSujood, for: 1.4)
        XCTAssertEqual(counter.phase, .blocked)
        feed(roomClear, for: 12)
        XCTAssertEqual(counter.phase, .counting)
        XCTAssertEqual(counter.rakahsDone, 0)
        XCTAssertEqual(counter.sujoodInRakah, 0)
    }

    func testInTheDarkWithNoDepthTheCountDoesNotStart() {
        feed(nil, light: -11, atLimit: true, for: 3)
        XCTAssertEqual(counter.phase, .settling)
    }
}
