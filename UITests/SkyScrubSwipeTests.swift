import XCTest

/// On the Adhan tab's sky card a swipe up or down scrolls the tab, and only a sideways drag moves the
/// sun through the day.
///
/// Abu, 2026-12-12: "when I scroll up and down on the prayer countdown it counts it as left and right
/// and won't let me go up and down". The card's drag used to take every touch that began on it. It now
/// judges the first few points of travel (`SkyScrubDirection`): within 35 degrees of level it scrubs,
/// steeper it gives the touch up to the list.
///
/// The decision itself is unit tested (`SkyScrubDirectionTests`). What only a real swipe can show is
/// the hand-off: that the list actually scrolls once the card's recogniser fails, and that a sideways
/// drag still reaches the card through the list. That lives between SwiftUI and UIKit and can change
/// with an iOS release, so these swipe.
///
/// A scrub leaves nothing behind when the finger lifts (the sun goes back to now), so the card counts
/// the scrubs it began on an invisible element (`-skyScrubProbe`).
final class SkyScrubSwipeTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad {
            throw XCTSkip("a phone's thumb scroll; the iPad's tab may not have anything to scroll to")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    /// Straight up, straight down, and a thumb's slanted scroll (60 degrees off level), all starting
    /// on the countdown: each moves the tab and none moves the sun.
    func testUpAndDownOnTheCountdownScrollsTheTab() {
        let app = launch()
        let arc = dayPreview(app)
        let rest = arc.frame.minY

        drag(arc, dx: 0, dy: -120)
        let lifted = arc.frame.minY
        XCTAssertLessThan(lifted, rest - 60, "a swipe up on the countdown did not scroll the tab (card at \(lifted), was \(rest))")

        drag(arc, dx: 0, dy: 160)
        let back = arc.frame.minY
        XCTAssertGreaterThan(back, lifted + 60, "a swipe down on the countdown did not scroll the tab back (card at \(back), was \(lifted))")

        // About 60 degrees from level, the slant of a one-handed scroll.
        drag(arc, dx: 60, dy: -104)
        let slanted = arc.frame.minY
        XCTAssertLessThan(slanted, back - 40, "a slanted swipe up did not scroll the tab (card at \(slanted), was \(back))")

        XCTAssertEqual(scrubs(app), 0, "a swipe up or down moved the sun")
    }

    /// Level, and 20 degrees off level: the sun moves and the tab stays where it is.
    func testSidewaysOnTheCountdownMovesTheSun() {
        let app = launch()
        let arc = dayPreview(app)
        let rest = arc.frame.minY

        drag(arc, dx: 180, dy: 0, fromX: 0.25)
        XCTAssertEqual(scrubs(app), 1, "a level drag across the card did not move the sun")
        XCTAssertEqual(arc.frame.minY, rest, accuracy: 2, "a level drag scrolled the tab")

        drag(arc, dx: -150, dy: -55, fromX: 0.75)
        XCTAssertEqual(scrubs(app), 2, "a drag 20 degrees off level did not move the sun")
        XCTAssertEqual(arc.frame.minY, rest, accuracy: 2, "a drag 20 degrees off level scrolled the tab")
    }

    /// A tap on the countdown opens the sky full screen, and its X returns to the same card (Abu,
    /// 2026-12-15: "does it open it in full screen or something?"). A tap is not a drag: the card's sun
    /// never moves for it, and a drag never opens the page.
    func testATapOnTheCountdownOpensTheSkyFullScreen() {
        let app = launch()
        let arc = dayPreview(app)
        let sky = app.descendants(matching: .any).matching(identifier: "skyViewer").firstMatch

        drag(arc, dx: 180, dy: 0, fromX: 0.25)
        XCTAssertFalse(sky.exists, "dragging the sun opened the sky full screen")
        XCTAssertEqual(scrubs(app), 1)

        // The middle of the countdown, clear of the moon a night sky draws on the arc.
        arc.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.80)).tap()
        XCTAssertTrue(sky.waitForExistence(timeout: 5), "a tap on the countdown did not open the sky full screen")

        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(sky.waitForNonExistence(timeout: 5), "the X did not close the sky")
        XCTAssertEqual(scrubs(app), 1, "the tap moved the card's sun")
    }

    /// Full screen, a sideways drag moves the sun and leaves it there until Back to Now, and the charts
    /// are one tap away.
    func testTheFullSkyStaysWhereItIsDraggedAndLeadsToTheCharts() {
        let app = launch()
        dayPreview(app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.80)).tap()
        let sky = app.descendants(matching: .any).matching(identifier: "skyViewer").firstMatch
        XCTAssertTrue(sky.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        let now = sky.value as? String

        let back = app.buttons["Back to Now"].firstMatch
        XCTAssertFalse(back.exists)
        let from = sky.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.48))
        from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 120, dy: 0)), withVelocity: .default, thenHoldForDuration: 0.2)
        XCTAssertTrue(back.waitForExistence(timeout: 3), "the drag did not move the sky, or it did not stay")
        XCTAssertNotEqual(sky.value as? String, now)

        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout: 4), "Back to Now did not go back")

        app.buttons["skyViewerInNumbers"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["The Day in Numbers"].waitForExistence(timeout: 6), "the charts did not open")
        XCTAssertFalse(sky.exists)
    }

    // MARK: Helpers

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-launchTabAdhan",
                               "-seedBool", "simpleMode=0,THEfirstLaunch=0,showSkyView=1",
                               "-skyScrubProbe"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        // The launch cover sits over the tab for its first seconds (the other UI tests wait the same).
        Thread.sleep(forTimeInterval: 8)
        return app
    }

    /// The sky card's arc, the element the scrub gesture is on.
    private func dayPreview(_ app: XCUIApplication) -> XCUIElement {
        let arc = app.descendants(matching: .any).matching(identifier: "skyDayPreview").firstMatch
        XCTAssertTrue(arc.waitForExistence(timeout: 15), "the sky card is not on the Adhan tab (no location or prayer times?)")
        return arc
    }

    /// One finger down on the countdown (the lower part of the card), dragged by `dx`, `dy` points
    /// and lifted after a short hold, so the list is not left coasting when the frame is read.
    ///
    /// The finger always lands on a part of the card that is in sight. A swipe up can carry the card so
    /// far that the spot sits under the title bar, where a touch scrolls nothing (seen 2026-12-15, the
    /// swipe back down failing two times in three).
    private func drag(_ arc: XCUIElement, dx: CGFloat, dy: CGFloat, fromX: CGFloat = 0.5) {
        let bar = XCUIApplication().navigationBars.firstMatch
        let frame = arc.frame
        let y = max(frame.minY + frame.height * 0.72, bar.exists ? bar.frame.maxY + 16 : 0)
        XCTAssertLessThan(y, frame.maxY, "the card has scrolled out of sight")
        let from = arc.coordinate(withNormalizedOffset: CGVector(dx: fromX, dy: (y - frame.minY) / max(frame.height, 1)))
        let to = from.withOffset(CGVector(dx: dx, dy: dy))
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .default, thenHoldForDuration: 0.4)
        Thread.sleep(forTimeInterval: 1.0)
    }

    private func scrubs(_ app: XCUIApplication) -> Int? {
        let probe = app.descendants(matching: .any).matching(identifier: "skyScrubProbe").firstMatch
        XCTAssertTrue(probe.waitForExistence(timeout: 8), "the scrub probe is not on screen (-skyScrubProbe)")
        let value = (probe.value as? String) ?? ""
        return value.split(separator: "=").last.flatMap { Int($0) }
    }
}
