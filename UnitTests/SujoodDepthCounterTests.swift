import XCTest
@testable import iPhone

/// The phone's Rakah Counter (2026-12-01), fed made-up depth readings at 10 a second: the simulator
/// has no TrueDepth camera, so these are the only runs the counting rules get off a device.
final class SujoodDepthCounterTests: XCTestCase {
    private var counter = SujoodDepthCounter(target: 4)
    private var time: TimeInterval = 0

    override func setUp() {
        super.setUp()
        counter = SujoodDepthCounter(target: 4)
        time = 0
    }

    /// `seconds` of one reading, ten frames a second.
    private func feed(_ near: Double, for seconds: TimeInterval, flat: Bool = true) {
        for _ in 0..<Int((seconds * 10).rounded()) {
            time += 0.1
            _ = counter.add(near: near, flat: flat, at: time)
        }
    }

    /// Lay the phone down and stand clear until it counts.
    private func settle() {
        feed(0.02, for: 2)
        XCTAssertEqual(counter.phase, .counting)
    }

    /// Standing, then a sujood of `held` seconds, then up again.
    private func sujood(held: TimeInterval = 2) {
        feed(0.05, for: 1)
        feed(0.8, for: held)
        feed(0.05, for: 1)
    }

    func testWaitsForTheFloorAndAClearView() {
        feed(0.02, for: 3, flat: false)
        XCTAssertEqual(counter.phase, .notFlat)
        feed(0.7, for: 1)
        XCTAssertEqual(counter.phase, .blocked)
        feed(0.02, for: 0.5)
        XCTAssertEqual(counter.phase, .settling)
        feed(0.02, for: 1.5)
        XCTAssertEqual(counter.phase, .counting)
    }

    func testNothingCountsBeforeItIsReady() {
        feed(0.8, for: 3)
        XCTAssertEqual(counter.sujood, 0)
    }

    func testTwoSujoodMakeARakah() {
        settle()
        sujood()
        XCTAssertEqual(counter.sujood, 1)
        XCTAssertEqual(counter.current, 1)
        XCTAssertEqual(counter.sujoodInRakah, 1)
        sujood()
        XCTAssertEqual(counter.rakahsDone, 1)
        XCTAssertEqual(counter.current, 2)
        XCTAssertEqual(counter.sujoodInRakah, 0)
    }

    func testALeanOverThePhoneIsNotASujood() {
        settle()
        // Rising from the tashahhud: over the phone for half a second.
        sujood(held: 0.5)
        XCTAssertEqual(counter.sujood, 0)
    }

    func testRukuAndSittingAreNotSujood() {
        settle()
        // Part of the view near, under the line a sujood starts at.
        feed(0.3, for: 4)
        XCTAssertEqual(counter.sujood, 0)
        XCTAssertFalse(counter.isDown)
    }

    func testAFlickerInsideASujoodDoesNotSplitIt() {
        settle()
        feed(0.8, for: 1)
        feed(0.1, for: 0.1)
        feed(0.8, for: 1)
        feed(0.05, for: 1)
        XCTAssertEqual(counter.sujood, 1)
    }

    func testTheMiddleTashahhudAndTheLastRakah() {
        settle()
        for _ in 0..<4 { sujood() }
        XCTAssertEqual(counter.current, 3)
        XCTAssertTrue(counter.isAfterMiddleTashahhud)
        feed(0.8, for: 2)
        XCTAssertFalse(counter.isAfterMiddleTashahhud)
        feed(0.05, for: 1)
        XCTAssertEqual(counter.current, 3)
        sujood()
        XCTAssertEqual(counter.current, 4)
        sujood()
        sujood()
        XCTAssertTrue(counter.isComplete)
        XCTAssertEqual(counter.current, 4)
        XCTAssertEqual(counter.rakahsDone, 4)
    }

    func testSujoodAsSahwAddsNoRakah() {
        settle()
        for _ in 0..<10 { sujood() }
        XCTAssertEqual(counter.rakahsDone, 4)
        XCTAssertEqual(counter.current, 4)
        XCTAssertEqual(counter.sujoodInRakah, 2)
    }

    func testLiftingThePhonePausesAndKeepsTheCount() {
        settle()
        sujood()
        sujood()
        feed(0.8, for: 3, flat: false)
        XCTAssertEqual(counter.phase, .notFlat)
        XCTAssertEqual(counter.rakahsDone, 1)
        settle()
        XCTAssertEqual(counter.rakahsDone, 1)
    }

    func testMinusAndPlusMoveWholeRakahs() {
        settle()
        sujood()
        counter.adjust(by: 1)
        XCTAssertEqual(counter.rakahsDone, 1)
        XCTAssertEqual(counter.sujoodInRakah, 0)
        counter.adjust(by: -5)
        XCTAssertEqual(counter.sujood, 0)
        counter.adjust(by: 9)
        XCTAssertEqual(counter.rakahsDone, 4)
    }

    func testAMaghribSitsAfterItsSecondAndEndsAfterItsThird() {
        counter = SujoodDepthCounter(target: 3)
        settle()
        for _ in 0..<4 { sujood() }
        XCTAssertTrue(counter.isAfterMiddleTashahhud)
        XCTAssertEqual(counter.current, 3)
        sujood()
        sujood()
        XCTAssertTrue(counter.isComplete)
    }

    func testAFajrHasNoMiddleTashahhud() {
        counter = SujoodDepthCounter(target: 2)
        settle()
        for _ in 0..<2 { sujood() }
        XCTAssertFalse(counter.isAfterMiddleTashahhud)
        for _ in 0..<2 { sujood() }
        XCTAssertTrue(counter.isComplete)
        XCTAssertFalse(counter.isAfterMiddleTashahhud)
    }
}
