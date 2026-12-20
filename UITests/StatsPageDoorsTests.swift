import XCTest

/// Every tab's Stats page opens with the person's own progress and achievements (2026-12-16). Their doors
/// are what a unit test cannot reach: a push and a sheet hang on the page's List, each View All lands on its
/// own part of Your Progress, and a door left open in the state would swallow the next tap.
final class StatsPageDoorsTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad {
            throw XCTSkip("the phone's stack; iPad and Mac open the page in a column")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    func testTheQuranPagesDoors() {
        walk(["-launchTabQuran", "-openQuranNumbers"])
    }

    func testTheHadithPagesDoors() {
        walk(["-launchTabHadith", "-openHadithNumbers"])
    }

    /// The Adhan tab's Stats capsule leads with the person's progress; its day tiles lead with the day.
    func testTheAdhanPagesDoors() {
        walk(["-launchTabAdhan", "-glanceAction", "stats"])
    }

    /// Both View Alls, each twice, with a badge's sheet between them.
    private func walk(_ arguments: [String]) {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-travelAutomatic", "0",
                               "-travelTurnOnAutomatic", "0", "-travelTurnOffAutomatic", "0",
                               "-seedBool", "simpleMode=0"] + arguments
        app.launch()

        let progress = app.buttons["View All Progress"].firstMatch
        let achievements = app.buttons["View All Achievements"].firstMatch
        XCTAssertTrue(progress.waitForExistence(timeout: 30), "the page did not open on Your Progress")
        Thread.sleep(forTimeInterval: 2)
        keep("page")

        // The ring and the streaks are the top of Your Progress; its filter sits with the achievements, below.
        let filter = app.buttons["In Progress"].firstMatch
        progress.tap()
        XCTAssertTrue(app.navigationBars["Your Progress"].waitForExistence(timeout: 8), "View All did not open Your Progress")
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(filter.exists && filter.isHittable, "View All beside Your Progress opened at the achievements")
        keep("progress")
        back(app)

        XCTAssertTrue(progress.waitForExistence(timeout: 8))
        if !achievements.isHittable { app.swipeUp() }
        achievements.tap()
        XCTAssertTrue(app.navigationBars["Your Progress"].waitForExistence(timeout: 8), "the second View All did not open Your Progress")
        XCTAssertTrue(app.staticTexts["ACHIEVEMENTS"].firstMatch.waitForExistence(timeout: 5)
                      || app.staticTexts["Achievements"].firstMatch.exists, "it did not land on the achievements")
        Thread.sleep(forTimeInterval: 1)
        keep("achievements")
        back(app)

        // A badge says "Earned", or how far along it is ("3 of 7").
        let badge = app.buttons.matching(NSPredicate(format: "value == 'Earned' OR value MATCHES '[0-9,]+ of [0-9,]+'")).firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 8), "no badge is shown")
        badge.tap()
        let close = app.buttons["Close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 8), "the badge's sheet did not open")
        Thread.sleep(forTimeInterval: 1)
        keep("badge")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 8))

        // The door is free again after a push and a sheet.
        achievements.tap()
        XCTAssertTrue(app.navigationBars["Your Progress"].waitForExistence(timeout: 8), "the door was stuck after the sheet")
    }

    private func back(_ app: XCUIApplication) {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        Thread.sleep(forTimeInterval: 1)
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
