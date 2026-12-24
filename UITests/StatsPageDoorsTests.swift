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

    /// The Islam tab's Stats capsule (2026-12-20).
    func testTheIslamPagesDoors() {
        walk(["-launchTabIslam", "-openIslamNumbers"])
    }

    /// Islam Stats' four parts, and a door out of three of them: a lesson ring, a library and a page of
    /// pictures each open on this stack, and Back returns to the part they were opened from.
    func testTheIslamPagesParts() {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-travelAutomatic", "0",
                               "-travelTurnOnAutomatic", "0", "-travelTurnOffAutomatic", "0",
                               "-seedBool", "simpleMode=0", "-launchTabIslam"]
        app.launch()
        // The capsule itself, the road a person takes.
        let capsule = app.buttons["Stats"].firstMatch
        XCTAssertTrue(capsule.waitForExistence(timeout: 30), "the Islam tab has no Stats capsule")
        // The fourth of the row, past its edge until the Tutorial and Need a Hand? have been used. By frame:
        // asking a button past the edge whether it can be tapped fails the test.
        if capsule.frame.midX > app.frame.maxX - 40 { app.buttons["About"].firstMatch.swipeLeft() }
        capsule.tap()
        let bar = app.navigationBars["Islam Stats"]
        XCTAssertTrue(bar.waitForExistence(timeout: 8), "the capsule did not open Islam Stats")

        let ring = app.buttons["Quran words"].firstMatch
        for _ in 0 ..< 4 where !(ring.exists && ring.isHittable) { app.swipeUp() }
        settle()
        keep("islam-learning")
        ring.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 8), "the lesson ring opened nothing")
        back(app)
        XCTAssertTrue(bar.waitForExistence(timeout: 8))

        part(app, "Articles")
        let library = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Pillars & Beliefs'")).firstMatch
        for _ in 0 ..< 3 where !(library.exists && library.isHittable) { app.swipeUp() }
        XCTAssertTrue(library.waitForExistence(timeout: 15), "the libraries are not drawn")
        settle()
        keep("islam-articles")
        library.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 8), "the library's bar opened nothing")
        back(app)
        XCTAssertTrue(bar.waitForExistence(timeout: 8))
        XCTAssertTrue(library.waitForExistence(timeout: 5), "Back lost the part")

        part(app, "Duʿāʾs")
        XCTAssertTrue(app.staticTexts["How Ḥiṣn al-Muslim’s duʿāʾs are graded"].firstMatch.waitForExistence(timeout: 10), "the duas are not drawn")
        keep("islam-duas")

        part(app, "Pictures")
        let names = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'The Names in Pictures'")).firstMatch
        for _ in 0 ..< 6 where !(names.exists && names.isHittable) { app.swipeUp() }
        settle()
        keep("islam-pictures")
        names.tap()
        XCTAssertTrue(app.navigationBars["The Names in Pictures"].waitForExistence(timeout: 8), "the pictures' door did not open")
        back(app)
        XCTAssertTrue(bar.waitForExistence(timeout: 8))
    }

    /// A swiped list glides on, and a tap then only stops it.
    private func settle() { Thread.sleep(forTimeInterval: 1.5) }

    /// A chip at the top of Islam Stats.
    private func part(_ app: XCUIApplication, _ name: String) {
        let chip = app.buttons[name].firstMatch
        for _ in 0 ..< 8 where !(chip.exists && chip.isHittable) { app.swipeDown() }
        settle()
        chip.tap()
        Thread.sleep(forTimeInterval: 2)
    }

    /// The title of a Stats page is a menu of the others, and a pick swaps the page in place (2026-12-20):
    /// Back from the last page lands where the first opened from. A page already open behind is greyed in
    /// the menu, so Your Progress's Your Stats door cannot walk the pages round forever.
    func testTheTitleSwitchesBetweenStatsPages() {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-travelAutomatic", "0",
                               "-travelTurnOnAutomatic", "0", "-travelTurnOffAutomatic", "0",
                               "-seedBool", "simpleMode=0,showOtherQiraatReciters=1",
                               "-launchTabQuran", "-openQuranNumbers"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Quran Stats"].waitForExistence(timeout: 30), "Quran Stats did not open")
        Thread.sleep(forTimeInterval: 2)
        keep("switch-quran")

        // Qiraat Stats is in the menu while Show Riwayah / Qiraah is on.
        openTitleMenu(app, "Quran Stats")
        keep("switch-menu")
        pick(app, "Qirāʾāt Stats", as: "Qirāʾāt")
        var current = "Qirāʾāt Stats"
        for (page, name) in [("Adhan Stats", "Adhan"), ("Islam Stats", "Islam"), ("Your Stats", "You"), ("Hadith Stats", "Hadith")] {
            openTitleMenu(app, current)
            pick(app, page, as: name)
            current = page
        }
        keep("switch-hadith")

        // Your Progress from here, then its Your Stats door: Hadith Stats is open behind, so greyed.
        let progress = app.buttons["View All Progress"].firstMatch
        XCTAssertTrue(progress.waitForExistence(timeout: 8))
        progress.tap()
        XCTAssertTrue(app.navigationBars["Your Progress"].waitForExistence(timeout: 8), "View All did not open Your Progress")
        let yourStats = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Your Stats'")).firstMatch
        XCTAssertTrue(yourStats.waitForExistence(timeout: 8), "Your Progress has no Your Stats door")
        yourStats.tap()
        XCTAssertTrue(app.navigationBars["Your Stats"].waitForExistence(timeout: 8), "the Your Stats door did not open it")
        Thread.sleep(forTimeInterval: 1)
        openTitleMenu(app, "Your Stats")
        let behind = menuItem(app, "Hadith")
        XCTAssertTrue(behind.waitForExistence(timeout: 5), "the menu does not list Hadith Stats")
        XCTAssertFalse(behind.isEnabled, "Hadith Stats is open behind, yet the menu offers it")
        keep("switch-greyed")
        // Away from the menu without picking.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        Thread.sleep(forTimeInterval: 1)

        // Back twice: Your Progress, then the switched page; once more leaves the Stats pages altogether.
        back(app)
        XCTAssertTrue(app.navigationBars["Your Progress"].waitForExistence(timeout: 8))
        back(app)
        XCTAssertTrue(app.navigationBars["Hadith Stats"].waitForExistence(timeout: 8), "Back did not land on the switched page")
        back(app)
        Thread.sleep(forTimeInterval: 1)
        for page in ["Quran Stats", "Qirāʾāt Stats", "Adhan Stats", "Hadith Stats", "Islam Stats", "Your Stats"] {
            XCTAssertFalse(app.navigationBars[page].exists, "\(page) was stacked instead of swapped")
        }
    }

    private func openTitleMenu(_ app: XCUIApplication, _ title: String) {
        let bar = app.navigationBars[title]
        XCTAssertTrue(bar.waitForExistence(timeout: 8), "no \(title) bar")
        let button = bar.buttons[title].firstMatch
        if button.waitForExistence(timeout: 3) {
            button.tap()
        } else {
            bar.staticTexts[title].firstMatch.tap()
        }
        Thread.sleep(forTimeInterval: 1)
    }

    /// A menu's item, whichever element the menu draws it as: the menu is drawn over everything, so its item
    /// is the last element with the label (a page's title comes before it) in the upper half of the screen
    /// that a finger can reach: the tab bar and the page behind the menu have the same words.
    private func menuItem(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        let all = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label))
        _ = all.firstMatch.waitForExistence(timeout: 5)
        let half = app.frame.midY
        let last = (0 ..< all.count).last { all.element(boundBy: $0).frame.midY < half && all.element(boundBy: $0).isHittable }
        return all.element(boundBy: last ?? max(0, all.count - 1))
    }

    /// `name`: the page's one word in the menu.
    private func pick(_ app: XCUIApplication, _ page: String, as name: String) {
        let item = menuItem(app, name)
        XCTAssertTrue(item.waitForExistence(timeout: 5), "the title menu does not list \(name)")
        item.tap()
        XCTAssertTrue(app.navigationBars[page].waitForExistence(timeout: 10), "picking \(page) did not open it")
        Thread.sleep(forTimeInterval: 1.5)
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
        // The page is there under the launch cover, which takes the first taps (the other UI tests wait the same).
        Thread.sleep(forTimeInterval: 8)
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
