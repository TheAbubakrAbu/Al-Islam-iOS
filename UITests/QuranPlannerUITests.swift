import XCTest

/// Three notes of 2026-12-29 end to end. "Show em everything I need to read and I can click on it and mark each surah as
/// done or each page as done": today's list and its circles. "I accidentally clicked marked as revised ... how do I
/// unrevise??": the tap has an Undo. "I can select a whole juz and then deselect some surahs": the picker lists the surahs by juz.
final class QuranPlannerUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad {
            throw XCTSkip("the phone's planner sheet; iPad and Mac open it in a column")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    func testAJuzWithoutOneSurahIsRevisedAndAMarkIsTakenBack() throws {
        let app = openRevision()
        startAfresh(app)

        let choose = app.descendants(matching: .any)["revisionChooseSurahs"].firstMatch
        XCTAssertTrue(scroll(app, to: choose), "no Choose Surahs by Juz")
        XCTAssertTrue(choose.label.contains("564"), "a new plan is not the whole of juz 30: \(choose.label)")
        choose.tap()

        // It opens on the juz that is chosen, so an-Naba is in sight.
        let naba = app.buttons["revisionPart30078"]
        XCTAssertTrue(naba.waitForExistence(timeout: 8), "the picker did not open on juz 30")
        XCTAssertTrue(naba.isSelected)
        naba.tap()
        XCTAssertFalse(naba.isSelected, "an-Naba was not left out")
        XCTAssertTrue(app.buttons["revisionPickerJuz30"].label.contains("36"), app.buttons["revisionPickerJuz30"].label)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        XCTAssertTrue(choose.waitForExistence(timeout: 8))
        XCTAssertTrue(choose.label.contains("524"), "the plan still counts an-Naba: \(choose.label)")

        let start = app.buttons["Start Revision"]
        XCTAssertTrue(scroll(app, to: start), "no Start Revision")
        start.tap()

        // The new plan opens at its top, with today in view: no scrolling back to it. An-Naba is left out, so the first
        // day begins at an-Nazi'at.
        let all = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark All as Revised'")).firstMatch
        XCTAssertTrue(all.waitForExistence(timeout: 5) && all.isHittable, "the plan did not open on Today")
        let first = app.buttons["plannerTick79"]
        XCTAssertTrue(scroll(app, to: first), "an-Nazi'at has no circle")
        XCTAssertFalse(first.isSelected)

        // One surah, and back.
        first.tap()
        XCTAssertTrue(wait { first.isSelected }, "the surah was not marked")
        first.tap()
        XCTAssertTrue(wait { !first.isSelected }, "the surah was not taken back")

        // By page: the first page of the day.
        let by = app.segmentedControls["plannerGroup"].buttons
        by["Pages"].tap()
        let page = app.buttons["plannerTick583"]
        XCTAssertTrue(page.waitForExistence(timeout: 5), "no page to tick")
        page.tap()
        XCTAssertTrue(wait { page.isSelected })
        page.tap()
        XCTAssertTrue(wait { !page.isSelected })
        by.element(boundBy: 0).tap()

        // All of it, and its Undo: looked for at once, since it stays up five seconds. The page's own is gone by then.
        XCTAssertTrue(scroll(app, to: all, up: false))
        let undo = app.buttons["Undo"].firstMatch
        XCTAssertTrue(undo.waitForNonExistence(timeout: 10))
        all.tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "nothing takes the mark back")
        undo.tap()
        XCTAssertTrue(all.waitForExistence(timeout: 5), "the day's part is not back")
        all.tap()
        XCTAssertTrue(all.waitForNonExistence(timeout: 5), "the day is not done")

