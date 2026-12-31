import XCTest

/// The page in the row at the bottom opens the page wheel, over the page.
///
/// Real taps throughout: the wheel is an overlay that reaches past the row it belongs to, and only a touch
/// proves it can be touched there. The reader's script (`-pageTurnScript "picker@5"`) sets the state and
/// proves nothing about the touch. (Until 2026-12-24 these ran on a folded page, whose top strip was its
/// one bar; the fold is gone.)
final class MushafPageWheelTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad {
            throw XCTSkip("the phone's stack reader; iPad and Mac open surahs in columns")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    /// The wheel opens above the row, turns to the page it is set to, and a tap on the page closes it.
    func testThePageOpensTheWheelAboveTheRow() {
        let app = launch()
        let wheel = openWheel(app)
        XCTAssertGreaterThan(wheel.frame.midY, app.frame.height * 0.5,
                             "the wheel is not over the bottom row: \(wheel.frame)")
        XCTAssertEqual(wheel.value as? String, "Page 6", "the wheel did not open on the page being read")

        wheel.adjust(toPickerWheelValue: "Page 9")
        app.buttons["jumpWheelGo"].tap()
        assertPage(app, 9, after: "the wheel's checkmark")
        XCTAssertFalse(app.pickerWheels.firstMatch.waitForExistence(timeout: 1), "the wheel stayed up after its checkmark")

        // A tap on the page closes the wheel and turns nothing.
        _ = openWheel(app)
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(app.pickerWheels.firstMatch.exists, "a tap on the page did not close the wheel")
        assertPage(app, 9, after: "closing the wheel with a tap on the page")
    }

    /// The wheel's keyboard button types a page number.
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

    /// The card says what a page opens on, the slider crosses the mushaf, and Juz takes its place: a finger that slides
    /// over the thirty shows where each begins and goes to the one it is lifted from.
    func testTheSliderAndTheJuzGrid() {
        let app = launch()
        let wheel = openWheel(app)
        let place = app.descendants(matching: .any)["jumpDestination"].firstMatch
        XCTAssertTrue(place.label.contains("Baqarah"), "the card does not name page 6's surah: \(place.label)")
        let slider = app.sliders.firstMatch
        slider.adjust(toNormalizedSliderPosition: 0.9)
        // Past the end, as a finger goes: `adjust` to 1 can stop a page or two short of it.
        slider.coordinate(withNormalizedOffset: CGVector(dx: slider.normalizedSliderPosition, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 1.15, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 0.2)
        let last = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in place.label.contains("Ikhl") }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [last], timeout: 5), .completed, "the slider's end is not page 604: \(place.label)")
        XCTAssertEqual(wheel.value as? String, "Page 604", "the wheel did not follow the slider")

        // Drawn as "Juzʾ", with the mark of the transliteration.
        func juz(_ after: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label MATCHES %@", "Juz.?" + after)).firstMatch }
        juz("").tap()
        let second = juz(" 2"), twentieth = juz(" 20")
        XCTAssertTrue(second.waitForExistence(timeout: 5), "the thirty juz did not come up")
        Thread.sleep(forTimeInterval: 0.6)
        second.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.15, thenDragTo: twentieth.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 0.3)
        assertPage(app, 382, after: "sliding to juz 20")
        XCTAssertFalse(second.waitForExistence(timeout: 1), "the card stayed up after a juz was chosen")
    }

    // MARK: Helpers

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-launchTabQuran",
                               "-seedBool", "THEfirstLaunch=0",
                               "-quranPageMode", "-mushafPageLanguage", "arabic", "-displayQiraah", "",
                               "-lastRead", "2:30"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        // The launch cover sits over the reader for its first seconds (SurahSwapTests waits the same 8 s).
        Thread.sleep(forTimeInterval: 8)
        return app
    }

    /// The bottom row's page ("Page 6 / 604  1%. ... Jump to").
    private func pageLine(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH %@", "Page ", "Jump to")).firstMatch
    }

    private func openWheel(_ app: XCUIApplication) -> XCUIElement {
        let line = pageLine(app)
        XCTAssertTrue(line.waitForExistence(timeout: 10), "the bottom row's page is not on screen")
        line.tap()
        let wheel = app.pickerWheels.firstMatch
        XCTAssertTrue(wheel.waitForExistence(timeout: 5), "the page did not open the wheel")
        // The wheel has grown out of the row.
        Thread.sleep(forTimeInterval: 1)
        return wheel
    }

    private func assertPage(_ app: XCUIApplication, _ page: Int, after context: String) {
        let line = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Page \(page) ")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 8),
                      "after \(context) the row does not read page \(page): \(pageLine(app).label)")
    }
}
