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
                               "-launchTabIslam"]
        app.launch()
        // The capsule itself, the road a person takes.
        let capsule = app.buttons["Stats"].firstMatch
        XCTAssertTrue(capsule.waitForExistence(timeout: 30), "the Islam tab has no Stats capsule")
        // The fourth of the row, past its edge until the Tutorial and Need a Hand? have been used. By frame:
        // asking a button past the edge whether it can be tapped fails the test.
        if capsule.frame.midX > app.frame.maxX - 40 {
            app.buttons["About"].firstMatch.swipeLeft()
            // The row springs back from its end for about a second, and a tap meanwhile only stops it.
            Thread.sleep(forTimeInterval: 2)
        }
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
                               "-seedBool", "showOtherQiraatReciters=1",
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
                               ] + arguments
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

/// The Credits page's doors (2026-12-29), the hold on an app's icon, and the card that explains a reciter's limits.
final class CreditsDoorsTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad {
            throw XCTSkip("the phone's stack; iPad and Mac open the page in a column")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-travelAutomatic", "0",
                               "-travelTurnOnAutomatic", "0", "-travelTurnOffAutomatic", "0"] + arguments
        app.launch()
        return app
    }

    private func keep(_ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func reach(_ element: XCUIElement, in app: XCUIApplication, swipes: Int) {
        for _ in 0 ..< swipes where !(element.exists && element.isHittable && element.frame.midY < app.frame.maxY - 190) {
            app.swipeUp(velocity: .slow)
            Thread.sleep(forTimeInterval: 1)
        }
    }

    func testEveryKindOfDoorAndTheSearch() {
        let app = launch(["-launchTabSettings", "-settingsOpen", "credits"])
        let home = app.navigationBars["Credits"]
        XCTAssertTrue(home.waitForExistence(timeout: 40), "Credits did not open")
        Thread.sleep(forTimeInterval: 6)
        keep("credits-home")

        for (door, title) in [("Adhan and Alert Sounds", "Adhan and Alert Sounds"), ("Fonts", "Fonts"), ("Musnad Aḥmad", "Musnad Aḥmad"),
                              ("The Story", "The Story"), ("Apps and Discord Bots", "Apps and Discord Bots")] {
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", door)).firstMatch
            reach(row, in: app, swipes: 8)
            if door == "Musnad Aḥmad" || door == "The Story" { keep("credits-home at \(door)") }
            XCTAssertTrue(row.exists, "no door \(door)")
            row.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8), "\(door) opened nothing")
            keep("credits \(door)")
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(home.waitForExistence(timeout: 8), "Back from \(door) did not return")
        }

        let field = app.searchFields.firstMatch.exists ? app.searchFields.firstMatch : app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "no search")
        field.tap()
        field.typeText("noto")
        let result = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Noto Kufi'")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 8), "the search found no font")
        keep("credits search")
        result.press(forDuration: 1)
        let show = app.buttons["Show in Fonts"]
        XCTAssertTrue(show.waitForExistence(timeout: 5), "the result's hold has no way to its page")
        keep("credits search hold")
        show.tap()
        XCTAssertTrue(app.navigationBars["Fonts"].waitForExistence(timeout: 8), "Show in Fonts opened nothing")
        keep("credits landed")
    }

    /// The menu every tile has. It was a dialog of two copies until 2026-12-29.
    func testHoldingAnAppIconOpensItsMenu() {
        let app = launch(["-launchTabIslam"])
        let icon = app.buttons["Al-Quran"].firstMatch
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 40) || app.buttons["Islam"].firstMatch.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 8)
        for _ in 0 ..< 14 where !(icon.exists && icon.isHittable && icon.frame.midY < app.frame.maxY - 190) {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertTrue(icon.exists, "the apps are not on the page")
        Thread.sleep(forTimeInterval: 1.5)
        keep("app icons")
        icon.press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["Copy Link"].waitForExistence(timeout: 5), "the hold opened no menu")
        keep("app icon hold")
        app.buttons["Copy Link"].firstMatch.tap()
        XCTAssertEqual(app.state, .runningForeground, "the hold opened the store")
    }

    /// It only explains, so it is a card at its line, not a dialog with an OK.
    func testAReciterLimitIsExplainedOnACard() {
        let app = launch(["-launchTabSettings", "-settingsOpen", "quranRecitation"])
        let door = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Choose Reciter'")).firstMatch
        XCTAssertTrue(door.waitForExistence(timeout: 40))
        Thread.sleep(forTimeInterval: 6)
        door.tap()
        // The list opens at the chosen reciter and is long: the search goes straight to one with surahs only.
        let field = app.searchFields.firstMatch.exists ? app.searchFields.firstMatch : app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "the reciters have no search")
        field.tap()
        field.typeText("Ahmad Deban")
        let limit = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[cd] 'Surahs only'")).firstMatch
        _ = limit.waitForExistence(timeout: 8)
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(limit.exists, "no reciter has surahs only")
        limit.press(forDuration: 1.2)
        let explain = app.buttons["Reciter Type"]
        XCTAssertTrue(explain.waitForExistence(timeout: 5), "the row's menu does not explain its limit")
        explain.tap()
        Thread.sleep(forTimeInterval: 1)
        keep("reciter limit card")
        XCTAssertFalse(app.buttons["OK"].exists, "still a dialog")
    }
}

