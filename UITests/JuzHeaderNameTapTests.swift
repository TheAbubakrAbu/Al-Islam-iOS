import XCTest

/// A juz header names its juz in Arabic; a tap switches every juz header to the transliteration and the
/// next tap back (Abu, 2026-12-20: "If I touch the Arabic juz header make it switch to English and vice
/// versa"). What a unit test cannot reach: the name is a button inside a List section header, beside the
/// info button and the shuffle link, and the choice is shared by every header at once.
final class JuzHeaderNameTapTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        MonkeyTests.skipQuiescenceWait()
    }

    func testTappingTheNameSwitchesEveryHeader() {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-travelAutomatic", "0",
                               "-travelTurnOnAutomatic", "0", "-travelTurnOffAutomatic", "0",
                               // With Pages on, which a test before this one may have left, the tab opens in the mushaf.
                               "-seedBool", "simpleMode=0,quranPageMode=0,juzHeaderShowsTransliteration=0",
                               "-launchTabQuran", "-quranSortMode", "juz", "-juzJump", "22"]
        app.launch()

        let juz22 = app.buttons["Wa-Man Yaqnut"].firstMatch
        let juz23 = app.buttons["Wa-Mā Anzalnā"].firstMatch
        XCTAssertTrue(juz22.waitForExistence(timeout: 30), "juz 22's header did not show")
        Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(juz22.value as? String, "Arabic")
        keep("arabic")

        juz22.tap()
        XCTAssertTrue(waitForValue("Transliteration", of: juz22), "the tap did not switch juz 22 to its transliteration")
        XCTAssertEqual(juz23.value as? String, "Transliteration", "juz 23's header did not switch with it")
        keep("transliteration")

        juz22.tap()
        XCTAssertTrue(waitForValue("Arabic", of: juz22), "the second tap did not switch back to Arabic")
        XCTAssertEqual(juz23.value as? String, "Arabic")
        keep("arabic-again")
    }

    private func waitForValue(_ value: String, of element: XCUIElement) -> Bool {
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            if element.value as? String == value { return true }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return false
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
