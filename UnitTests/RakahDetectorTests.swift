import XCTest

/// The watch's Rakah Counter (redone 2026-12-22), fed made-up wrist samples twenty a second. The
/// detector is plain Swift compiled into this test bundle (it belongs to the Watch target, not the
/// iPhone's), so the rules run without a watch. Gravity is in the watch's axes: x along the forearm,
/// z out of the screen, so z is -1 with the screen facing straight up.
final class RakahDetectorTests: XCTestCase {
    private var detector = RakahDetector()
    private var time: TimeInterval = 100
    private var counted = 0
    /// Which end of the forearm axis the fingers are on: 1 or -1, the two wrists.
    private var hand = 1.0

    override func setUp() {
        super.setUp()
        detector = RakahDetector()
        time = 100
        counted = 0
        hand = 1
    }

    // MARK: Postures

    private typealias Pose = (x: Double, y: Double, z: Double)

    // The first five are the medians measured on thirty people (Jahan and others, IEEE Access 2023),
    // turned into Core Motion's gravity. Note sujood and sitting: the screen is tilted, not flat.

    /// Hands folded: the forearm lies across the body and the screen faces forward.
    private let folded: Pose = (0.20, 0.87, 0.15)
    /// Arm at the side after ruku: fingers straight down.
    private let hanging: Pose = (0.92, 0.31, -0.20)
    /// Hands on the knees: fingers down the shins, the screen forward and a little down.
    private let ruku: Pose = (0.87, 0.0, 0.46)
    /// Palm on the floor, elbow raised.
    private let sujood: Pose = (0.41, 0.66, -0.51)
    /// Palm on the thigh.
    private let sitting: Pose = (0.46, 0.56, -0.61)
    /// Wrist raised to read the screen.
    private let looking: Pose = (0.05, -0.5, -0.86)

    private func hold(_ pose: Pose, for seconds: TimeInterval, turning: Double = 0.1) {
        for _ in 0..<Int((seconds * 20).rounded()) {
            time += 0.05
            if detector.add(x: pose.x * hand, y: pose.y, z: pose.z, rotation: turning, at: time) { counted += 1 }
        }
    }

    /// Press Start while looking at the watch, then lower the arm.
    private func begin() {
        hold(looking, for: 2)
        hold(hanging, for: 2.5, turning: 2)
    }

    /// One rakah: standing, ruku, rising, sujood, sitting, sujood.
    private func rakah(standing: TimeInterval = 20, bow: Pose? = nil, sujoodFor: TimeInterval = 3) {
        hold(folded, for: standing)
        hold(bow ?? ruku, for: 3)
        hold(hanging, for: 2, turning: 1.5)
        hold(sujood, for: sujoodFor)
        hold(sitting, for: 2)
        hold(sujood, for: sujoodFor)
    }

    // MARK: Getting going

    func testLoweringTheArmIsTheStart() {
        hold(looking, for: 3)
        XCTAssertFalse(detector.hasStood)
        XCTAssertEqual(detector.posture, .down)
        hold(hanging, for: 2.5, turning: 2)
        XCTAssertTrue(detector.hasStood)
        XCTAssertEqual(detector.posture, .up)
        XCTAssertEqual(detector.rakahs, 0)
        XCTAssertEqual(detector.current, 1)
    }

    func testLookingAtTheWatchForLongBeforeStandingCountsNothing() {
        hold(looking, for: 30)
        XCTAssertEqual(detector.rakahs, 0)
    }

    // MARK: A rakah

    func testARakahCountsEarlyInItsFirstSujoodAfterARuku() {
        begin()
        hold(folded, for: 20)
        hold(ruku, for: 3)
        XCTAssertTrue(detector.sawRuku)
        hold(hanging, for: 2, turning: 1.5)
        hold(sujood, for: 1.5)
        XCTAssertEqual(detector.rakahs, 0)
        hold(sujood, for: 1.5)
        XCTAssertEqual(detector.rakahs, 1)
        XCTAssertEqual(detector.current, 1)
        hold(sitting, for: 2)
        hold(sujood, for: 3)
        XCTAssertEqual(detector.rakahs, 1)
        hold(folded, for: 2)
        XCTAssertEqual(detector.current, 2)
    }

    func testARakahWhoseRukuIsNotRecognisedStillCounts() {
        begin()
        // A bow the angles do not catch: the arm reads as hanging straight down.
        rakah(bow: hanging)
        XCTAssertFalse(detector.sawRuku)
        XCTAssertEqual(detector.rakahs, 1)
    }

    func testAMovingBowIsNotARuku() {
        begin()
        hold(folded, for: 20)
        hold(ruku, for: 3, turning: 2)
        XCTAssertFalse(detector.sawRuku)
    }

    func testFourRakahsWithBothSittings() {
        begin()
        rakah()
        rakah()
        hold(sitting, for: 25)
        rakah()
        rakah()
        hold(sitting, for: 40)
        XCTAssertEqual(detector.rakahs, 4)
        XCTAssertEqual(counted, 4)
    }

    func testAFastPrayerAndASlowOne() {
        begin()
        for _ in 0..<4 { rakah(standing: 10, sujoodFor: 1.8) }
        XCTAssertEqual(detector.rakahs, 4)

        detector = RakahDetector()
        begin()
        for _ in 0..<4 { rakah(standing: 120, sujoodFor: 15) }
        XCTAssertEqual(detector.rakahs, 4)
    }