/// What the app changed by itself is asked about on a card at the city, on the Adhan tab only, and closing the
/// card is not an answer: the question waits under the countdown with the same two buttons (2026-12-30).
final class AutomaticQuestionTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad {
            throw XCTSkip("the phone's one column")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    private func launch(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // `-travelingMode` sets the mode itself, which lives with the widgets' settings and no seed reaches.
        app.launchArguments = ["-skipNotificationPrompt", "-launchTabAdhan", "-calculationAutoChanged", "0", "-travelingMode", "1",
                               "-seedClear", "automaticQuestionAside",
                               "-seedBool", "travelTurnOnAutomatic=1,travelAutomatic=0,travelingMode=1"] + arguments
        app.launch()
        return app
    }

    private func keep(_ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testClosingTheCardLeavesTheQuestionOnTheTab() {
        let app = launch()
        let keepOn = app.buttons["questionKeep"], turnOff = app.buttons["questionPutBack"]
        XCTAssertTrue(keepOn.waitForExistence(timeout: 20), "the card at the city")
        XCTAssertEqual(keepOn.frame.height, turnOff.frame.height, accuracy: 1)
        keep("1 card at the city")
        // A touch beside it, on the title.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.09)).tap()
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(turnOff.waitForExistence(timeout: 5), "the question waits on the tab")
        keep("2 waiting on the tab")
        XCTAssertEqual(app.buttons.matching(identifier: "questionPutBack").count, 1, "the card has gone, the row is there")
        turnOff.tap()
        XCTAssertTrue(turnOff.waitForNonExistence(timeout: 5), "answered")
        keep("3 answered")
    }

    func testKeepOnAnswersIt() {
        let app = launch()
        let keepOn = app.buttons["questionKeep"]
        XCTAssertTrue(keepOn.waitForExistence(timeout: 20))
        keepOn.tap()
        XCTAssertTrue(keepOn.waitForNonExistence(timeout: 5))
        keep("4 kept")
    }

    /// At a large accessibility text size the two answers can still be reached: the card ran off the screen
    /// with both of them on it (2026-12-30).
    func testBothAnswersAreReachedAtLargeText() {
        let app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])
        let keepOn = app.buttons["questionKeep"], turnOff = app.buttons["questionPutBack"]
        XCTAssertTrue(keepOn.waitForExistence(timeout: 20))
        if !turnOff.isHittable {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.75))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.4)))
            Thread.sleep(forTimeInterval: 1)
        }
        keep("6 large text")
        XCTAssertTrue(keepOn.exists, "the drag closed the card")
        XCTAssertTrue(turnOff.isHittable, "Turn Off cannot be reached")
        XCTAssertLessThan(turnOff.frame.maxY, app.frame.maxY)
    }

    /// The same card at the switch that caused it, in Settings.
    func testTheSwitchInSettingsAsksAtItself() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-launchTabSettings", "-settingsOpen", "travelingMode",
                               "-calculationAutoChanged", "0", "-travelingMode", "0", "-seedClear", "automaticQuestionAside",
                               "-seedBool", "travelTurnOnAutomatic=0,travelTurnOffAutomatic=0,travelAutomatic=0"]
        app.launch()
        let automatic = app.switches.matching(NSPredicate(format: "label CONTAINS 'Automatic Traveling Mode'")).firstMatch
        XCTAssertTrue(automatic.waitForExistence(timeout: 30))
        let place = automatic.frame
        automatic.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        let keepOn = app.buttons["questionKeep"]
        guard keepOn.waitForExistence(timeout: 10) else { throw XCTSkip("this simulator is at its home city") }
        keep("5 in Settings")
        XCTAssertLessThan(abs(keepOn.frame.midY - place.midY), 320, "the card does not stand at the switch")
        keepOn.tap()
        XCTAssertTrue(keepOn.waitForNonExistence(timeout: 5))
    }
}

