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
        XCTAssertTrue(choose.label.contains("23"), "a new plan is not the whole of juz 30: \(choose.label)")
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
        XCTAssertTrue(choose.label.contains("22"), "the plan still counts an-Naba: \(choose.label)")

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
        // On, at noon, without a tap; Start is what asks for permission.
        let wanted = app.switches["Daily Reminder"].firstMatch
        XCTAssertTrue(scroll(app, to: wanted), "no Daily Reminder")
        XCTAssertEqual(wanted.value as? String, "1", "a new plan does not remind")
        let start = app.buttons["Start Revision"]
        XCTAssertTrue(scroll(app, to: start), "no Start Revision")
        start.tap()
        let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if phone.buttons["Allow"].waitForExistence(timeout: 3) { phone.buttons["Allow"].tap() }
        XCTAssertTrue(app.buttons["plannerTick78"].waitForExistence(timeout: 5))

        let door = app.descendants(matching: .any)["plannerReminder"].firstMatch
        XCTAssertTrue(scroll(app, to: door), "no Reminder door")
        door.tap()
        let next = app.descendants(matching: .any)["plannerNextReminder"].waitForExistence(timeout: 5)
        back(app, from: "Reminder")
        guard next else {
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

    /// "I can choose where to start" (2027-01-01): from al-Mulk, with everything before it already read, and that taken
    /// back whole.
    func testAKhatmBeginsWhereItIsTold() throws {
        // Nothing read and no plan: pages another run marked would be skipped, and today would begin after them.
        let app = openPlanner("khatm", with: ["-seedPlannerDemo", "none"])

        let choose = app.descendants(matching: .any)["plannerStartChoose"].firstMatch
        XCTAssertTrue(scroll(app, to: choose), "no Choose a Surah")
        choose.tap()
        // By its own words: the Quran tab's field, behind the sheet, is a text field too.
        let search = app.descendants(matching: .any).matching(NSPredicate(format: "placeholderValue CONTAINS 'name or number'")).firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5), "Choose a Surah did not open")
        search.tap()
        search.typeText("67")
        let mulk = app.buttons["plannerSurah67"]
        XCTAssertTrue(mulk.waitForExistence(timeout: 5), "the search did not find al-Mulk")
        mulk.tap()
        XCTAssertTrue(choose.waitForExistence(timeout: 5))
        XCTAssertTrue(wait { choose.label.contains("562") }, "the start is not al-Mulk's page: \(choose.label)")

        let before = app.buttons["plannerBeforeRead"]
        XCTAssertTrue(scroll(app, to: before), "it does not ask what comes before")
        before.tap()
        XCTAssertTrue(wait { before.isSelected }, "Already Read was not chosen")
        let start = app.buttons["Start Plan"]
        XCTAssertTrue(scroll(app, to: start), "no Start Plan")
        start.tap()

        let today = app.descendants(matching: .any)["plannerToday"].firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: 8), "the plan did not open on Today")
        XCTAssertTrue(today.label.contains("562"), "today does not begin at al-Mulk: \(today.label)")

        // One mark, and its Undo.
        let done = app.descendants(matching: .any)["plannerDonePage"].firstMatch
        XCTAssertTrue(scroll(app, to: done), "no What You Have Read")
        done.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Before You Began'")).firstMatch.waitForExistence(timeout: 5)
                      || app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Before You Began'")).firstMatch.exists, "the mark is not listed")
        app.buttons["plannerUndo"].firstMatch.tap()
        XCTAssertTrue(app.buttons["plannerUndo"].firstMatch.waitForNonExistence(timeout: 5), "the mark was not taken back")
        back(app, from: "What You Have Read")
        end(app, "End Plan")
    }

    private func openRevision(asksForNotifications: Bool = false) -> XCUIApplication {
        openPlanner("revision", asksForNotifications: asksForNotifications)
    }

    private func openPlanner(_ tab: String, asksForNotifications: Bool = false, with more: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = (asksForNotifications ? [] : ["-skipNotificationPrompt"]) + ["-travelingMode", "0", "-travelAutomatic", "0", "-launchTabQuran",
                               "-seedBool", "quranPageMode=0", "-openQuranPlanner", "-plannerTab", tab] + more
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
        guard !app.descendants(matching: .any)["plannerSetupSummary"].waitForExistence(timeout: 1) else { return }
        end(app, "End Revision")
        app.launch()
        XCTAssertTrue(app.navigationBars["Quran Planner"].waitForExistence(timeout: 20), "the planner did not open")
        openWhole(app)
    }

    /// The Quran tab's own bar stands behind the sheet, so the first button of any bar is not the way back.
    private func back(_ app: XCUIApplication, from page: String) {
        app.navigationBars[page].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Quran Planner"].waitForExistence(timeout: 5), "no way back from \(page)")
    }

    private func endRevision(_ app: XCUIApplication) { end(app, "End Revision") }

    private func end(_ app: XCUIApplication, _ name: String) {
        let summary = app.descendants(matching: .any)["plannerSetupSummary"].firstMatch
        guard !summary.waitForExistence(timeout: 1) else { return }
        let end = app.buttons[name].firstMatch
        XCTAssertTrue(scroll(app, to: end), "no \(name)")
        end.tap()
        Thread.sleep(forTimeInterval: 1)
        app.buttons.matching(identifier: name).allElementsBoundByIndex.last?.tap()
        XCTAssertTrue(summary.waitForExistence(timeout: 5) || scroll(app, to: summary, up: false), "the plan did not end")
    }

    /// Clear of the bar at the top and of the screen's foot, and standing still: a list that still glides from the swipe
    /// takes the next tap as "stop", and the row never hears it.
    @discardableResult
    private func scroll(_ app: XCUIApplication, to element: XCUIElement, up: Bool = true) -> Bool {
        for _ in 0..<8 {
            if element.exists {
                var was = CGFloat.infinity
                _ = wait { let now = element.frame.midY; defer { was = now }; return abs(now - was) < 0.5 }
                if element.isHittable, was < app.frame.height * 0.9, was > 160 { return true }
            }
            if up { app.swipeUp(velocity: .slow) } else { app.swipeDown(velocity: .slow) }
            Thread.sleep(forTimeInterval: 0.6)
        }
        return element.exists && element.isHittable
    }
}
