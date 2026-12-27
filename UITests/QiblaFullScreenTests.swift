import XCTest

/// Touch and hold the compass beside the city on the Adhan tab and it opens full screen at once; a tap on
/// its background, or the X, closes it. The Earth, the Moon and a Name of Allah close the same way.
///
/// Abu, 2026-12-13: "Is there a way to open the qibla full screen from the top like maybe holding it
/// down?" In a List a row's context menu answers a hold anywhere on the row, and this row already has one
/// (Copy City Name, Copy Coordinates), so the compass's own hold goes first (`QiblaHold`, iOS 18).
/// Abu, 2026-12-19: "for all big screen things ... if i click anywhere on the background it collapses".
/// What is checked here lives between SwiftUI and UIKit (which hold and which tap wins), so it touches the
/// real screens.
final class QiblaFullScreenTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac {
            throw XCTSkip("touch and hold is a touch gesture")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    /// A hold on the compass opens it full screen and leaves the row's as it was; the X closes it.
    func testAHoldOpensTheCompassFullScreen() {
        let app = launch()
        let compass = rowCompass(app)
        XCTAssertEqual(compass.value as? String, "Collapsed")

        compass.press(forDuration: 1.2)
        let hint = fullScreenHint(app)
        XCTAssertTrue(hint.waitForExistence(timeout: 5), "holding the compass did not open it full screen")
        XCTAssertFalse(app.buttons["Copy City Name"].exists, "the row's menu came up as well")
        let close = app.buttons["qiblaViewerClose"]
        XCTAssertTrue(close.exists, "the full-screen compass has no Close button")
        XCTAssertEqual(close.label, "Close")

        close.tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 5), "Close did not close the full-screen compass")
        XCTAssertEqual(rowCompass(app).value as? String, "Collapsed", "the hold also enlarged the row's compass")
    }

    /// The background closes it; the dial and the panel, which are what it is there to show, do not.
    func testATapOnTheBackgroundClosesTheCompass() {
        let app = launch(["-glanceAction", "qibla"])
        let hint = fullScreenHint(app)
        XCTAssertTrue(hint.waitForExistence(timeout: 10), "the compass did not open")
        Thread.sleep(forTimeInterval: 1)

        let screen = app.windows.firstMatch
        screen.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.40)).tap()
        hint.tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(hint.exists, "a tap on the dial or the panel closed the compass")

        // Between the buttons at the two top corners (2026-12-26): the left corner holds the AR button now,
        // and a tap there opens Qiblah in AR.
        screen.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.10)).tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 5), "a tap on the background did not close the compass")
    }

    /// On the globe a tap does nothing; on the sky round it, it closes the page.
    func testATapOnTheSkyClosesTheEarthAndTheMoon() {
        for globe in ["earth", "moon"] {
            let app = launch(["-glanceAction", globe])
            // By its own name: the tab underneath has a Close of its own (the Turn On Notifications card's).
            let close = app.buttons["\(globe)ViewerClose"]
            XCTAssertTrue(close.waitForExistence(timeout: 10), "the \(globe) did not open")
            Thread.sleep(forTimeInterval: 1.5)

            let screen = app.windows.firstMatch
            screen.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.36)).tap()
            Thread.sleep(forTimeInterval: 1)
            XCTAssertTrue(close.exists, "a tap on the \(globe) closed it")

            // Between the buttons at the two top corners.
            screen.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.10)).tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 5), "a tap beside the \(globe) did not close it")
            app.terminate()
        }
    }

    /// One of the 99 Names, full screen: the blank room round the words closes it, inside the card too, and
    /// the words do not.
    func testATapBesideTheWordsClosesAName() {
        let app = launch(["-islamDestination", "namesOfAllah", "-focusName", "5"], tab: "-launchTabIslam")
        let share = app.buttons["Share Name"].firstMatch
        let title = app.staticTexts["The Giver of Peace"].firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 15), "the Name did not open")
        Thread.sleep(forTimeInterval: 1)

        title.tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(share.exists, "a tap on the words closed the Name")

        // Beside the words, in line with them: the page's margin, since the Name stands on a card of its own.
        let row = title.frame, screen = app.windows.firstMatch
        screen.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 8, dy: row.midY)).tap()
        XCTAssertTrue(share.waitForNonExistence(timeout: 5), "a tap beside the words did not close the Name")
    }

    /// A request from outside (a prayer widget's tap, the Qiblah control) comes in with a page of the tracker's own
    /// rows open over the tab: the page gives way at once. The compass used to come up only when the reader next
    /// went back (2026-12-26).
    func testTheTrackersPageGivesWayToARequestFromOutside() throws {
        // The tracker joins the tab once a prayer is marked: the demo's marks, only where there are none.
        let seeding = XCUIApplication()
        seeding.launchArguments = ["-skipNotificationPrompt", "-launchTabAdhan", "-openPrayerTracker", "-seedTrackerDemo"]
        seeding.launch()
        Thread.sleep(forTimeInterval: 8)
        let app = launch(["-adhanTrackerFirst"])
        for (link, answer) in [("alislam://open?tab=adhan", "the prayer times"), ("alislam://open?tab=qibla", "the compass")] {
            let door = app.buttons["History & Insights"].firstMatch
            for _ in 0..<6 where !(door.exists && door.isHittable) { app.swipeUp(velocity: .slow) }
            XCTAssertTrue(door.exists, "the tracker is not on the tab")
            door.tap()
            let page = app.navigationBars["Prayer Tracker"]
            XCTAssertTrue(page.waitForExistence(timeout: 8), "History & Insights did not open")
            Thread.sleep(forTimeInterval: 1)

            XCUIDevice.shared.system.open(try XCTUnwrap(URL(string: link)))
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let allow = springboard.buttons["Open"].firstMatch
            if allow.waitForExistence(timeout: 3) { allow.tap() }
            XCTAssertTrue(page.waitForNonExistence(timeout: 8), "\(answer) waited under the tracker's page")
        }
        XCTAssertTrue(fullScreenHint(app).waitForExistence(timeout: 8), "the compass did not open once the page gave way")
    }

    // MARK: Helpers

    private func launch(_ arguments: [String] = [], tab: String = "-launchTabAdhan") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", tab,
                               "-seedBool", "simpleMode=0,THEfirstLaunch=0,travelTurnOffAutomatic=0,travelTurnOnAutomatic=0"] + arguments
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        // The launch cover sits over the tab for its first seconds (the other UI tests wait the same).
        Thread.sleep(forTimeInterval: 8)
        return app
    }

    /// The compass beside the city, the element the row's tap is announced on.
    private func rowCompass(_ app: XCUIApplication) -> XCUIElement {
        let compass = app.buttons["Qiblah Compass"].firstMatch
        XCTAssertTrue(compass.waitForExistence(timeout: 15), "the location row's compass is not on the Adhan tab (no location?)")
        return compass
    }

    /// The line under the full-screen compass, there only while it is up.
    private func fullScreenHint(_ app: XCUIApplication) -> XCUIElement {
        app.staticTexts["Hold the phone flat and turn until the arrow points straight up."]
    }
}