/// Taking a bookmark off from the ayah's own sheet asks on a card at the tile that was tapped. Raised without a
/// place to point at, iOS 26 drew the same question as an alert (Abu, 2026-12-30).
final class RemovalQuestionTests: XCTestCase {
    func testTheQuestionStandsAtTheTileThatAsked() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad { throw XCTSkip("the phone's sheet") }
        MonkeyTests.skipQuiescenceWait()
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-launchTabQuran", "-quranListMode", "-lastRead", "112:1", "-openRowSheet", "actions",
                               "-displayQiraah", "", "-travelingMode", "0", "-travelAutomatic", "0", "-travelTurnOnAutomatic", "0",
                               "-seedBool", "THEfirstLaunch=0"]
        app.launch()
        let mark = app.buttons.matching(NSPredicate(format: "label IN {'Bookmark', 'Bookmark Ayah', 'Bookmark Āyah'}")).firstMatch
        let marked = app.buttons.matching(NSPredicate(format: "label IN {'Unbookmark', 'Unbookmark Ayah', 'Unbookmark Āyah', 'Bookmarked'}")).firstMatch
        let title = app.navigationBars.containing(NSPredicate(format: "label CONTAINS '112:1' OR identifier CONTAINS '112:1'")).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 30) || app.staticTexts["Saheeh International"].exists, "the ayah's sheet did not open")
        // The tiles stand under the ayah's text and the row that plays it.
        for _ in 0..<4 where !(mark.exists && mark.isHittable) && !(marked.exists && marked.isHittable) {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertTrue(mark.exists || marked.exists, "the ayah's sheet has no bookmark tile")
        if !marked.exists { mark.tap() }
        XCTAssertTrue(marked.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1.5)
        let tile = marked.frame
        marked.tap()
        let remove = app.buttons["Remove Bookmark"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "nothing asked")
        Thread.sleep(forTimeInterval: 1)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "the question at the tile"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertLessThan(abs(remove.frame.midY - tile.midY), 240, "the question does not stand at the tile")
        // The alert it used to be stood mid-screen, near enough to pass the line above, with a Cancel on it.
        if #available(iOS 26.0, *) { XCTAssertFalse(app.buttons["Cancel"].exists, "drawn as an alert") }
        remove.tap()
        XCTAssertTrue(remove.waitForNonExistence(timeout: 5))
    }
}

/// The Tasbih Counter's card gives the list its room while the list is read, and still counts (2026-12-30).
final class TasbihCardTests: XCTestCase {
    private func keep(_ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTheCardSlimsWhileTheListIsRead() throws {
        continueAfterFailure = false
        guard #available(iOS 18.0, *) else { throw XCTSkip("the card stays whole before iOS 18") }
        MonkeyTests.skipQuiescenceWait()
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-launchTabIslam", "-islamDestination", "tasbihCounter",
                               "-travelTurnOnAutomatic", "0", "-calculationAutoChanged", "0", "-seedBool", "THEfirstLaunch=0"]
        app.launch()
        let count = app.buttons["Count"].firstMatch, whole = app.buttons["Show More"].firstMatch
        XCTAssertTrue(count.waitForExistence(timeout: 30))
        XCTAssertFalse(whole.exists, "whole at the top of the page")
        keep("1 whole")
        // On the list, above the card: a swipe on the whole screen starts on the card, which does not scroll.
        // More than once: on a busy Mac the launch cover is still over the page at the first swipe.
        for _ in 0..<5 where !whole.exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.18)))
            _ = whole.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(whole.exists, "still whole after a scroll")
        keep("2 slim")
        let laps = app.staticTexts.matching(NSPredicate(format: "label MATCHES '[0-9]+ / [0-9]+'")).firstMatch
        let before = laps.label
        count.tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertNotEqual(laps.label, before, "Count on the slim bar did not count")
        XCTAssertTrue(whole.exists, "counting brought the whole card back")
        whole.tap()
        XCTAssertTrue(whole.waitForNonExistence(timeout: 5), "the chevron did not bring the card back")
        keep("3 whole again")
    }
}

/// A tip says one sentence, and the rest opens under it (2026-12-30).
final class TipRowTests: XCTestCase {
    func testTheRestOfATipOpensUnderIt() {
        continueAfterFailure = false
        MonkeyTests.skipQuiescenceWait()
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-launchTabSettings", "-settingsOpen", "tipsQuran",
                               "-travelTurnOnAutomatic", "0", "-calculationAutoChanged", "0", "-seedBool", "THEfirstLaunch=0"]
        app.launch()
        let more = app.buttons["Show More"].firstMatch, less = app.buttons["Show Less"].firstMatch
        for _ in 0..<4 where !more.waitForExistence(timeout: 8) { app.swipeUp() }
        XCTAssertTrue(more.exists, "no tip has more to say")
        XCTAssertFalse(less.exists)
        more.tap()
        XCTAssertTrue(less.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "a tip opened"
        shot.lifetime = .keepAlways
        add(shot)
        less.tap()
        XCTAssertTrue(less.waitForNonExistence(timeout: 5))
    }
}
