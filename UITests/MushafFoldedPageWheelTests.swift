import XCTest

/// A folded page's Go to Page opens the page wheel, under the top strip.
///
/// With the bars folded, the top strip is the reader's one bar: its page line is a menu (Choose Surah,
/// Go to Page, Go to Juz). Go to Page used to open the typed card alone, because the wheel hung from the
/// footer that the fold takes away (Abu, 2026-12-12: "for the top page it only has keyboard", then "yes
/// add the wheel to the top page menu too"). It now opens the footer's wheel, hanging under the strip,
/// with the same keyboard button for typing a number.
///
/// Real taps throughout: the wheel is an overlay that reaches past the strip it belongs to, and only a
/// touch proves it can be touched there. The reader's script (`-pageTurnScript "picker@5"`) sets the
/// state and proves nothing about the menu or the touch.
final class MushafFoldedPageWheelTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad {
            throw XCTSkip("the phone's stack reader; iPad and Mac open surahs in columns")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    /// The wheel opens under the strip, turns to the page it is set to, and a tap on the page closes it.
    func testGoToPageOpensTheWheelUnderTheStrip() {
        let app = launch()
        let wheel = openWheel(app)
        XCTAssertLessThan(wheel.frame.midY, app.frame.height * 0.5,
                          "the wheel is not under the top strip: \(wheel.frame)")
        XCTAssertEqual(wheel.value as? String, "Page 6", "the wheel did not open on the page being read")

        wheel.adjust(toPickerWheelValue: "Page 9")
        app.buttons["jumpWheelGo"].tap()
        assertPage(app, 9, after: "the wheel's checkmark")
        XCTAssertFalse(app.pickerWheels.firstMatch.waitForExistence(timeout: 1), "the wheel stayed up after its checkmark")

        // A tap on the page closes the wheel and turns nothing.
        _ = openWheel(app)
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(app.pickerWheels.firstMatch.exists, "a tap on the page did not close the wheel")
        assertPage(app, 9, after: "closing the wheel with a tap on the page")
    }

    /// The wheel's keyboard button types a page number, as the footer's wheel does.
    func testTheWheelsKeyboardTypesAPageNumber() {
        let app = launch()
        _ = openWheel(app)
        let keyboard = app.buttons["Type a page number"]
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), "the wheel has no keyboard button")
        keyboard.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the typed Go to Page card did not open")
        Thread.sleep(forTimeInterval: 1)
        field.typeText("300")
        // The card's Go, not the wheel's checkmark under it (which says "Go" to VoiceOver too).
        let go = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Go", "jumpWheelGo")).firstMatch
        XCTAssertTrue(go.waitForExistence(timeout: 5), "the typed card has no Go button")
        go.tap()
        assertPage(app, 300, after: "typing 300")
        XCTAssertFalse(app.pickerWheels.firstMatch.waitForExistence(timeout: 1), "the wheel stayed up after a typed jump")
    }

    // MARK: Helpers

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-launchTabQuran",
                               "-seedBool", "simpleMode=0", "-seedBool", "THEfirstLaunch=0",
                               "-quranPageMode", "-mushafPageLanguage", "arabic", "-displayQiraah", "",
                               "-lastRead", "2:30", "-mushafCollapseBars"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        // The launch cover sits over the reader for its first seconds (SurahSwapTests waits the same 8 s).
        Thread.sleep(forTimeInterval: 8)
        return app
    }

    /// The folded strip's page line ("Page 6 / 604  1%. Jump to"): a menu.
    private func pageLine(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH %@", "Page ", "Jump to")).firstMatch
    }

    private func openWheel(_ app: XCUIApplication) -> XCUIElement {
        let line = pageLine(app)
        XCTAssertTrue(line.waitForExistence(timeout: 10), "the folded strip's page line is not on screen")
        line.tap()
        let item = app.buttons["Go to Page"]
        XCTAssertTrue(item.waitForExistence(timeout: 5), "the page line's menu has no Go to Page")
        item.tap()
        let wheel = app.pickerWheels.firstMatch
        XCTAssertTrue(wheel.waitForExistence(timeout: 5), "Go to Page did not open the wheel")
        // The menu has gone and the wheel has grown out of the strip.
        Thread.sleep(forTimeInterval: 1)
        return wheel
    }

    private func assertPage(_ app: XCUIApplication, _ page: Int, after context: String) {
        let line = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Page \(page) ")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 8),
                      "after \(context) the strip does not read page \(page): \(pageLine(app).label)")
    }
}