        endRevision(app)
    }

    /// The reminder is a real notification: it names the day's surahs and pages, and its button marks them with the app
    /// out of sight.
    func testTheReminderNamesTheDayAndMarksItDone() throws {
        let app = openRevision(asksForNotifications: true)
        startAfresh(app)
        let start = app.buttons["Start Revision"]
        XCTAssertTrue(scroll(app, to: start), "no Start Revision")
        start.tap()
        XCTAssertTrue(app.buttons["plannerTick78"].waitForExistence(timeout: 5))

        let reminder = app.switches["Daily Reminder"].firstMatch
        XCTAssertTrue(scroll(app, to: reminder), "no Daily Reminder")
        if reminder.value as? String == "0" {
            reminder.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        }
        let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if phone.buttons["Allow"].waitForExistence(timeout: 3) { phone.buttons["Allow"].tap() }
        guard app.descendants(matching: .any)["plannerNextReminder"].waitForExistence(timeout: 5) else {
            endRevision(app)
            throw XCTSkip("notifications are not allowed on this simulator")
        }

        // The next minute that is far enough away to leave the app before it.
        let clock = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
        let minutes = ((clock.hour ?? 0) * 60 + (clock.minute ?? 0) + ((clock.second ?? 0) > 25 ? 2 : 1)) % 1440
        app.launchArguments += ["-seedInt", "quranPlannerReminderMinutes=\(minutes)"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Quran Planner"].waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 2)
        XCUIDevice.shared.press(.home)

        let banner = phone.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'NotificationShortLookView' AND label CONTAINS '582 to 584'")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 130), "the reminder did not come, or does not name its pages")
        let words = XCTAttachment(string: banner.label)
        words.lifetime = .keepAlways
        add(words)
        banner.press(forDuration: 1.2)
        let done = phone.buttons["Mark as Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5), "no Mark as Done under it")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "reminder-open"
        shot.lifetime = .keepAlways
        add(shot)
        done.tap()
        Thread.sleep(forTimeInterval: 3)

        app.activate()
        XCTAssertTrue(app.staticTexts["Done for today"].waitForExistence(timeout: 8) || app.descendants(matching: .any)["plannerToday"].label.contains("Done for today"),
                      "the button marked nothing")
        // The app opens again on the half sheet it was left on.
        openWhole(app)
        endRevision(app)
    }

    private func wait(_ isTrue: () -> Bool) -> Bool {
        for _ in 0..<20 where !isTrue() { Thread.sleep(forTimeInterval: 0.25) }
        return isTrue()
    }

    private func openRevision(asksForNotifications: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = (asksForNotifications ? [] : ["-skipNotificationPrompt"]) + ["-travelingMode", "0", "-travelAutomatic", "0", "-launchTabQuran",
                               "-seedBool", "simpleMode=0,quranPageMode=0", "-openQuranPlanner", "-plannerTab", "revision"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        XCTAssertTrue(app.navigationBars["Quran Planner"].waitForExistence(timeout: 20), "the planner did not open")
        openWhole(app)
        return app
    }

    /// From half the screen to all of it.
    private func openWhole(_ app: XCUIApplication) {
        Thread.sleep(forTimeInterval: 1)
        app.navigationBars["Quran Planner"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)))
        Thread.sleep(forTimeInterval: 1)
    }

    /// A plan another run left behind would not start again, and the page it leaves still holds that plan's surahs.
    private func startAfresh(_ app: XCUIApplication) {
        guard !app.buttons["revisionJuz30"].waitForExistence(timeout: 1) else { return }
        endRevision(app)
        app.launch()
        XCTAssertTrue(app.navigationBars["Quran Planner"].waitForExistence(timeout: 20), "the planner did not open")
        openWhole(app)
    }

    private func endRevision(_ app: XCUIApplication) {
        guard !app.buttons["revisionJuz30"].waitForExistence(timeout: 1) else { return }
        let end = app.buttons["End Revision"].firstMatch
        XCTAssertTrue(scroll(app, to: end), "no End Revision")
        end.tap()
        Thread.sleep(forTimeInterval: 1)
        let buttons = app.buttons.matching(identifier: "End Revision").allElementsBoundByIndex
        buttons.last?.tap()
        XCTAssertTrue(app.buttons["revisionJuz30"].waitForExistence(timeout: 5) || scroll(app, to: app.buttons["revisionJuz30"], up: false),
                      "the plan did not end")
    }

    /// Clear of the bar at the top and of the screen's foot.
    @discardableResult
    private func scroll(_ app: XCUIApplication, to element: XCUIElement, up: Bool = true) -> Bool {
        for _ in 0..<8 {
            if element.exists, element.isHittable, element.frame.midY < app.frame.height * 0.9, element.frame.midY > 160 { return true }
            if up { app.swipeUp(velocity: .slow) } else { app.swipeDown(velocity: .slow) }
            Thread.sleep(forTimeInterval: 0.6)
        }
        return element.exists && element.isHittable
    }
}