    func testAWristThatBarelyTurnsUpInSujood() {
        begin()
        // Nearer the standing numbers than the median wrist: still one rakah each.
        let shallow: Pose = (0.45, 0.76, -0.44)
        for _ in 0..<2 {
            hold(folded, for: 20)
            hold(ruku, for: 3)
            hold(hanging, for: 2, turning: 1.5)
            hold(shallow, for: 3)
            hold(sitting, for: 2)
            hold(shallow, for: 3)
        }
        XCTAssertEqual(detector.rakahs, 2)
    }

    func testAnArmHangingWithTheScreenTurnedUpIsStillStanding() {
        begin()
        rakah()
        // Arms at the sides for the whole standing, the watch rolled outward.
        let rolled: Pose = (0.92, 0.0, -0.39)
        hold(rolled, for: 20)
        XCTAssertEqual(detector.posture, .up)
        XCTAssertEqual(detector.rakahs, 1)
    }

    func testTheOtherWrist() {
        hand = -1
        begin()
        for _ in 0..<3 { rakah() }
        XCTAssertEqual(detector.rakahs, 3)
        // By now it has learned which end the fingers are on: an arm raised, fingers up, is no bow.
        hold(folded, for: 10)
        hand = 1
        hold(ruku, for: 3)
        hand = -1
        XCTAssertFalse(detector.sawRuku)
    }

    // MARK: What must not count

    func testALookAtTheWatchWhileStandingCountsNothingAndKeepsTheNumber() {
        begin()
        rakah()
        hold(folded, for: 10)
        XCTAssertEqual(detector.current, 2)
        hold(looking, for: 3)
        XCTAssertEqual(detector.rakahs, 1)
        XCTAssertEqual(detector.current, 2)
        hold(folded, for: 10)
        hold(ruku, for: 3)
        hold(hanging, for: 2, turning: 1.5)
        hold(sujood, for: 3)
        XCTAssertEqual(detector.rakahs, 2)
    }

    func testASajdahOfRecitationCountsNothing() {
        begin()
        hold(folded, for: 20)
        hold(sujood, for: 4)
        hold(folded, for: 15)
        XCTAssertEqual(detector.rakahs, 0)
        hold(ruku, for: 3)
        hold(hanging, for: 2, turning: 1.5)
        hold(sujood, for: 3)
        XCTAssertEqual(detector.rakahs, 1)
    }

    func testSujoodAsSahwCountsNothing() {
        begin()
        rakah()
        rakah()
        hold(sitting, for: 30)
        hold(sujood, for: 3)
        hold(sitting, for: 2)
        hold(sujood, for: 3)
        hold(sitting, for: 10)
        XCTAssertEqual(detector.rakahs, 2)
    }

    func testAHandLiftedInTheSittingCountsNothing() {
        begin()
        rakah()
        hold(sitting, for: 5)
        // The hand leaves the thigh for a few seconds and comes back.
        hold(folded, for: 4)
        hold(sitting, for: 20)
        XCTAssertEqual(detector.rakahs, 1)
    }

    // MARK: The app paused, and the buttons

    func testAPauseIsRememberedAndNothingHalfSeenIsBelieved() {
        begin()
        hold(folded, for: 5)
        // The screen went up for half a second, then the app was paused for a minute.
        hold(looking, for: 0.5)
        time += 60
        hold(folded, for: 1)
        XCTAssertEqual(detector.posture, .up)
        XCTAssertEqual(detector.unseen, 60, accuracy: 0.1)
        XCTAssertEqual(detector.rakahs, 0)
    }

    func testNoPauseIsCountedBeforeThePrayerBegins() {
        hold(looking, for: 1)
        time += 30
        hold(looking, for: 1)
        XCTAssertEqual(detector.unseen, 0)
    }

    func testMinusAndPlus() {
        begin()
        rakah()
        detector.adjust(by: 1)
        XCTAssertEqual(detector.rakahs, 2)
        detector.adjust(by: -5)
        XCTAssertEqual(detector.rakahs, 0)
    }

    /// The screen shows the rakah being prayed. With nothing counted that is the first, and it was still
    /// the first after one plus, so the tap changed nothing to look at (2026-12-25).
    func testTheFirstPlusShows() {
        XCTAssertEqual(detector.current, 1)
        detector.adjust(by: 1)
        XCTAssertEqual(detector.rakahs, 1)
        XCTAssertEqual(detector.current, 2)
        detector.adjust(by: 1)
        XCTAssertEqual(detector.current, 3)
        detector.adjust(by: -2)
        XCTAssertEqual(detector.rakahs, 0)
        XCTAssertEqual(detector.current, 1)
    }

    // MARK: The review of 2026-12-22

    func testTimeNotSeenIsNotTimeHeldDown() {
        begin()
        hold(folded, for: 20)
        // A look at the watch, and the app is paused for a minute.
        hold(looking, for: 1)
        time += 60
        hold(looking, for: 1)
        hold(folded, for: 5)
        XCTAssertEqual(detector.rakahs, 0)
    }

    func testASujoodStillCountsAfterAPause() {
        begin()
        hold(folded, for: 20)
        hold(sujood, for: 1)
        time += 30
        // Still down when the app runs again: it counts once that has been seen for long enough.
        hold(sitting, for: 4)
        XCTAssertEqual(detector.rakahs, 0)
        hold(sujood, for: 2)
        XCTAssertEqual(detector.rakahs, 1)
    }

    func testAReadingThatIsNotANumberIsLeftOut() {
        begin()
        hold(folded, for: 5)
        time += 0.05
        detector.add(x: .nan, y: .nan, z: .nan, rotation: 0.1, at: time)
        time += 0.05
        detector.add(x: 0.2, y: 0.87, z: 0.15, rotation: .infinity, at: time)
        rakah(standing: 15)
        XCTAssertEqual(detector.rakahs, 1)
    }
}
