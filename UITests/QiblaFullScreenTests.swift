import XCTest

/// Touch and hold the compass beside the city on the Adhan tab, choose View Fullscreen, and the
/// Qiblah compass opens full screen; the row's copy actions are still in the same menu.
///
/// Abu, 2026-12-13: "Is there a way to open the qibla full screen from the top like maybe holding it
/// down?" In a List a row's context menu answers a hold anywhere on the row, and this row already had
/// one (Copy City Name, Copy Coordinates), so a hold that opened the compass straight away never fired:
/// the menu's own hold took the touch. The compass now leads that menu as View Fullscreen, the app's
/// name for the item on every held thing. What is checked here lives between SwiftUI and UIKit (which
/// menu a hold on the compass raises), so it touches the real row.
final class QiblaFullScreenTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac {
            throw XCTSkip("touch and hold is a touch gesture")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    /// A hold on the compass raises the row's menu with View Fullscreen first, which opens the
    /// full-screen compass and leaves the row's compass as it was; the X closes it.
    func testHoldMenuOpensTheCompassFullScreen() {
        let app = launch()
        let compass = rowCompass(app)
        XCTAssertEqual(compass.value as? String, "Collapsed")

        compass.press(forDuration: 1.2)
        let viewFullscreen = app.buttons["View Fullscreen"]
        XCTAssertTrue(viewFullscreen.waitForExistence(timeout: 5), "holding the compass raised no menu with View Fullscreen")
        XCTAssertTrue(app.buttons["Copy City Name"].exists, "the row's menu lost Copy City Name")

        viewFullscreen.tap()
        let hint = fullScreenHint(app)
        XCTAssertTrue(hint.waitForExistence(timeout: 5), "View Fullscreen did not open the compass full screen")
        let close = app.buttons["qiblaViewerClose"]
        XCTAssertTrue(close.exists, "the full-screen compass has no Close button")
        XCTAssertEqual(close.label, "Close")

        close.tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 5), "Close did not close the full-screen compass")
        XCTAssertEqual(rowCompass(app).value as? String, "Collapsed", "the hold also enlarged the row's compass")
    }

    /// With the compass enlarged the row carries a second menu (on the coordinates); a hold on the
    /// compass still offers View Fullscreen.
    func testHoldMenuOffersFullscreenWhileEnlarged() {
        let app = launch()
        let compass = rowCompass(app)
        compass.tap()
        expectation(for: NSPredicate(format: "value == %@", "Expanded"), evaluatedWith: compass)
        waitForExpectations(timeout: 3)
        Thread.sleep(forTimeInterval: 1.0)

        rowCompass(app).press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["View Fullscreen"].waitForExistence(timeout: 5),
                      "holding the enlarged compass raised no menu with View Fullscreen")
    }

    // MARK: Helpers

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-launchTabAdhan",
                               "-seedBool", "simpleMode=0,THEfirstLaunch=0,travelTurnOffAutomatic=0,travelTurnOnAutomatic=0"]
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
