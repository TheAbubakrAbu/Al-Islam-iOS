import XCTest

/// Simple Mode end to end (docs/Simple Mode Guide.md): what moved into a tab's ⋯ More menu or its
/// capsules under the summary (2026-11-24) is really there and really opens, the ayah menu keeps to its
/// five actions, and the splash can choose it.
/// Since 2026-10-11 the More menu leads every tab in BOTH modes (Abu: "always have the top left button
/// just be a more button"), so the Full Mode tests here check the same menus with the switch off.
/// Every launch seeds the switch, and `tearDown` puts it back off for whatever runs next on this
/// simulator (a seed persists in the app's defaults).
final class SimpleModeUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad {
            throw XCTSkip("the phone's tab stacks; iPad and Mac open these screens in columns")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    override func tearDown() {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-seedBool", "simpleMode=0,THEfirstLaunch=0,hadithGridMode=1,quranSearchHelpRemoved=0,quranSearchHelpCollapsed=0,travelAutomatic=1"]
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 20)
        app.terminate()
        super.tearDown()
    }

    /// The welcome's permissions page: Skip, which stands whatever was answered (its one button reads
    /// Allow Location, Allow Notifications, then Continue).
    private func leavePermissionsPage(_ app: XCUIApplication) {
        let skip = app.buttons["welcomeSkip"]
        let proceed = app.buttons["Continue"]
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            if skip.exists, skip.isHittable { skip.tap(); return }
            if proceed.exists, proceed.isEnabled, proceed.isHittable { proceed.tap(); return }
            Thread.sleep(forTimeInterval: 0.3)
        }
        XCTFail("the permissions page offered neither Skip nor an enabled Continue")
    }

    /// The welcome's very last page asks nothing: its one button ends the welcome.
    private func leaveFeaturesPage(_ app: XCUIApplication) {
        XCTAssertTrue(app.staticTexts["What makes Al-Islam special"].waitForExistence(timeout: 8), "the welcome does not end on its features")
        XCTAssertFalse(app.buttons["welcomeSkip"].exists && app.buttons["welcomeSkip"].isHittable, "a page that asks nothing has a Skip")
        Thread.sleep(forTimeInterval: 0.8)
        app.buttons["Start Exploring"].tap()
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        // Traveling Mode never turns itself on here: a simulator placed far from its stored home drops the "Traveling
        // Mode On" banner over the bar at every launch, on the button being tapped (2026-12-27: five tests at once).
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-travelAutomatic", "0",
                               "-travelTurnOnAutomatic", "0", "-travelTurnOffAutomatic", "0"] + arguments
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        // The launch cover sits over the tabs for its first seconds: a toolbar button already exists
        // under it, and a tap there lands on the cover (the first run tapped More at 7 s and no menu
        // opened). SurahSwapTests waits the same 8 s.
        Thread.sleep(forTimeInterval: 8)
        // A banner that leaves while a tap looks for what is in its way fails the whole test ("No matches found for
        // ... BannerNotification", twice on 2026-12-28), so it is gone before the first tap.
        _ = notificationBanner.waitForNonExistence(timeout: 10)
        return app
    }

    /// Opens the tab's ⋯ More menu and waits for one of `items` to show. Up to three tries: a system
    /// notification banner (the app's own prayer alerts, which this simulator's clock and city make
    /// frequent) can drop over the toolbar at the moment of the tap and eat it. XCUITest checks for
    /// interrupting elements BEFORE it taps, so a banner arriving in the next fraction of a second goes
    /// unseen (2026-10-11: the Adhan test caught one in the act, "Found 1 interrupting element:
    /// NotificationShortLookView"; the Settings test failed the same way twice with nothing logged).
    /// A retry first swipes any banner away.
    @discardableResult
    private func openMoreMenu(_ app: XCUIApplication, expecting items: [String], timeout: TimeInterval = 4) -> Bool {
        let more = app.buttons["tabMoreMenu"]
        for attempt in 0..<3 {
            if attempt > 0 {
                dismissNotificationBanners()
                Thread.sleep(forTimeInterval: 1)
            }
            more.tap()
            if items.contains(where: { app.buttons[$0].waitForExistence(timeout: timeout) }) { return true }
        }
        return false
    }

    private var notificationBanner: XCUIElement {
        XCUIApplication(bundleIdentifier: "com.apple.springboard").descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'NotificationShortLookView'")).firstMatch
    }

    /// Swipes away a notification banner standing over the app, if one is up.
    private func dismissNotificationBanners() {
        if notificationBanner.exists { notificationBanner.swipeUp() }
    }

    /// The Quran tab's doors are capsules under YOUR SUMMARY since 2026-11-24 (Abu: "put it in summary
    /// underneath the bottom as a bunch of capsule buttons ... so the top left ellipses has as little
    /// options as possible"). The ⋯ menu holds a random surah and a random ayah in both modes, beside how the tab is
    /// shown; Today left it on 2026-12-29 (Abu: "Get rid of today in top left three buttons").
    func testQuranMoreMenuHoldsTheMovedDoors() {
        let app = launch(["-launchTabQuran", "-seedBool", "simpleMode=1,quranPageMode=0"])
        let more = app.buttons["tabMoreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 15), "no More menu on the Quran tab in Simple Mode")
        XCTAssertTrue(app.buttons["History"].waitForExistence(timeout: 5), "no History capsule on the Quran tab in Simple Mode")
        XCTAssertFalse(app.buttons["Random Sūrah"].exists, "the page still has a Random Surah button")
        XCTAssertTrue(openMoreMenu(app, expecting: ["Random Sūrah"]), "the Quran More menu did not open")
        XCTAssertTrue(app.buttons["Random Āyah"].exists, "the More menu has no Random Ayah")
        for layout in ["Pages", "Printed PDF"] {
            XCTAssertTrue(app.buttons[layout].exists, "the More menu's Read Surahs As has no \(layout)")
        }
        XCTAssertTrue(app.buttons["Grid"].exists, "the More menu has no grid switch")
        for gone in ["Explore", "Open a Random Sūrah", "Today"] {
            XCTAssertFalse(app.buttons[gone].exists, "the More menu still has \(gone)")
        }
    }

    /// Full Mode: the doors are capsules under the summary (the planner among them), and the ⋯ menu is
    /// the help, a random surah or ayah under it, and how the tab is shown: the reading mode and the grid, which were toolbar
    /// buttons until 2026-10-11.
    func testQuranMoreMenuLeadsInFullMode() throws {
        let app = launch(["-launchTabQuran", "-seedBool", "simpleMode=0,quranPageMode=0"])
        let more = app.buttons["tabMoreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 15), "no More menu on the Quran tab in Full Mode")
        XCTAssertFalse(app.buttons["Read sūrahs as pages"].exists, "Full Mode still shows the reading-mode button")
        for door in ["History", "Topics", "Planner"] {
            XCTAssertTrue(app.buttons[door].waitForExistence(timeout: 5), "no \(door) capsule under YOUR SUMMARY in Full Mode")
        }
        XCTAssertFalse(app.buttons["Today"].exists, "the page still has a Today pill")
        XCTAssertTrue(openMoreMenu(app, expecting: ["Grid", "Random Sūrah", "Random Āyah"]), "the Quran More menu did not open in Full Mode")
        XCTAssertFalse(app.buttons["Today"].exists, "the Full Mode More menu still has Today")
        // The page has a Tutorial capsule too, further down: the menu's is the upper one.
        let help = app.buttons.matching(identifier: "Tutorial").allElementsBoundByIndex.map(\.frame.maxY).min()
        XCTAssertLessThan(try XCTUnwrap(help), app.buttons["Random Sūrah"].frame.minY, "the random rows are not under the help")
        for layout in ["Pages", "Printed PDF"] {
            XCTAssertTrue(app.buttons[layout].exists, "the Full Mode More menu's Read Surahs As has no \(layout)")
        }
        XCTAssertTrue(app.buttons["Grid"].exists, "the Full Mode More menu has no grid switch")
        for gone in ["Explore", "Open a Random Sūrah"] {
            XCTAssertFalse(app.buttons[gone].exists, "the Full Mode More menu still has \(gone)")
        }
    }

    /// YOUR SUMMARY is one row per item, every one the same shape and all of each on the page: a tap opens it, its own ▶
    /// plays it, and the hold has the rest (Abu, 2026-12-24: "the play and open buttons it's just all horrible. Start
    /// from scratch"). Continue Reading leads; what was listened to follows; the Ayah of the Day closes with its verse.
    func testQuranSummaryIsRowsThatOpen() {
        let app = launch(["-launchTabQuran", "-lastRead", "2:255",
                          "-seedBool", "simpleMode=0,quranPageMode=0,THEfirstLaunch=0,saveLastReadAyah=1,showAyahOfTheDay=1",
                          "-seedString", "ayahOfTheDayHiddenDate=none"])
        let daily = app.buttons["summaryLine.ayahOfTheDay"], lastRead = app.buttons["summaryLine.reading"]
        XCTAssertTrue(lastRead.waitForExistence(timeout: 15), "no Continue Reading in YOUR SUMMARY")
        XCTAssertTrue(daily.exists, "no Ayah of the Day in YOUR SUMMARY")
        XCTAssertTrue(lastRead.label.contains("Al-Baqarah 2:255"), "Continue Reading does not name its ayah: \(lastRead.label)")
        XCTAssertLessThan(lastRead.frame.maxY, daily.frame.minY, "Continue Reading does not lead the summary")
        XCTAssertEqual(lastRead.frame.width, daily.frame.width, accuracy: 1, "the rows are not one width")
        XCTAssertGreaterThan(lastRead.frame.width, app.frame.width * 0.75, "a summary row is not the screen's width")

        // Every row has its ▶ from the start, in one column, on the row's first line.
        var middles: [CGFloat] = []
        for (kind, row) in [("reading", lastRead), ("ayahOfTheDay", daily)] {
            let play = app.buttons["summaryPlay.\(kind)"]
            XCTAssertTrue(play.exists, "\(kind) has no ▶")
            XCTAssertGreaterThanOrEqual(play.frame.height, 44, "\(kind)'s ▶ is under 44 pt to touch")
            XCTAssertLessThan(play.frame.midY, row.frame.minY + 60, "\(kind)'s ▶ is not on its first line")
            middles.append(play.frame.midX)
        }
        XCTAssertEqual(middles[0], middles[1], accuracy: 1, "the ▶s are not in one column")
        XCTAssertFalse(app.buttons["summaryMore"].exists, "a row still has a ⋯")
        attachScreenshot("Summary")

        // The hold has the rest.
        daily.press(forDuration: 1)
        XCTAssertTrue(app.buttons["Hide for Today"].waitForExistence(timeout: 5), "the hold on the Ayah of the Day has no menu")
        attachScreenshot("Summary, hold")
        // Below the menu and the row it lifts: a tap up by the status bar left the menu open, and the next one hid the row.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.93)).tap()
        XCTAssertTrue(app.buttons["Hide for Today"].waitForNonExistence(timeout: 5), "a tap outside left the menu open")
        Thread.sleep(forTimeInterval: 1)

        lastRead.tap()
        let opened = app.staticTexts["2:255"].waitForExistence(timeout: 10)
        if !opened { attachScreenshot("Summary row tap") }
        XCTAssertTrue(opened, "one tap did not open the ayah last read")
    }

    /// The sort is the pill beside SURAHS, in both modes, and nowhere else: not a row at the bottom (its home
    /// from 2026-12-13 to 2026-12-22) and not in the ⋯ menu. It says the order it is in, and its menu changes
    /// it (Abu, 2026-12-22: "is there still asc and desc?").
    func testQuranSortIsThePillBesideSurahsInBothModes() {
        for simple in [1, 0] {
            let app = launch(["-launchTabQuran", "-seedBool", "simpleMode=\(simple),quranPageMode=0",
                              "-seedString", "quranSortMode=surah,quranSortDirection=ascending"])
            XCTAssertTrue(app.buttons["tabMoreMenu"].waitForExistence(timeout: 15),
                          "no More menu on the Quran tab (simpleMode=\(simple))")
            let sort = app.buttons["Sort"]
            // Under the summary, which is a screen tall once something was read and listened to.
            sort.scrollIntoViewIfNeeded(in: app)
            let found = sort.exists
            if !found { attachScreenshot("Quran sort pill, simpleMode=\(simple)") }
            XCTAssertTrue(found, "no sort beside SURAHS (simpleMode=\(simple))")
            // The Bookmarks section, there once an ayah is bookmarked, has an Asc and Desc row of its own.
            XCTAssertFalse(app.buttons["Asc"].exists && !app.staticTexts["BOOKMARKS"].exists,
                           "the sort row is still at the bottom (simpleMode=\(simple))")
            guard found else { app.terminate(); continue }
            XCTAssertTrue((sort.value as? String)?.hasSuffix("Ascending") == true, "the sort does not say its order: \(String(describing: sort.value))")
            sort.tap()
            // The pill behind the open menu can answer to the same name, so the one a finger can reach.
            let rows = app.buttons.matching(NSPredicate(format: "label == 'Descending'"))
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "the sort menu has no Descending (simpleMode=\(simple))")
            (rows.allElementsBoundByIndex.first(where: { $0.isHittable }) ?? rows.firstMatch).tap()
            let flipped = expectation(for: NSPredicate(format: "value ENDSWITH 'Descending'"), evaluatedWith: sort)
            wait(for: [flipped], timeout: 5)
            app.terminate()
        }
    }

    /// The Islam tab has no Today pill in Simple (the card pills hide), so its ⋯ menu carries a Today item
    /// there, and it pushes the Daily Hub (Simple Mode v2, Task 9). In Full the TODAY section's header
    /// carries the door (Show All, 2026-11-29; the section's last row for two days before that, the
    /// Reminder of the Day's pill before it), and the menu leaves it out.
    func testIslamMoreMenuHasToday() {
        let app = launch(["-launchTabIslam", "-seedBool", "simpleMode=1"])
        XCTAssertTrue(app.buttons["tabMoreMenu"].waitForExistence(timeout: 15), "no More menu on the Islam tab in Simple Mode")
        XCTAssertTrue(openMoreMenu(app, expecting: ["Today"]), "the Islam More menu has no Today in Simple Mode")
        app.buttons["Today"].tap()
        let landed = app.navigationBars.matching(NSPredicate(format: "identifier CONTAINS[c] 'Today'")).firstMatch
        let heading = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'ĀYAH OF THE DAY' OR label CONTAINS[c] 'Today'")).firstMatch
        XCTAssertTrue(landed.waitForExistence(timeout: 8) || heading.waitForExistence(timeout: 8),
                      "Today did not open the Daily Hub")
    }

    /// The Simple Mode page is the live catalog of what Simple hides and where each thing went (Simple
    /// Mode v2, Task 11): the switch, then one section per surface in the catalog's order, each trim's
    /// title over its door, in both modes, and no row back to itself. The root's GENERAL section
    /// carries the Simple Mode row that pushes it, on the list root and on the grid root (2026-12-13:
    /// the switch moved onto the page, and the root's What Moves Where row went with it).
    func testSimpleModePageListsTheCatalog() {
        let door = NSPredicate(format: "label BEGINSWITH 'What Moves Where'")
        let rootDoor = NSPredicate(format: "label BEGINSWITH 'Simple Mode'")
        for simple in [1, 0] {
            let app = launch(["-launchTabSettings", "-settingsOpen", "simpleMode", "-seedBool", "simpleMode=\(simple)"])
            XCTAssertTrue(app.staticTexts["EVERY TAB"].waitForExistence(timeout: 15),
                          "the Simple Mode page has no EVERY TAB section (simpleMode=\(simple))")
            XCTAssertTrue(app.switches.matching(rootDoor).firstMatch.exists, "the Simple Mode page lost its switch (simpleMode=\(simple))")
            XCTAssertFalse(app.buttons.matching(door).firstMatch.exists,
                           "the Simple Mode page links to itself (simpleMode=\(simple))")
            // The Adhan section's first row, under the eight of EVERY TAB: at most three swipes down.
            let row = app.staticTexts["The Optional Times pill"]
            var swipes = 0
            while !row.exists, swipes < 3 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(row.waitForExistence(timeout: 3), "no Optional Times row after \(swipes) swipes (simpleMode=\(simple))")
            XCTAssertTrue(app.staticTexts["ADHAN"].exists, "the Optional Times row has no ADHAN header (simpleMode=\(simple))")
            XCTAssertTrue(app.staticTexts["Settings › Prayer Settings › Optional Prayers"].exists,
                          "the Optional Times row does not say where it went (simpleMode=\(simple))")
            attachScreenshot("simple-mode-page-\(simple)")

            // Down the rest of the page: every surface's header, the last trim with its door, then the
            // footer. A header is checked as the swipes pass it, since a List drops what scrolls away.
            let headers = ["QURAN TAB", "LIST READER", "PAGE READER", "PLAY MENUS", "HADITH TAB", "HADITH BOOK",
                           "ISLAM TAB", "ISLAM DESTINATIONS", "SETTINGS"]
            let footer = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Turning Simple Mode on also turns off'")).firstMatch
            var seen: Set<String> = []
            var more = 0
            repeat {
                for header in headers where !seen.contains(header) && app.staticTexts[header].exists {
                    seen.insert(header)
                }
                if footer.exists { break }
                app.swipeUp()
                more += 1
            } while more < 15
            for header in headers where !seen.contains(header) && app.staticTexts[header].exists {
                seen.insert(header)
            }
            XCTAssertEqual(seen, Set(headers), "headers missing from the page: \(Set(headers).subtracting(seen)) (simpleMode=\(simple))")
            XCTAssertTrue(footer.exists, "no footer after \(more) more swipes (simpleMode=\(simple))")
            XCTAssertTrue(app.staticTexts["NEED A HAND? on the settings pages"].exists,
                          "the last trim is missing (simpleMode=\(simple))")
            XCTAssertTrue(app.staticTexts["Dropped: the tab sections it controls are hidden too"].exists,
                          "the last trim does not say where it went (simpleMode=\(simple))")
            attachScreenshot("simple-mode-page-foot-\(simple)")
            app.terminate()
        }

        for grid in [0, 1] {
            let app = launch(["-launchTabSettings", "-seedBool", "simpleMode=1,gridModeSettingsRaw=\(grid)"])
            XCTAssertTrue(app.staticTexts["GENERAL"].waitForExistence(timeout: 15) || app.navigationBars["Settings"].exists,
                          "the Settings tab did not show its root (grid=\(grid))")
            let row = app.buttons.matching(rootDoor).firstMatch
            row.scrollIntoViewIfNeeded(in: app)
            XCTAssertTrue(row.exists, "the root's GENERAL section has no Simple Mode row (grid=\(grid))")
            // The floating search bar's inset spans the foot of the screen and takes a tap there: on
            // the grid root the row lands at 748 of 874 points, under it, and the first run's tap
            // opened nothing. A slow drag, held at its end so nothing coasts, lifts the row clear.
            if row.frame.maxY > app.frame.height * 0.75 {
                let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
                from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
                row.waitUntilStill()
            }
            attachScreenshot("simple-mode-root-row-grid\(grid)")
            row.tap()
            XCTAssertTrue(app.staticTexts["EVERY TAB"].waitForExistence(timeout: 8),
                          "the Simple Mode row did not open the Simple Mode page (grid=\(grid))")
            app.terminate()
        }
    }

    /// Rule 9 through the real switch: the Settings root's Simple Mode toggle writes through
    /// `$settings.simpleMode`, and that binding must run the property's `didSet`, which folds every
    /// screen's Show Advanced Settings off. A `-seedBool` writes the key directly and folds nothing, so
    /// the control launch (the seed, no tap) still shows the switch on; after one tap on Simple Mode a
    /// fresh launch shows it off, with the caption naming Simple Mode as the reason.
    func testSimpleModeSwitchFoldsAdvanced() {
        let seed = "advancedSettings_prayerCalculation=1,simpleMode=0,gridModeSettingsRaw=1"
        // A switch's label is its title then its caption ("Choose Automatically, Picks the method..."),
        // so it is matched by its start; it sits at the foot of a long page, so the list scrolls to it.
        let advancedSwitch: (XCUIApplication) -> XCUIElement = { app in
            _ = app.navigationBars["Prayer Calculation"].waitForExistence(timeout: 15)
            let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Show Advanced Settings'")).firstMatch
            toggle.scrollIntoViewIfNeeded(in: app, tries: 12)
            return toggle
        }

        // The control: seeded on, nothing tapped, the Prayer Calculation page's switch reads on.
        var app = launch(["-launchTabSettings", "-settingsOpen", "prayerCalculation", "-seedBool", seed])
        XCTAssertTrue(advancedSwitch(app).waitForExistence(timeout: 15), "the Prayer Calculation page has no ADVANCED switch (control)")
        XCTAssertEqual(advancedSwitch(app).value as? String, "1", "the seed alone did not leave Show Advanced Settings on")
        attachScreenshot("advanced-fold-control")
        app.terminate()

        // The same seed, then one tap on the Simple Mode page's switch (the root's Simple Mode row
        // pushes that page since 2026-12-13; the switch is no longer on the root). Matched by its
        // start: a switch's label can carry its caption after the title.
        app = launch(["-launchTabSettings", "-settingsOpen", "simpleMode", "-seedBool", seed])
        let simple = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Simple Mode'")).firstMatch
        XCTAssertTrue(simple.waitForExistence(timeout: 15), "the Simple Mode page has no Simple Mode switch")
        simple.scrollIntoViewIfNeeded(in: app)
        // The floating search bar's inset takes a tap at the foot of the screen (see the What Moves
        // Where row above): lift the switch clear first.
        if simple.frame.maxY > app.frame.height * 0.7 {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
            from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
            simple.waitUntilStill()
        }
        XCTAssertEqual(simple.value as? String, "0", "the seed did not leave Simple Mode off")
        // A SwiftUI Toggle's row is one element, label and all; the tap has to land on the switch.
        let knob = simple.switches.firstMatch
        if knob.exists {
            knob.tap()
        } else {
            simple.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: -32, dy: 0)).tap()
        }
        let turnedOn = NSPredicate(format: "value == '1'")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: turnedOn, object: simple)], timeout: 5), .completed,
                       "the tap did not turn Simple Mode on")
        attachScreenshot("advanced-fold-tapped")
        // The writes reach the defaults daemon before the next launch kills this one.
        Thread.sleep(forTimeInterval: 2)
        app.terminate()

        // No seed this time: whatever the tap wrote is what the page reads.
        app = launch(["-launchTabSettings", "-settingsOpen", "prayerCalculation"])
        XCTAssertTrue(advancedSwitch(app).waitForExistence(timeout: 15), "the Prayer Calculation page has no ADVANCED switch (after the tap)")
        XCTAssertEqual(advancedSwitch(app).value as? String, "0",
                       "turning Simple Mode on with its switch did not fold Show Advanced Settings (rule 9)")
        let caption = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Also here, with this on:' AND label ENDSWITH 'Simple Mode turned this off; turn it on to see every option here.'")).firstMatch
        XCTAssertTrue(caption.exists, "the ADVANCED caption does not keep its list and add the Simple Mode sentence")
        attachScreenshot("advanced-fold-after")
    }

    /// The Adhan tab, in Full Mode: the two calendars are capsules under the location (Abu, 2026-12-01:
    /// "for adhan add the other two buttons from the top left"), and the More menu keeps the prayer
    /// list's layout, which left the PRAYER TIMES header for it (Abu, 2026-10-11: "for prayer have it
    /// contain a menu to switch between tiles and grid and whatnot and remove it from where it was
    /// originally").
    func testAdhanCalendarCapsulesAndTheLayoutMenu() {
        // `travelAutomatic` off, and the two persisted "ask me" flags cleared: this simulator's
        // location is far from its saved home, and the "Traveling Mode On" card the automatic check
        // raises closed the open menu under the test (2026-10-11, caught on the recording between Grid
        // and List); a run that set the flag left the card for the next run even with the check off.
        let app = launch(["-seedBool", "simpleMode=0,travelAutomatic=0,travelTurnOnAutomatic=0,travelTurnOffAutomatic=0"])
        let more = app.buttons["tabMoreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 15), "no More menu on the Adhan tab")
        XCTAssertFalse(app.buttons["Prayer Times Calendar"].exists, "the calendar is still its own toolbar button")
        XCTAssertFalse(app.buttons["TILES"].exists || app.buttons["GRID"].exists,
                       "the PRAYER TIMES header still carries the layout picker")
        for item in ["Prayer Calendar", "Hijrī Calendar"] {
            XCTAssertTrue(app.buttons[item].waitForExistence(timeout: 5), "no \(item) capsule under the location")
        }
        // The layouts are in the menu itself since 2026-12-20, two rows of three under their caption (a submenu
        // before that). One short word each, one height (Abu, 2026-12-23: "the roundness is different and it cuts it
        // off and looks ugly"): the lit one's shape is as tall as its words.
        XCTAssertTrue(openMoreMenu(app, expecting: ["Glass"]), "the Adhan More menu has no Prayer Times Layout")
        let layouts = ["Glass", "Filled", "Grid", "List", "Columns", "Compact"].map { app.buttons[$0].firstMatch }
        for layout in layouts {
            XCTAssertTrue(layout.waitForExistence(timeout: 5), "the Prayer Times Layout rows are missing \(layout)")
            XCTAssertEqual(layout.frame.height, layouts[0].frame.height, accuracy: 1, "\(layout.label) is not the height of the others")
        }
        attachScreenshot("adhan-layout-rows")
        // Close the menu, then the capsule really opens the calendar.
        app.tap()
        let capsule = app.buttons["Prayer Calendar"]
        XCTAssertTrue(capsule.waitForExistence(timeout: 5), "the Prayer Calendar capsule is gone after the menu closed")
        capsule.tap()
        XCTAssertTrue(app.navigationBars["Prayer Calendar"].waitForExistence(timeout: 10)
                      || app.navigationBars.matching(NSPredicate(format: "identifier CONTAINS[c] 'Calendar'")).firstMatch.waitForExistence(timeout: 5),
                      "the Prayer Calendar capsule did not open the calendar")
    }

    /// The Islam tab leads with the menu too, holding the grid or list switch its trailing edge carried.
    func testIslamMoreMenuHoldsTheGridSwitch() {
        let app = launch(["-launchTabIslam", "-seedBool", "simpleMode=0"])
        let more = app.buttons["tabMoreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 15), "no More menu on the Islam tab")
        XCTAssertFalse(app.buttons["Show grid"].exists || app.buttons["Show list"].exists,
                       "the Islam tab still shows its grid button")
        XCTAssertTrue(openMoreMenu(app, expecting: ["Grid"]),
                      "the Islam More menu has no grid switch")
    }

    /// The Settings and Hadith tabs lead with the menu too, each holding its grid or list switch.
    ///
    /// Failed twice on 2026-10-11 with the tap opening nothing, then passed four times with the same
    /// code; the Adhan test then caught the cause in the act (a notification banner over the toolbar
    /// at the moment of the tap), which `openMoreMenu` now retries through.
    func testSettingsAndHadithMoreMenusHoldTheGridSwitch() {
        let app = launch(["-launchTabSettings", "-seedBool", "simpleMode=0"])
        let more = app.buttons["tabMoreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 15), "no More menu on the Settings tab")
        XCTAssertFalse(app.buttons["Show grid"].exists || app.buttons["Show list"].exists,
                       "the Settings tab still shows its grid button")
        XCTAssertTrue(openMoreMenu(app, expecting: ["Grid"]),
                      "the Settings More menu has no grid switch")
        // Close the menu, then the Hadith tab: its grid switch moved the same way.
        app.tap()
        app.tabBars.buttons["Hadith"].firstMatch.tap()
        XCTAssertTrue(more.waitForExistence(timeout: 10), "no More menu on the Hadith tab in Full Mode")
        XCTAssertFalse(app.buttons["Show grid"].exists || app.buttons["Show list"].exists,
                       "the Hadith tab still shows its grid button")
        XCTAssertTrue(app.buttons["Topics"].waitForExistence(timeout: 5), "no Topics capsule on the Hadith tab in Full Mode")
        XCTAssertTrue(openMoreMenu(app, expecting: ["Grid"]),
                      "the Hadith More menu has no grid switch in Full Mode")
    }

    /// The two doors whose hosts are easiest to lose: the Quran Planner (a buttonless planner kept
    /// mounted behind the menu, whose settle hooks stamp a finished plan, opened from its capsule under the
    /// summary) and the reading-mode switch (a confirmation hung on the menu).
    func testQuranMoreMenuOpensThePlannerAndAsksBeforeReadingAsPages() {
        let app = launch(["-launchTabQuran", "-seedBool", "simpleMode=1,quranPageMode=0"])
        let more = app.buttons["tabMoreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 15), "no More menu on the Quran tab in Simple Mode")
        let planner = app.buttons["Planner"]
        XCTAssertTrue(planner.waitForExistence(timeout: 5), "no Planner capsule under the summary")
        planner.tap()
        XCTAssertTrue(app.navigationBars["Quran Planner"].waitForExistence(timeout: 10),
                      "the Planner capsule did not open the planner")
        app.swipeDown(velocity: .fast)
        Thread.sleep(forTimeInterval: 1.5)

        XCTAssertTrue(openMoreMenu(app, expecting: ["Pages"]), "the More menu's Read Surahs As has no Pages")
        app.buttons["Pages"].tap()
        // At once: the question it used to ask went on 2026-12-29.
        let options = app.buttons["readerModeButton"]
        XCTAssertTrue(options.waitForExistence(timeout: 8), "Pages from the More menu did not open the pages")
        options.tap()
        let list = app.buttons["List"].firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5), "Reading Options has no List")
        list.tap()
        XCTAssertTrue(app.buttons["ayahActionsMenu"].firstMatch.waitForExistence(timeout: 8), "List did not open the list")
    }

    /// The Hadith tab's doors are capsules under its summary (2026-11-24), and a door there really opens
    /// its screen; the menu keeps its view item, by name.
    func testHadithMoreMenuOpensTopics() {
        let app = launch(["-launchTabHadith", "-seedBool", "simpleMode=1,hadithGridMode=0"])
        let more = app.buttons["tabMoreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 15), "no More menu on the Hadith tab in Simple Mode")
        // By NAME: before `TabMoreMenuItem`, VoiceOver (and so this query) read the grid switch as
        // "Large Grid", its symbol's name.
        XCTAssertTrue(openMoreMenu(app, expecting: ["Grid"]), "the Hadith More menu's grid button lost its name")
        app.tap()
        let topics = app.buttons["Topics"]
        XCTAssertTrue(topics.waitForExistence(timeout: 5), "no Topics capsule on the Hadith tab")
        topics.tap()
        XCTAssertTrue(app.navigationBars["Browse by Topic"].waitForExistence(timeout: 10),
                      "the Topics capsule did not open the topics screen")
    }

    /// The Islam tab folds TOOLS and ASK AI behind one row, and the row opens them.
    func testIslamMoreResourcesListsTools() {
        let app = launch(["-launchTabIslam", "-seedBool", "simpleMode=1"])
        let zakah = NSPredicate(format: "label CONTAINS[c] 'Zakāh'")
        XCTAssertFalse(app.descendants(matching: .any).matching(zakah).firstMatch.exists,
                       "Simple Mode still lists TOOLS on the Islam tab")
        let row = app.descendants(matching: .any)["moreResourcesRow"].firstMatch
        // Clear of the floating search bar, which would take the tap of a row merely "hittable" under it. The row is
        // the last on the page and rests at three quarters of the screen: asked for any higher, the page was swiped
        // into its end again and again, and the tap only stopped the bounce (2026-12-28: four runs in six).
        for _ in 0..<8 where !(row.exists && row.isHittable && row.frame.midY < app.frame.height * 0.82) {
            app.swipeUp()
            row.waitUntilStill()
        }
        XCTAssertTrue(row.exists, "no More Resources row on the Islam tab in Simple Mode")
        row.tap()
        XCTAssertTrue(app.navigationBars["More Resources"].waitForExistence(timeout: 10), "More Resources did not open")
        XCTAssertTrue(app.descendants(matching: .any).matching(zakah).firstMatch.waitForExistence(timeout: 5),
                      "More Resources does not list the Zakah Calculator")
    }

    /// Al-Islam's own questions, between About You and the permissions, each left by its Skip.
    private func skipQuestions(_ app: XCUIApplication, from first: Int = 0) {
        for title in ["Make it yours", "How do you like to read?", "The Quran, your way"].dropFirst(first) {
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5), "the welcome did not come to \(title)")
            XCTAssertTrue(app.buttons["welcomeSkip"].waitForExistence(timeout: 5), "\(title) has no Skip")
            app.buttons["welcomeSkip"].tap()
        }
    }

    /// A first launch walks the welcome's pages, and what is chosen on them is how the app then opens: Pages, chosen on
    /// How do you like to read, opens the Quran as the mushaf.
    func testWelcomeChoicesTakeEffect() {
        let app = launch(["-seedBool", "THEfirstLaunch=1,simpleMode=0,quranPageMode=0"])
        let getStarted = app.buttons["Get Started"]
        XCTAssertTrue(getStarted.waitForExistence(timeout: 15), "no splash on a first launch")
        getStarted.tap()
        XCTAssertTrue(app.staticTexts["Which describes you best?"].waitForExistence(timeout: 5),
                      "Get Started did not move to About You")
        app.buttons["welcomeSkip"].tap()
        XCTAssertTrue(app.staticTexts["Make it yours"].waitForExistence(timeout: 5), "About You did not move to the color")
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["How do you like to read?"].waitForExistence(timeout: 5), "no List or Pages page")
        let pages = app.buttons["Pages"]
        pages.tap()
        XCTAssertTrue(pages.isSelected, "Pages was not chosen")
        app.buttons["Continue"].tap()
        // Back shows the answer just given.
        XCTAssertTrue(app.staticTexts["The Quran, your way"].waitForExistence(timeout: 5), "no font and translation page")
        app.buttons["welcomeBack"].tap()
        XCTAssertTrue(app.staticTexts["How do you like to read?"].waitForExistence(timeout: 5), "Back did not go back")
        XCTAssertTrue(app.buttons["Pages"].isSelected, "the answer was lost on the way back")
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["The Quran, your way"].waitForExistence(timeout: 5), "no font and translation page")
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["Prayer times for where you are"].waitForExistence(timeout: 5),
                      "the last question did not move to the permissions page")
        leavePermissionsPage(app)
        leaveFeaturesPage(app)
        XCTAssertTrue(app.tabBars.buttons["Quran"].firstMatch.waitForExistence(timeout: 10), "the splash did not end")
        app.terminate()
        let again = launch(["-launchTabSettings", "-settingsOpen", "quran"])
        let layout = again.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[d] 'Mushaf Pages' OR value CONTAINS[d] 'Mushaf Pages'")).firstMatch
        XCTAssertTrue(layout.waitForExistence(timeout: 15), "choosing Pages in the welcome was not kept")
    }

    /// The redone welcome, for someone who has the app already (`Settings.showsWelcomeToEveryone`): once, on their own
    /// choices, and skipping all of it changes nothing.
    func testWelcomeComesBackOnce() {
        // The question about a new country's calculation method is not this test's: the simulator's place moves between tests.
        let app = launch(["-welcomeEveryone", "-calculationAutomatic", "NO",
                          "-seedBool", "THEfirstLaunch=0,simpleMode=0,quranPageMode=1,whatsNew.welcomeVersionSeen=0,calculationAutoChanged=0"])
        XCTAssertTrue(app.staticTexts["A few quick choices"].waitForExistence(timeout: 15), "the welcome did not come back")
        app.buttons["Get Started"].tap()
        let reading = app.staticTexts["How do you like to read?"]
        let deadline = Date().addingTimeInterval(25)
        while !reading.exists, Date() < deadline {
            if app.buttons["welcomeSkip"].exists, app.buttons["welcomeSkip"].isHittable { app.buttons["welcomeSkip"].tap() }
            _ = reading.waitForExistence(timeout: 1.5)
        }
        XCTAssertTrue(app.buttons["Pages"].isSelected, "the reader's own choice is not the one picked")
        let quranTab = app.tabBars.buttons["Quran"].firstMatch
        while !(quranTab.exists && quranTab.isHittable), Date() < deadline.addingTimeInterval(25) {
            for name in ["welcomeSkip", "Start Exploring"] where app.buttons[name].exists && app.buttons[name].isHittable {
                app.buttons[name].tap()
                break
            }
            Thread.sleep(forTimeInterval: 1.5)
        }
        XCTAssertTrue(quranTab.isHittable, "the welcome did not end")
        app.terminate()
        let again = launch(["-welcomeEveryone", "-calculationAutomatic", "NO"])
        XCTAssertFalse(again.staticTexts["A few quick choices"].exists, "the welcome came back a second time")
        XCTAssertTrue(again.tabBars.buttons["Quran"].firstMatch.waitForExistence(timeout: 10), "the app did not open on its tabs")
    }

    /// Every page of the welcome that asks something has a Skip of its own, and Skip moves one page on,
    /// never out of the whole walk (Abu, 2026-10-19: "have each page option have a skip button but don't
    /// have way to leave the tutorial completely"). The first page asks nothing and has Get Started
    /// alone (2026-11-05); every page after About You has Back beside its Skip (2026-12-29).
    func testEveryWelcomePageSkipsOnlyItself() {
        let app = launch(["-seedBool", "THEfirstLaunch=1,simpleMode=0,quranPageMode=0"])
        let skip = app.buttons["welcomeSkip"]
        let getStarted = app.buttons["Get Started"]
        XCTAssertTrue(getStarted.waitForExistence(timeout: 15), "no splash on a first launch")
        // Hittable, not merely there: a stage mounted under the welcome can carry a Skip of its own.
        XCTAssertFalse(skip.exists && skip.isHittable, "the first page has a Skip beside Get Started")
        getStarted.tap()
        XCTAssertTrue(app.staticTexts["Which describes you best?"].waitForExistence(timeout: 5),
                      "Get Started did not move to About You")
        XCTAssertTrue(skip.waitForExistence(timeout: 5), "About You has no Skip")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Revert'")).firstMatch.tap()
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.buttons["welcomeBack"].waitForExistence(timeout: 5), "the first question has no Back")
        skipQuestions(app)
        XCTAssertTrue(app.staticTexts["Prayer times for where you are"].waitForExistence(timeout: 5),
                      "Skip on the last question did not move to the permissions page")
        XCTAssertTrue(skip.waitForExistence(timeout: 5), "the permissions page has no Skip")
        skip.tap()
        leaveFeaturesPage(app)
        XCTAssertTrue(app.tabBars.buttons["Quran"].firstMatch.waitForExistence(timeout: 10),
                      "Start Exploring did not end the welcome")
    }

    /// Nothing asks for location over the welcome's first pages; the permissions page asks when its
    /// button, reading Allow Location, is tapped, and nothing rises over the Adhan tab when the welcome
    /// ends (the tab asks from its own cards, never with a prompt or a sheet of its own).
    func testLocationPromptWaitsForTheWelcome() {
        let app = XCUIApplication()
        app.resetAuthorizationStatus(for: .location)
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0",
                               "-seedBool", "THEfirstLaunch=1,simpleMode=0"]
        app.launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let getStarted = app.buttons["Get Started"]
        XCTAssertTrue(getStarted.waitForExistence(timeout: 20), "no splash on a first launch")
        Thread.sleep(forTimeInterval: 2)
        XCTAssertFalse(springboard.alerts.firstMatch.exists, "a system prompt stands over the welcome")
        getStarted.tap()
        XCTAssertTrue(app.buttons["welcomeSkip"].waitForExistence(timeout: 5), "no About You page")
        app.buttons["welcomeSkip"].tap()
        skipQuestions(app)
        let allowLocation = app.buttons["permissionsAllowLocation"]
        XCTAssertTrue(allowLocation.waitForExistence(timeout: 5), "no Allow Location button on the permissions page")
        XCTAssertFalse(springboard.alerts.firstMatch.exists, "a system prompt rose before Allow Location was tapped")
        allowLocation.tap()
        let prompt = springboard.alerts.firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 15), "Allow Location did not ask")
        let allow = prompt.buttons["Allow While Using App"]
        if allow.exists { allow.tap() } else { prompt.buttons.firstMatch.tap() }
        // On a busy Mac the prompt outlives its tap, and XCTest answers one it meets on the way to Skip with Don't Allow.
        if !prompt.waitForNonExistence(timeout: 10), allow.exists { allow.tap() }
        XCTAssertTrue(prompt.waitForNonExistence(timeout: 10), "the prompt did not close")
        leavePermissionsPage(app)
        leaveFeaturesPage(app)
        XCTAssertTrue(app.tabBars.buttons["Quran"].firstMatch.waitForExistence(timeout: 10), "the splash did not end")
        Thread.sleep(forTimeInterval: 3)
        XCTAssertFalse(springboard.alerts.firstMatch.exists, "the tab asked again right after the welcome")
        XCTAssertFalse(app.buttons["adhanAllowLocation"].exists, "the tab offers a permission that was just given")
    }

    /// A skipped location is asked for in the app itself (Abu, 2026-11-05: "if location or notification
    /// is not given then have it be in the actual app to give it"): the Adhan tab raises no prompt of
    /// its own, shows Turn On Location where the prayer times would be, and its button asks.
    func testAdhanTabOffersASkippedLocation() {
        let app = XCUIApplication()
        app.resetAuthorizationStatus(for: .location)
        // Never Ask Again off: a simulator whose card was put away with its X (over times from a stored
        // place) would show none.
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-travelAutomatic", "0",
                               "-travelTurnOnAutomatic", "0", "-travelTurnOffAutomatic", "0",
                               "-seedBool", "THEfirstLaunch=0,simpleMode=0,locationNeverAskAgain=0"]
        app.launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allowLocation = app.buttons["adhanAllowLocation"]
        XCTAssertTrue(allowLocation.waitForExistence(timeout: 20), "no Turn On Location card on the Adhan tab")
        // Past the launch cover, which takes the taps of its first seconds.
        Thread.sleep(forTimeInterval: 8)
        XCTAssertFalse(springboard.alerts.firstMatch.exists, "the tab raised a system prompt on its own")
        allowLocation.tap()
        let prompt = springboard.alerts.firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 15), "Allow Location on the tab did not ask")
        let allow = prompt.buttons["Allow While Using App"]
        if allow.exists { allow.tap() } else { prompt.buttons.firstMatch.tap() }
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: allowLocation)
        waitForExpectations(timeout: 15)
    }

    /// A folded Quick Search Help can be put away for good, after asking (Abu, 2026-10-10: "when a tips
    /// tab is collapsed have a button to trash remove it"). Full Mode: the help is not a Simple trim.
    func testQuickSearchHelpCanBeRemoved() {
        let app = launch(["-launchTabQuran",
                          "-seedBool", "simpleMode=0,quranPageMode=0,quranSearchHelpRemoved=0,quranSearchHelpCollapsed=1"])
        // The bar is a UISearchTextField wrapped for SwiftUI, which XCUITest lists as a text field.
        let field = app.textFields.matching(NSPredicate(format: "placeholderValue BEGINSWITH 'Search'")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 15), "no search field on the Quran tab")
        field.tap()
        let trash = app.buttons["Remove search help"]
        XCTAssertTrue(trash.waitForExistence(timeout: 5), "a folded Quick Search Help has no trash")
        // The help slides in with the keyboard; a tap on the way there lands beside the trash.
        trash.waitUntilStill()
        trash.tap()
        let remove = app.buttons["Remove"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "the trash did not ask first")
        remove.tap()
        XCTAssertTrue(app.staticTexts["Quick Search Help"].waitForNonExistence(timeout: 5),
                      "Quick Search Help is still there after Remove")
    }

    /// A book in Simple Mode opens as usual, and back from its reader is its chapter list. Which door the first
    /// match is depends on what this simulator read last: Continue Reading opens the reader, the book's own tile
    /// opens the chapter list, and then the first chapter is opened from there. The screenshots ride
    /// along for the guide's verification sweep.
    func testHadithBookAndChapterInSimple() {
        let app = launch(["-launchTabHadith", "-seedBool", "simpleMode=1"])
        let bukhari = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Ṣaḥīḥ al-Bukhārī'")).firstMatch
        XCTAssertTrue(bukhari.waitForExistence(timeout: 15), "no Sahih al-Bukhari on the Hadith tab")
        // The summary above it can push the book behind the search bar and the tabs, where a tap lands on a tab.
        for _ in 0..<6 where bukhari.frame.maxY > app.frame.height * 0.75 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)))
            bukhari.waitUntilStill()
        }
        bukhari.tap()
        Thread.sleep(forTimeInterval: 3)
        if app.staticTexts["CHAPTERS"].exists {
            let chapter = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Revelation'")).firstMatch
            XCTAssertTrue(chapter.waitForExistence(timeout: 5), "no first chapter in Sahih al-Bukhari")
            chapter.tap()
            XCTAssertTrue(app.staticTexts["CHAPTERS"].waitForNonExistence(timeout: 5), "the first chapter did not open")
            Thread.sleep(forTimeInterval: 1)
        }
        attachScreenshot("simple-hadith-reader")
        XCTAssertEqual(app.state, .runningForeground)
        app.navigationBars.buttons.firstMatch.tap()
        Thread.sleep(forTimeInterval: 2)
        attachScreenshot("simple-hadith-book")
        XCTAssertTrue(app.staticTexts["CHAPTERS"].waitForExistence(timeout: 5), "back did not land on the chapter list")
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// Appearance, which holds Look and Feel since 2026-12-24, through every door a person uses: its row
    /// with the grid on, then List from the ⋯ menu and the row there, then back to the grid, a tap
    /// straight after a pop, and Look and Feel itself from the Settings search
    /// result (a spotlight-style door, the third of the three that shared the stale-target
    /// bug `testSettingsGridTilesPush` describes). Each push is timed to its first control; a push that
    /// shows nothing within 6 s fails, and the recording shows what it showed instead.
    func testLookAndFeelOpensFromEveryDoor() {
        let app = launch(["-launchTabSettings", "-seedBool", "simpleMode=0,gridModeSettingsRaw=1"])
        XCTAssertTrue(app.staticTexts["GENERAL"].waitForExistence(timeout: 15), "the Settings tab did not show its hub")
        var timings: [(String, Double)] = []

        func push(_ label: String, via element: XCUIElement, settle: Bool = true) {
            element.scrollIntoViewIfNeeded(in: app)
            XCTAssertTrue(element.exists, "\(label): no door to tap")
            element.liftAboveTheBars(in: app)
            element.waitUntilStill()
            element.tap()
            let started = Date()
            let firstControl = app.buttons["Sepia"].firstMatch
            let firstHeader = app.staticTexts["HOW IT LOOKS"].firstMatch
            var shown = false
            while !shown, Date().timeIntervalSince(started) < 6 {
                shown = firstControl.exists || firstHeader.exists
                if !shown { Thread.sleep(forTimeInterval: 0.1) }
            }
            let elapsed = Date().timeIntervalSince(started)
            timings.append((label, elapsed))
            if !shown { attachScreenshot("look-and-feel-\(label)-blank") }
            XCTAssertTrue(shown, "\(label): the page showed no controls within 6 s")
            if settle { Thread.sleep(forTimeInterval: 0.6) }
            app.navigationBars.buttons.element(boundBy: 0).tap()
            // The list comes back scrolled to where the door was: the navigation bar is the landing check.
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 10), "\(label): back did not land on Settings")
        }

        let tile = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Appearance'")).firstMatch
        push("grid", via: tile)
        push("grid-again", via: tile)
        // Straight back in after the pop, no settling on the page.
        push("grid-fast", via: tile, settle: false)

        // List from the ⋯ menu, then the row.
        XCTAssertTrue(openMoreMenu(app, expecting: ["List"]), "the Settings More menu did not open")
        app.buttons["List"].tap()
        Thread.sleep(forTimeInterval: 1)
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Appearance'")).firstMatch
        push("list-row", via: row)
        push("list-row-again", via: row)

        // Back to the grid, then the row right after the switch.
        app.swipeDown(); app.swipeDown()
        XCTAssertTrue(openMoreMenu(app, expecting: ["Grid"]), "the Settings More menu did not reopen")
        app.buttons["Grid"].tap()
        push("grid-after-switch", via: tile)

        // The Settings search result.
        let search = app.searchFields.firstMatch.exists ? app.searchFields.firstMatch : app.textFields.firstMatch
        if search.waitForExistence(timeout: 5) {
            search.tap()
            search.typeText("Look and Feel")
            let result = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Look and Feel'")).firstMatch
            if result.waitForExistence(timeout: 5) {
                push("search-result", via: result)
            } else {
                XCTFail("no Look and Feel search result")
            }
        }

        print("LOOKFEEL doors:", timings.map { "\($0.0)=\(String(format: "%.2f", $0.1))" }.joined(separator: " "))
        for (label, elapsed) in timings {
            XCTAssertLessThan(elapsed, 2.5, "\(label): took \(elapsed) s to show its controls")
        }
    }

    /// Appearance's three cards: a theme, a color from the two rows of six (a tap beside the dot counts, the
    /// whole cell takes it), Multicolor back again, and both doors open the page they name.
    func testAppearanceSetsAThemeAndAColor() {
        let app = launch(["-launchTabSettings", "-settingsOpen", "appearance", "-seedBool", "simpleMode=0"])
        XCTAssertTrue(app.staticTexts["THEME"].waitForExistence(timeout: 15), "Appearance has no THEME card")
        XCTAssertTrue(app.staticTexts["COLORS"].exists, "Appearance has no COLORS card")

        let multicolor = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Multicolor'")).firstMatch
        XCTAssertTrue(multicolor.exists, "no Multicolor row")
        let blue = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Blue'")).firstMatch
        XCTAssertTrue(blue.exists, "no Blue swatch")
        blue.waitUntilStill()
        XCTAssertGreaterThanOrEqual(blue.frame.height, 43.5, "a color's tap area is shorter than 44 points")
        blue.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5)).tap()
        XCTAssertTrue(blue.waitUntilSelected(), "a tap beside the dot did not choose Blue")
        XCTAssertFalse(multicolor.isSelected, "Multicolor is still marked beside Blue")
        multicolor.tap()
        XCTAssertTrue(multicolor.waitUntilSelected(), "Multicolor did not come back")

        let sepia = app.buttons["Sepia"].firstMatch
        sepia.tap()
        XCTAssertTrue(sepia.waitUntilSelected(), "Sepia was not chosen")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'System'")).firstMatch.tap()

        for door in ["Custom Colors", "Look and Feel"] {
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", door)).firstMatch
            row.scrollIntoViewIfNeeded(in: app)
            XCTAssertTrue(row.exists, "no \(door) row")
            row.liftAboveTheBars(in: app)
            row.waitUntilStill()
            row.tap()
            XCTAssertTrue(app.navigationBars[door].waitForExistence(timeout: 5), "\(door) did not open")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(app.navigationBars["Appearance"].waitForExistence(timeout: 5), "back did not land on Appearance")
        }
    }

    /// Every Settings tile opens its page on the FIRST tap. Four taps in five opened nothing before
    /// 2026-10-11: the door's flag and its target were two states, the push built its destination
    /// before the target's write was readable, and the empty-door fallback closed it (Abu: "Look and
    /// feel opened a couple times as a blank tab then after a couple loaded properly"). The doors
    /// carry their target now (`pushDestination(item:)`).
    func testSettingsGridTilesPush() {
        let app = launch(["-launchTabSettings", "-seedBool", "simpleMode=0,gridModeSettingsRaw=1"])
        XCTAssertTrue(app.staticTexts["GENERAL"].waitForExistence(timeout: 15), "the Settings tab did not show its hub")
        var report: [String] = []
        // Each tile's label and the title of the page it pushes (a page is titled as its door is
        // named); the grid door and the profile door are both covered.
        for (label, title) in [("Prayer Settings", "Prayer Settings"), ("Your Progress", "Your Progress"),
                               ("Quran Settings", "Quran Settings"), ("Islam Settings", "Islam Settings"),
                               ("Prayer Settings", "Prayer Settings")] {
            let tile = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
            tile.scrollIntoViewIfNeeded(in: app)
            guard tile.exists else { report.append("\(label): NOTHING"); continue }
            tile.liftAboveTheBars(in: app)
            tile.waitUntilStill()
            tile.tap()
            let opened = app.navigationBars[title].waitForExistence(timeout: 5)
            report.append("\(label): \(opened ? "opened" : "NOTHING")")
            if opened {
                Thread.sleep(forTimeInterval: 0.5)
                app.navigationBars.buttons.element(boundBy: 0).tap()
                _ = app.navigationBars["Settings"].waitForExistence(timeout: 10)
                app.swipeDown(); app.swipeDown()
                Thread.sleep(forTimeInterval: 1.2)
            }
        }
        print("TILES:", report.joined(separator: " | "))
        XCTAssertFalse(report.contains { $0.hasSuffix("NOTHING") }, report.joined(separator: " | "))
    }

    /// A swipe in Edit Bookmarked Ayahs asks before it takes a bookmark with a note: Cancel leaves the row whole
    /// and in its place, Remove Bookmark takes it (2026-12-26: it took the note with no question).
    func testASwipedBookmarkWithANoteAsksFirst() {
        let app = launch(["-launchTabSettings", "-settingsOpen", "quranFavorites", "-notedBookmarkSeed", "-displayQiraah", "", "-seedBool", "simpleMode=0"])
        // The name as the page shows it, with its long mark: asked for plainly, the door is never found.
        let door = app.buttons["Edit Bookmarked Āyahs"].firstMatch
        door.scrollIntoViewIfNeeded(in: app)
        XCTAssertTrue(door.exists, "Favorites and Bookmarks has no door to the bookmarks")
        door.waitUntilStill()
        door.tap()
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '112:1'")).firstMatch
        _ = app.navigationBars["Bookmarked Āyahs"].waitForExistence(timeout: 10)
        clearAchievements(in: app)
        // It is the last of them on a simulator that has bookmarks of its own.
        row.scrollIntoViewIfNeeded(in: app, tries: 20)
        XCTAssertTrue(row.exists, "the seeded bookmark is not on the list")
        row.liftAboveTheBars(in: app)
        let place = row.frame

        func swipeAway() {
            let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -110, dy: 0)))
            let delete = app.buttons["Delete"].firstMatch
            XCTAssertTrue(delete.waitForExistence(timeout: 5), "the swipe showed no Delete")
            delete.tap()
        }

        swipeAway()
        let remove = app.buttons["Remove Bookmark"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "a bookmark with a note went without a question")
        attachScreenshot("the question")
        // A card at the row that was swiped, not an alert in the middle of the screen (2026-12-30). It has no
        // Cancel on it: a tap beside it is the way out.
        XCTAssertLessThan(abs(remove.frame.midY - place.midY), 240, "the question does not stand at the row")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: place.midY > app.frame.midY ? 0.2 : 0.85)).tap()
        XCTAssertTrue(remove.waitForNonExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1.5)
        attachScreenshot("after Cancel")
        XCTAssertTrue(row.exists, "Cancel took the row anyway")
        XCTAssertEqual(row.frame.minX, place.minX, accuracy: 2, "the row stayed half swiped after Cancel")
        XCTAssertEqual(row.frame.minY, place.minY, accuracy: 2)

        swipeAway()
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "Remove Bookmark left the row")
    }

    /// Taps away the "Achievement unlocked" cards, which cover the top of the page four seconds each: on a new
    /// install the first bookmark and the first note both earn one, and a swipe under them moves the card instead
    /// (2026-12-28).
    private func clearAchievements(in app: XCUIApplication) {
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Achievement unlocked'")).firstMatch
        var left = 8
        while left > 0, card.waitForExistence(timeout: 3) {
            XCTAssertTrue(app.frame.contains(card.frame), "the achievement card's outline leaves the screen: \(card.frame)")
            if card.exists { card.tap() }
            Thread.sleep(forTimeInterval: 0.8)
            left -= 1
        }
    }

    private func attachScreenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    // Menu shortcuts must not also trigger the native menu or the containing row's hold action. (The
    // double-tap shortcuts, and their tests, went on 2026-11-01: a double tap made every plain tap wait.)
    func testAyahMenuHoldOpensShare() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:1",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        let menu = app.buttons["ayahActionsMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 15))
        menu.press(forDuration: 0.7)
        let shareOpened = app.buttons["Share"].waitForExistence(timeout: 5)
        if !shareOpened {
            attachScreenshot("Ayah share hold")
            print(app.debugDescription)
        }
        XCTAssertTrue(shareOpened, "hold did not open the share editor")
        XCTAssertFalse(app.buttons["Select Text"].exists, "row hold stole the button's hold")
    }

    /// The actions sheet's ⋯ menu in its toolbar, which ends with Keep Screen On and Keep Sheet Open While
    /// Playing: the one control it has whatever the riwayah (the ▶ beside it is Hafs only). The switches
    /// lived in a card in the sheet until the pills replaced the tiles (2026-12-09), then in a slider menu
    /// of their own until the ⋯ took them (2026-12-13).
    private func actionsSheetSwitch(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["ayahSheetOptions"].firstMatch
    }

    private func launchActionsSheet(keepOpenOnPlay: Bool) -> XCUIApplication {
        launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:2", "-openRowSheet", "actions", "-sheetLarge",
                "-seedBool", "simpleMode=0,THEfirstLaunch=0,ayahSheetKeepsScreenOn=0,keepAyahSheetOpenOnPlay=\(keepOpenOnPlay ? 1 : 0)"])
    }

    /// Play This Ayah closes the actions sheet while Keep Sheet Open While Playing is off, its default.
    func testActionsSheetPlayClosesSheetByDefault() {
        let app = launchActionsSheet(keepOpenOnPlay: false)
        let play = app.buttons["Play This Āyah"]
        XCTAssertTrue(play.waitForExistence(timeout: 10), "the actions sheet has no Play This Ayah tile")
        XCTAssertTrue(actionsSheetSwitch(app).exists, "the actions sheet has no Options menu")
        play.tap()
        let closed = actionsSheetSwitch(app).waitForNonExistence(timeout: 5)
        if !closed { attachScreenshot("Actions sheet after play, default") }
        XCTAssertTrue(closed, "Play This Ayah left the sheet open with the switch off")
        if app.buttons["Stop playing"].waitForExistence(timeout: 5) { app.buttons["Stop playing"].firstMatch.tap() }
    }

    /// With Keep Sheet Open While Playing on, Play This Ayah starts the recitation and the sheet stays.
    func testActionsSheetPlayKeepsSheetWhenSwitchOn() {
        let app = launchActionsSheet(keepOpenOnPlay: true)
        let play = app.buttons["Play This Āyah"]
        XCTAssertTrue(play.waitForExistence(timeout: 10), "the actions sheet has no Play This Ayah tile")
        play.tap()
        Thread.sleep(forTimeInterval: 2)
        attachScreenshot("Actions sheet after play, kept open")
        XCTAssertTrue(actionsSheetSwitch(app).exists, "Play This Ayah closed the sheet with the switch on")
        // The tile that played it stops it while it sounds: "Stop" to the eye, "Stop Playing" when spoken.
        XCTAssertTrue(app.buttons["Stop Playing"].exists || app.buttons["Play This Āyah"].exists, "the sheet's tiles went away")
        if app.buttons["Stop playing"].exists { app.buttons["Stop playing"].firstMatch.tap() }
    }

    /// Play From Ayah closes the sheet even with Keep Sheet Open While Playing on (Abu, 2026-10-26:
    /// "play from ayah shouldn't count for keeping sheet opened, only repeat and play this ayah"): the
    /// recitation moves on past this ayah, so only Play This Ayah and Repeat Ayah keep the sheet.
    func testActionsSheetPlayFromClosesSheetEvenWhenSwitchOn() {
        let app = launchActionsSheet(keepOpenOnPlay: true)
        let playFrom = app.buttons["Play From Āyah"]
        XCTAssertTrue(playFrom.waitForExistence(timeout: 10), "the actions sheet has no Play From Ayah tile")
        XCTAssertTrue(actionsSheetSwitch(app).exists, "the actions sheet has no Options menu")
        playFrom.tap()
        let untilEndOfSurah = app.buttons["Until End of Sūrah"]
        XCTAssertTrue(untilEndOfSurah.waitForExistence(timeout: 5), "the Play From Ayah tile did not open its menu")
        untilEndOfSurah.tap()
        let closed = actionsSheetSwitch(app).waitForNonExistence(timeout: 5)
        if !closed { attachScreenshot("Actions sheet after Play From Ayah, switch on") }
        XCTAssertTrue(closed, "Play From Ayah left the sheet open with Keep Sheet Open While Playing on")
        if app.buttons["Stop playing"].waitForExistence(timeout: 5) { app.buttons["Stop playing"].firstMatch.tap() }
    }

    /// Keep Sheet Open While Playing and Play Custom Range (Abu, 2026-10-31: "if you're only playing the
    /// ayah on the sheet then don't dismiss it ... if many ayahs then dismiss"): the range sheet stacks
    /// on the actions sheet, and a range WIDER than the sheet's ayah closes both once it plays. The
    /// range sheet opens on two ayahs (the tapped one and the next), so Play as it opens is that case.
    func testActionsSheetCustomRangeWiderThanAyahClosesSheet() {
        let app = launchActionsSheet(keepOpenOnPlay: true)
        let tile = app.buttons["Play Custom Range"]
        XCTAssertTrue(tile.waitForExistence(timeout: 10), "the actions sheet has no Play Custom Range tile")
        tile.tap()
        let play = app.buttons["Play Range"]
        XCTAssertTrue(play.waitForExistence(timeout: 10), "the range sheet did not open on the actions sheet")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "2 āyahs")).firstMatch.exists,
                      "the range sheet did not open on two ayahs")
        play.tap()
        let closed = actionsSheetSwitch(app).waitForNonExistence(timeout: 8)
        if !closed {
            attachScreenshot("Actions sheet after a wider range")
            print(app.debugDescription)
        }
        XCTAssertTrue(closed, "a range wider than the ayah left the actions sheet open")
        if app.buttons["Stop playing"].waitForExistence(timeout: 20) { app.buttons["Stop playing"].firstMatch.tap() }
    }

    /// The other half of the rule: a range of the sheet's ONE ayah hands the actions sheet back.
    func testActionsSheetCustomRangeOfThisAyahKeepsSheet() {
        let app = launchActionsSheet(keepOpenOnPlay: true)
        let tile = app.buttons["Play Custom Range"]
        XCTAssertTrue(tile.waitForExistence(timeout: 10), "the actions sheet has no Play Custom Range tile")
        tile.tap()
        let play = app.buttons["Play Range"]
        XCTAssertTrue(play.waitForExistence(timeout: 10), "the range sheet did not open on the actions sheet")
        // Pull the end back onto the start: the To field's minus, the second "Previous āyah" stepper.
        let steppers = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Previous āyah"))
        XCTAssertGreaterThanOrEqual(steppers.count, 2, "the range card has no To stepper")
        steppers.element(boundBy: 1).tap()
        let oneAyah = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1 āyah")).firstMatch
        if !oneAyah.waitForExistence(timeout: 5) {
            attachScreenshot("Range sheet after To minus")
            print(app.debugDescription)
        }
        XCTAssertTrue(oneAyah.exists, "the To stepper did not narrow the range to one ayah")
        play.tap()
        XCTAssertTrue(play.waitForNonExistence(timeout: 8), "the range sheet stayed up after Play")
        Thread.sleep(forTimeInterval: 1.5)
        let kept = actionsSheetSwitch(app).exists
        if !kept {
            attachScreenshot("Actions sheet after a one-ayah range")
            print(app.debugDescription)
        }
        XCTAssertTrue(kept, "a range of the sheet's own ayah closed the actions sheet")
        if app.buttons["Stop playing"].waitForExistence(timeout: 20) { app.buttons["Stop playing"].firstMatch.tap() }
    }

    /// The sheet's Choose Reciter row opens the reciter list ON the sheet: closing the list without a
    /// pick lands back on the actions.
    func testActionsSheetChooseReciterStacksOnSheet() {
        let app = launchActionsSheet(keepOpenOnPlay: false)
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Reciter:")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the actions sheet has no reciter row")
        row.tap()
        let listOpened = app.navigationBars["Select Reciter"].waitForExistence(timeout: 5)
        if !listOpened {
            attachScreenshot("Actions sheet reciter row")
            print(app.debugDescription)
        }
        XCTAssertTrue(listOpened, "the reciter row did not open the reciter list")
        app.navigationBars["Select Reciter"].buttons["Close"].tap()
        XCTAssertTrue(actionsSheetSwitch(app).waitForExistence(timeout: 5), "closing the reciter list also closed the actions sheet")
    }

    /// The actions sheet's rows, each of one kind (Abu, 2026-12-19: "Put choose reciter underneath play this
    /// and play from ... maybe put all the listen stuff in the first row"): every way to play the ayah in
    /// one row of equal shares, Play This Ayah, Play From Ayah and Word by Word first; who recites right under them, as
    /// wide as that row; then Bookmark, Note, Copy and Share in one row; then the rest in one panel of columns
    /// (2026-12-26), every row edge to edge; and Share Ayah ONCE.
    func testActionsSheetTilesFillTheirRowsInTheMenuOrder() {
        let app = launchActionsSheet(keepOpenOnPlay: false)
        XCTAssertTrue(app.buttons["Play This Āyah"].waitForExistence(timeout: 10), "the actions sheet has no Play This Ayah button")
        let reciter = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Reciter:")).firstMatch
        XCTAssertTrue(reciter.exists, "the actions sheet has no Choose Reciter row")
        XCTAssertGreaterThan(reciter.label.count, "Reciter: ".count, "the Choose Reciter row names nobody")

        func frame(_ title: String) -> CGRect {
            // No scrolling between reads: every frame comes from one position of the sheet (its
            // stacks are not lazy, so a pill below the fold still reports where it is).
            let button = app.buttons[title]
            XCTAssertTrue(button.exists, "the actions sheet has no \(title) button")
            return button.frame
        }
        /// The buttons sit on one row, left to right in the order given, at one width.
        func assertOneRow(_ frames: [CGRect], _ what: String) {
            for (a, b) in zip(frames, frames.dropFirst()) {
                XCTAssertEqual(a.minY, b.minY, accuracy: 1.5, "\(what) are not on one row")
                XCTAssertLessThan(a.maxX, b.minX + 0.5, "\(what) are out of order")
                XCTAssertEqual(a.width, b.width, accuracy: 1.5, "\(what) are not equal widths")
            }
        }

        let listen = ["Play This Āyah", "Play From Āyah", "Play Word by Word", "Repeat Āyah", "Play Custom Range"].map(frame)
        assertOneRow(listen, "the ways to play")
        // The simulator may already have the ayah bookmarked.
        let bookmark = app.buttons["Unbookmark Āyah"].exists ? "Unbookmark Āyah" : "Bookmark Āyah"
        let strip = [bookmark, "Add Note", "Copy Āyah", "Share Āyah"].map(frame)
        assertOneRow(strip, "Bookmark, Note, Copy and Share")
        let studyRow = [frame("See Tafsīr"), frame("Sūrah Info")]
        let textRow = [frame("Select Text"), frame("Select Āyahs")]
        assertOneRow(studyRow, "See Tafsir and Surah Info")
        assertOneRow(textRow, "Select Text and Select Ayahs")
        XCTAssertLessThan(listen[0].maxY, reciter.frame.minY + 2, "Choose Reciter is not under Play This and Play From")
        XCTAssertLessThan(reciter.frame.maxY, strip[0].minY, "Bookmark, Note, Copy and Share are not under the reciter")
        XCTAssertLessThan(strip[0].maxY, studyRow[0].minY, "the panel is not under the strip")
        // The panel's rows touch, so one ends exactly where the next begins.
        XCTAssertLessThan(studyRow[0].maxY, textRow[0].minY + 0.5, "Select Text and Select Ayahs do not end the panel")
        assertPanel(["See Tafsīr", "Sūrah Info", "Similar Āyahs", "Mutashābihāt", "Compare Āyah", "Summarize with AI",
                     "Select Text", "Select Āyahs"], atLeast: 7, under: strip, in: app)

        // Every row runs edge to edge, the strips' rows included.
        let leading = studyRow[0].minX, trailing = textRow[1].maxX
        for (row, what) in [(listen, "the ways to play"), ([reciter.frame], "Choose Reciter"), (strip, "the strip")] {
            XCTAssertEqual(row.first!.minX, leading, accuracy: 1.5, "\(what) does not start at the rows' edge")
            XCTAssertEqual(row.last!.maxX, trailing, accuracy: 1.5, "\(what) does not reach the rows' edge")
        }

        let shares = app.buttons.matching(identifier: "Share Āyah")
        XCTAssertEqual(shares.count, 1, "Share Ayah is on the sheet \(shares.count) times")
        attachScreenshot("Actions sheet strips and panel")
    }

    /// The panel's buttons stand in the strip's columns: each as wide as the strip's and under one of them.
    private func assertPanel(_ titles: [String], atLeast: Int, under strip: [CGRect], in app: XCUIApplication) {
        let panel = titles.compactMap { title -> CGRect? in
            let button = app.buttons.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", title, title + ", ")).firstMatch
            return button.exists ? button.frame : nil
        }
        XCTAssertGreaterThanOrEqual(panel.count, atLeast, "the panel is missing buttons")
        for button in panel {
            XCTAssertGreaterThan(button.minY, strip[0].maxY, "a panel button is not under the strip")
            XCTAssertEqual(button.width, strip[0].width, accuracy: 1.5, "the panel's buttons are not the strip's width")
            XCTAssertTrue(strip.contains { abs($0.midX - button.midX) < 1.5 }, "a panel button is out of the strip's columns")
        }
        for row in Dictionary(grouping: panel, by: { Int($0.minY.rounded()) }).values {
            XCTAssertGreaterThan(row.count, 1, "a panel button is alone on its row")
        }
    }

    /// Holding a hadith opens the ayah's sheet (Abu, 2026-12-26: "I want consistency between the two"): playing in a
    /// row of its own, the same four under it, the panel in their columns, and the ⋯ in the same corner with the
    /// same two switches.
    func testHadithActionsSheetMatchesTheAyahSheet() {
        let app = launch(["-launchTabHadith", "-launchHadithOpen", "bukhari:1", "-openHadithActions", "bukhari:1", "-sheetLarge",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0,ayahSheetKeepsScreenOn=0,keepAyahSheetOpenOnPlay=0"])
        let more = app.buttons["hadithSheetOptions"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 20), "the hadith actions sheet has no ⋯")
        let strip = ["Bookmark Ḥadīth", "Add Note", "Copy Ḥadīth", "Share Ḥadīth"].map { title -> CGRect in
            let plain = title.replacingOccurrences(of: "Ḥadīth", with: "Hadith")
            let button = app.buttons.matching(NSPredicate(format: "label == %@ OR label == %@", title, plain)).firstMatch
            XCTAssertTrue(button.exists, "the hadith actions sheet has no \(title) button")
            return button.frame
        }
        for (a, b) in zip(strip, strip.dropFirst()) {
            XCTAssertEqual(a.minY, b.minY, accuracy: 1.5, "the strip is not on one row")
            XCTAssertEqual(a.width, b.width, accuracy: 1.5, "the strip's buttons are not equal widths")
            XCTAssertLessThan(a.maxX, b.minX + 0.5, "the strip is out of order")
        }
        let play = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Play ")).allElementsBoundByIndex.map(\.frame)
            .filter { $0.minY > more.frame.maxY && $0.maxY < strip[0].minY }
        XCTAssertFalse(play.isEmpty, "playing is not in a row over the strip")
        assertPanel(["See Explanation", "Chain of Narrators", "Tree of Narrators", "Similar Hadiths", "Similar Ḥadīths",
                     "Open on Sunnah.com", "Summarize with AI", "Select Text", "Select Hadiths", "Select Ḥadīths"],
                    atLeast: 6, under: strip, in: app)
        attachScreenshot("Hadith actions sheet strips and panel")

        more.tap()
        let awake = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Keep Screen On")).firstMatch
        XCTAssertTrue(awake.waitForExistence(timeout: 5), "the ⋯ has no Keep Screen On")
        attachScreenshot("Hadith actions sheet menu")
    }

    private func launchActionsSheet(keepSheetOpen: Bool) -> XCUIApplication {
        launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:2", "-openRowSheet", "actions", "-sheetLarge",
                "-seedBool", "simpleMode=0,THEfirstLaunch=0,ayahSheetKeepsScreenOn=0,keepAyahSheetOpenOnPlay=0,THEkeepAyahSheetOpen=\(keepSheetOpen ? 1 : 0)",
                "-seedString", "shareAyahLastActionMode=text"])
    }

    /// A value saved under Keep Sheet Open's old key is dropped (2026-11-23: Abu, "by default off saved value
    /// make it reset"): the old key stored ON, the setting still reads off, and Share Ayah swaps the sheet.
    func testKeepSheetOpenSavedUnderTheOldKeyIsReset() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:2", "-openRowSheet", "actions", "-sheetLarge",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0,ayahSheetKeepsScreenOn=0,keepAyahSheetOpenOnPlay=0,keepAyahSheetOpen=1",
                          "-seedString", "shareAyahLastActionMode=text"])
        let share = app.buttons["Share Āyah"]
        XCTAssertTrue(share.waitForExistence(timeout: 10), "the actions sheet has no Share Ayah row")
        share.tap()
        XCTAssertTrue(app.buttons["Copy"].waitForExistence(timeout: 10), "Share Ayah did not open the share editor")
        // The actions sheet has a Copy of its own, so the swap may still be on its way here.
        let swapped = actionsSheetSwitch(app).waitForNonExistence(timeout: 5)
        if !swapped { attachScreenshot("Share editor over the actions sheet with the old key stored on") }
        XCTAssertTrue(swapped, "the old Keep Sheet Open value still stacked the share editor")
    }

    /// Share Ayah with Keep Sheet Open off, its default: the actions sheet closes as the share editor opens.
    func testActionsSheetShareSwapsSheetByDefault() {
        let app = launchActionsSheet(keepSheetOpen: false)
        let share = app.buttons["Share Āyah"]
        XCTAssertTrue(share.waitForExistence(timeout: 10), "the actions sheet has no Share Ayah row")
        share.tap()
        XCTAssertTrue(app.buttons["Copy"].waitForExistence(timeout: 10), "Share Ayah did not open the share editor")
        XCTAssertTrue(actionsSheetSwitch(app).waitForNonExistence(timeout: 5), "the actions sheet stayed under the share editor with Keep Sheet Open off")
    }

    /// Share Ayah with Keep Sheet Open on (Abu, 2026-11-04: "why doesn't share ayah collapse the ayah
    /// sheet"): the editor stacks on the actions sheet, and a copy (or a completed share) closes both.
    func testActionsSheetShareCopyClosesStackedSheet() {
        let app = launchActionsSheet(keepSheetOpen: true)
        let share = app.buttons["Share Āyah"]
        XCTAssertTrue(share.waitForExistence(timeout: 10), "the actions sheet has no Share Ayah row")
        share.tap()
        let copy = app.buttons["Copy"]
        XCTAssertTrue(copy.waitForExistence(timeout: 10), "Share Ayah did not open the share editor")
        XCTAssertTrue(actionsSheetSwitch(app).exists, "Keep Sheet Open did not keep the actions sheet under the share editor")
        copy.tap()
        XCTAssertTrue(copy.waitForNonExistence(timeout: 8), "Copy left the share editor up")
        let closed = actionsSheetSwitch(app).waitForNonExistence(timeout: 8)
        if !closed {
            attachScreenshot("Actions sheet after a stacked copy")
            print(app.debugDescription)
        }
        XCTAssertTrue(closed, "a copy from the stacked share editor left the actions sheet open")
    }

    /// The other half: closing the stacked share editor without sharing hands the actions sheet back.
    func testActionsSheetShareClosedKeepsStackedSheet() {
        let app = launchActionsSheet(keepSheetOpen: true)
        let share = app.buttons["Share Āyah"]
        XCTAssertTrue(share.waitForExistence(timeout: 10), "the actions sheet has no Share Ayah row")
        share.tap()
        let copy = app.buttons["Copy"]
        XCTAssertTrue(copy.waitForExistence(timeout: 10), "Share Ayah did not open the share editor")
        // Both sheets carry a Close; the editor's is the one on top.
        let closes = app.buttons.matching(NSPredicate(format: "label == %@", "Close")).allElementsBoundByIndex
        guard let close = closes.last(where: { $0.isHittable }) else { return XCTFail("the share editor has no Close button") }
        close.tap()
        XCTAssertTrue(copy.waitForNonExistence(timeout: 8), "Close left the share editor up")
        Thread.sleep(forTimeInterval: 1.5)
        let kept = actionsSheetSwitch(app).exists
        if !kept {
            attachScreenshot("Actions sheet after closing the stacked share editor")
            print(app.debugDescription)
        }
        XCTAssertTrue(kept, "closing the share editor without sharing closed the actions sheet too")
    }

    /// The range card's Surah chip is a menu (2026-10-31): "To End of Surah" widens the range from the
    /// From ayah alone, so the play summary counts the rest of the surah. Three menus share one List
    /// row; this also proves each takes its own tap.
    func testCustomRangeSurahMenuOffersToEndOfSurah() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "18:1", "-showCustomRangeSheet",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0", "-seedString", "customRangeSelectionMode=ayahs"])
        let surahChip = app.buttons["Sūrah"].firstMatch
        XCTAssertTrue(surahChip.waitForExistence(timeout: 15), "the range card has no Surah menu")
        // The reciter sits above the range card since 2026-11-04, so the chips open under the Play bar,
        // where a tap lands on Play Range (`isHittable` says yes there all the same). The list is nudged
        // up until the chip clears the bar's top, the play summary over the button.
        let playSummary = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "plays")).firstMatch
        func playBarTop() -> CGFloat {
            playSummary.exists ? playSummary.frame.minY : app.buttons["Play Range"].frame.minY - 40
        }
        var drags = 0
        while surahChip.frame.maxY > playBarTop() - 8, drags < 6 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42)))
            drags += 1
        }
        surahChip.waitUntilStill()
        surahChip.tap()
        let toEnd = app.buttons["To End of Sūrah"]
        if !toEnd.waitForExistence(timeout: 5) {
            attachScreenshot("Custom range Surah menu")
            print(app.debugDescription)
        }
        XCTAssertTrue(toEnd.exists, "the Surah menu has no To End of Surah")
        toEnd.tap()
        // The surah's own size, from the totals line under the mode picker ("110 ayahs · 12 pages
        // (293–304)"): a simulator with a stale reading position may open another surah than 18.
        let totals = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^\\d+ āyahs · \\d+ pages? \\(.*")).firstMatch
        XCTAssertTrue(totals.waitForExistence(timeout: 5), "the range card has no totals line")
        let count = totals.label.prefix(while: \.isNumber)
        let summary = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "\(count) āyahs", "plays")).firstMatch
        if !summary.waitForExistence(timeout: 5) {
            attachScreenshot("Custom range after To End of Surah")
            print(app.debugDescription)
        }
        XCTAssertTrue(summary.exists, "To End of Surah did not widen the range to the surah's last ayah (\(count))")
    }

    /// Two taps on the ayah's text, off any word, play just that ayah; the row's single tap (the mark)
    /// is not made to wait, and neither the playback menu nor the row's actions sheet opens.
    func testAyahTextDoubleTapPlaysAyah() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:2",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0,nowPlayingExpanded=1"])
        let menu = app.buttons["ayahActionsMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 15))
        // The translation line of the first ayah on screen: off any Arabic word, inside the text block.
        let translation = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "praise")).firstMatch
        XCTAssertTrue(translation.waitForExistence(timeout: 5), "no translation line to double tap")
        attachScreenshot("Ayah text before double tap")
        translation.doubleTap()
        let started = app.buttons["Stop playing"].waitForExistence(timeout: 10)
        if !started {
            attachScreenshot("Ayah text after double tap")
            print(app.debugDescription)
        }
        XCTAssertTrue(started, "double tap did not start playback")
        XCTAssertFalse(app.buttons["Play This"].exists, "double tap opened the playback menu")
        XCTAssertFalse(app.buttons["Select Text"].exists, "double tap opened the row actions")
        if started { app.buttons["Stop playing"].firstMatch.tap() }
    }

    /// A word's own two taps (the word card) win over the ayah's: the card opens and nothing plays.
    func testAyahWordDoubleTapOpensCardNotPlayback() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:2",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0,wordByWordMeanings=1,nowPlayingExpanded=1"])
        XCTAssertTrue(app.buttons["ayahActionsMenu"].firstMatch.waitForExistence(timeout: 15))
        // The first ⋯ ON SCREEN: opened at 1:2, the first match is 1:1's, scrolled off the top (a tap
        // 40 pt under it landed in the title bar, 2026-10-21).
        guard let menu = app.buttons.matching(identifier: "ayahActionsMenu")
            .allElementsBoundByIndex.first(where: { $0.isHittable }) else {
            return XCTFail("no visible ayah actions control")
        }
        // The first word of the Arabic line sits at its trailing edge, under the ⋯ control.
        let point = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: menu.frame.midX, dy: menu.frame.maxY + 40))
        attachScreenshot("Word before double tap")
        point.doubleTap()
        let opened = app.staticTexts["Word Study"].waitForExistence(timeout: 5)
            || app.navigationBars["Word Study"].waitForExistence(timeout: 2)
        if !opened {
            attachScreenshot("Word after double tap")
            print(app.debugDescription)
        }
        XCTAssertTrue(opened, "the word's two taps did not open its card")
        XCTAssertFalse(app.buttons["Stop playing"].waitForExistence(timeout: 3), "the word's two taps also played the ayah")
    }

    func testHadithMenuHoldOpensShare() {
        let app = launch(["-launchTabHadith", "-launchHadithOpen", "bukhari:20",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        XCTAssertTrue(app.buttons["hadithActionsMenu"].firstMatch.waitForExistence(timeout: 15))
        guard let menu = app.buttons.matching(identifier: "hadithActionsMenu")
            .allElementsBoundByIndex.first(where: { $0.isHittable }) else {
            return XCTFail("no visible hadith action control")
        }
        menu.press(forDuration: 0.7)
        let shareOpened = app.buttons["Share"].waitForExistence(timeout: 5)
        if !shareOpened {
            attachScreenshot("Hadith share hold")
            print(app.debugDescription)
        }
        XCTAssertTrue(shareOpened)
    }

    func testAyahTextStillOpensActionsOnHold() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:1",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        let menu = app.buttons["ayahActionsMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 15))
        // The first ayah's text, below its reference and action controls.
        let point = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: app.frame.midX, dy: menu.frame.maxY + 40))
        point.press(forDuration: 0.7)
        // A pill of the actions sheet; Keep Sheet Open is in its ⋯ menu since 2026-12-13.
        let opened = app.buttons["Select Text"].waitForExistence(timeout: 5)
        if !opened {
            attachScreenshot("Ayah text hold")
            print(app.debugDescription)
        }
        XCTAssertTrue(opened, "holding the text did not open the ayah actions sheet")
    }

    /// Select Ayahs in the list reader (Abu, 2026-11-18: "it's just so annoying"; 2026-11-19: "make
    /// sure select is perfect"). Entering it moves nothing: the circle stands where the ▶ and ⋯ were,
    /// so the NEXT ayah's reference stays exactly where it was (the old leading circle slid every row
    /// 32 pt right, 2:30 rewrapped a line longer and the list jumped). The row's own controls step
    /// aside, the reference pill selects instead of bookmarking, a hold is a slow tap (it selects once
    /// and opens no sheet), and Done puts everything back where it was.
    func testSelectAyahsLeavesTheListStill() {
        // Select mode starts 14 s after the reader appears: after `launch`'s own 8 s wait, so the
        // "before" frame below is read in the plain reading state.
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "2:30", "-selectAyahsAt", "14",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        func eventually(_ condition: () -> Bool) -> Bool {
            for _ in 0..<20 {
                if condition() { return true }
                Thread.sleep(forTimeInterval: 0.15)
            }
            return condition()
        }

        let menu = app.buttons["ayahActionsMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 15), "the reader never showed an ayah")
        let next = app.staticTexts["2:31"]
        XCTAssertTrue(next.waitForExistence(timeout: 5), "2:31's reference is not in the list")
        let before = next.frame

        let mark = app.buttons["Select 2:30"]
        XCTAssertTrue(mark.waitForExistence(timeout: 30), "select mode never started")
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertEqual(next.frame.minY, before.minY, accuracy: 0.5, "entering select mode moved the next ayah")
        XCTAssertFalse(app.buttons["ayahActionsMenu"].exists, "the ⋯ menu is still on the rows in select mode")
        XCTAssertFalse(mark.isSelected, "select mode started with an ayah checked")

        // The reference pill is part of the row here: it selects, where it used to bookmark.
        app.staticTexts["2:30"].tap()
        let pillSelected = eventually { mark.isSelected }
        if !pillSelected { attachScreenshot("Select mode pill tap") }
        XCTAssertTrue(pillSelected, "the reference pill did not select the ayah")

        // A hold on the text is a slow tap: one toggle, and no actions sheet over the selection.
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: app.frame.midX, dy: mark.frame.maxY + 60))
            .press(forDuration: 1.0)
        let holdDeselected = eventually { !mark.isSelected }
        if !holdDeselected { attachScreenshot("Select mode hold") }
        XCTAssertTrue(holdDeselected, "a hold did not toggle the ayah once")
        XCTAssertFalse(app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Keep Sheet Open")).firstMatch.exists,
                       "a hold opened the actions sheet in select mode")

        app.buttons["Done"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "Done did not bring the rows' controls back")
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertEqual(next.frame.minY, before.minY, accuracy: 0.5, "leaving select mode moved the next ayah")
    }

    /// One note for many ayahs asks before it takes the place of notes already written, and a note that may not be
    /// kept says so. Both questions show over the editor: hung on the reader under it, neither could.
    func testANoteForManyAyahsAsksBeforeItReplacesOne() {
        func editor(typing words: String) -> XCUIApplication {
            let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "2:30", "-selectAyahsAt", "1",
                              "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
            let mark = app.buttons["Select 2:30"]
            XCTAssertTrue(mark.waitForExistence(timeout: 30), "select mode never started")
            mark.tap()
            app.buttons["Note"].firstMatch.tap()
            let text = app.textViews["Note"]
            XCTAssertTrue(text.waitForExistence(timeout: 8), "the note editor did not open")
            // The sheet is still rising at first, and grows once more for the keyboard.
            for _ in 0..<4 where !app.keyboards.firstMatch.exists {
                Thread.sleep(forTimeInterval: 1)
                text.tap()
                _ = app.keyboards.firstMatch.waitForExistence(timeout: 2)
            }
            let bar = app.navigationBars.matching(NSPredicate(format: "identifier BEGINSWITH 'Note for'")).firstMatch
            XCTAssertGreaterThanOrEqual(text.frame.minY, bar.frame.maxY - 1, "the box lies under the title")
            attachScreenshot("Note editor")
            app.typeText(words)
            app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'checkmark', 'Selected', 'Done'}")).firstMatch.tap()
            return app
        }
        // The first note goes on. A run before this one may have left its own there: then it asks already.
        var app = editor(typing: "A first note")
        let first = app.buttons["Replace"]
        if first.waitForExistence(timeout: 3) { first.tap() }
        XCTAssertTrue(app.textViews["Note"].waitForNonExistence(timeout: 5), "the first note was not saved")

        // A second asks, and one that may not be kept is refused in words even after Replace.
        app = editor(typing: "bastard")
        let replace = app.buttons["Replace"]
        XCTAssertTrue(replace.waitForExistence(timeout: 5), "nothing asked before the note was replaced")
        attachScreenshot("Replace Notes")
        replace.tap()
        // The notice at the top of the screen: what happened, then why, in one text.
        let refused = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Note not saved'")).firstMatch
            .waitForExistence(timeout: 5)
        attachScreenshot("Note not saved")
        XCTAssertTrue(refused, "the note was refused without a word")
        XCTAssertTrue(app.textViews["Note"].exists, "the editor closed on a note it did not keep")
    }

    /// The band the page is fitted into: the pager's frame. (The keyboard brings small scroll views of its own.)
    private func pageBand(_ app: XCUIApplication) -> CGRect {
        app.scrollViews.allElementsBoundByIndex.map(\.frame).first { $0.height > 300 } ?? .zero
    }

    /// Select Ayahs in the page reader (Abu, 2026-11-25: "it repositions the page and that makes it
    /// annoying cause its hard to refind the ayahs"). The bulk-action bar takes the controls row's
    /// place at the row's own size, so the page keeps the band it was fitted into: its frame, read
    /// off the spine that runs the page's full height, is the same before, in and after select mode.
    /// The bar used to come in taller than the row (the band 19 pt shorter on the 17 Pro) and the
    /// page re-fitted itself into it, every line landing somewhere else.
    func testSelectAyahsLeavesThePageStill() {
        // Select mode starts 14 s after the reader appears: after `launch`'s own 8 s wait, so the
        // "before" frame below is read in the plain reading state.
        let app = launch(["-launchTabQuran", "-quranPageMode", "-mushafPageLanguage", "arabic",
                          "-lastRead", "2:30", "-selectAyahsAt", "14",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0,saveLastReadAyah=1"])
        // The controls row, by the search button at its start.
        let controls = app.buttons["readerSearch"]
        XCTAssertTrue(controls.waitForExistence(timeout: 15), "the page reader never showed its controls row")
        let page = pageBand(app)
        XCTAssertGreaterThan(page.height, 300, "the page is not on screen")
        let row = controls.frame

        let copy = app.buttons["Copy"]
        XCTAssertTrue(copy.waitForExistence(timeout: 30), "select mode never started")
        Thread.sleep(forTimeInterval: 0.6)
        if abs(pageBand(app).height - page.height) > 0.5 { attachScreenshot("Select mode page band") }
        XCTAssertEqual(pageBand(app).minY, page.minY, accuracy: 0.5, "entering select mode moved the page")
        XCTAssertEqual(pageBand(app).height, page.height, accuracy: 0.5, "entering select mode resized the page")
        // The bar stands exactly where the row stood, at its height.
        XCTAssertEqual(copy.frame.minY, row.minY, accuracy: 1, "the bar is not in the controls row's place")
        XCTAssertEqual(copy.frame.height, row.height, accuracy: 1, "the bar is not the controls row's height")
        XCTAssertFalse(controls.exists && controls.isHittable, "the controls row under the bar still takes taps")

        app.buttons["Done"].tap()
        XCTAssertTrue(controls.waitForExistence(timeout: 5), "Done did not bring the controls row back")
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertTrue(controls.isHittable, "the controls row came back unusable")
        XCTAssertEqual(pageBand(app).minY, page.minY, accuracy: 0.5, "leaving select mode moved the page")
        XCTAssertEqual(pageBand(app).height, page.height, accuracy: 0.5, "leaving select mode resized the page")
    }

    /// The page reader's find (Abu, 2026-11-29: "Search in page mode should be like select ayahs should
    /// be at the bottom and just take up over other stuff and shouldn't change the page format at all").
    /// The find bar is drawn over the controls row, so the page keeps its band with the find open, with
    /// the keyboard up or down, and after it closes. It used to be a top inset of its own height, and
    /// the page re-fitted into a shorter box the moment Search was tapped.
    func testPageFindLeavesThePageStill() {
        let app = launch(["-launchTabQuran", "-quranPageMode", "-mushafPageLanguage", "arabic",
                          "-lastRead", "2:30", "-seedBool", "simpleMode=0,THEfirstLaunch=0,saveLastReadAyah=1"])
        let search = app.buttons["readerSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 15), "the page reader never showed its Search")
        // The controls row, by the search button at its start.
        let controls = app.buttons["readerSearch"]
        XCTAssertTrue(controls.waitForExistence(timeout: 5), "the page reader never showed its controls row")
        let page = pageBand(app)
        XCTAssertGreaterThan(page.height, 300, "the page is not on screen")
        let row = controls.frame

        search.tap()
        let field = app.textFields["pageFindField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the find bar never opened")
        Thread.sleep(forTimeInterval: 1)
        if abs(pageBand(app).height - page.height) > 0.5 { attachScreenshot("Find open page band") }
        XCTAssertEqual(pageBand(app).minY, page.minY, accuracy: 0.5, "opening the find moved the page")
        XCTAssertEqual(pageBand(app).height, page.height, accuracy: 0.5, "opening the find resized the page")
        // Over the keyboard while typing: above it, below the page's middle.
        XCTAssertGreaterThan(field.frame.minY, page.midY, "the find bar is not at the bottom")
        if app.keyboards.firstMatch.exists {
            XCTAssertLessThanOrEqual(field.frame.maxY, app.keyboards.firstMatch.frame.minY, "the keyboard covers the find bar")
        }
        field.typeText("الله\n")
        Thread.sleep(forTimeInterval: 1)
        // Keyboard down: the bar sits in the controls row's place.
        XCTAssertEqual(field.frame.midY, row.midY, accuracy: 4, "the find bar is not in the controls row's place")
        XCTAssertEqual(pageBand(app).minY, page.minY, accuracy: 0.5, "the find moved the page")
        XCTAssertEqual(pageBand(app).height, page.height, accuracy: 0.5, "the find resized the page")

        app.buttons["Cancel search"].tap()
        XCTAssertTrue(controls.waitForExistence(timeout: 5), "closing the find did not bring the controls row back")
        Thread.sleep(forTimeInterval: 0.8)
        XCTAssertEqual(pageBand(app).height, page.height, accuracy: 0.5, "closing the find resized the page")
        // A real tap, not `isHittable`: straight after the fade that answered no, twice, for a button that worked.
        controls.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the controls row came back unusable")
    }

    /// The list reader is laid out as the page reader is (Abu, 2026-12-23 and 24): search, the page and juz, and
    /// play, in one row at the bottom. The place steps aside for a search; a tap on its page opens the wheel, which
    /// jumps the list, into another surah too.
    func testListReaderPlaceAndSearch() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-displayQiraah", "", "-lastRead", "2:30",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0,saveLastReadAyah=1"])
        func place(_ page: Int) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Page \(page)")).firstMatch
        }
        XCTAssertTrue(place(6).waitForExistence(timeout: 15), "the list does not say it is on page 6 at 2:30")
        let search = app.buttons["readerSearch"]
        let field = app.textFields.firstMatch
        XCTAssertTrue(search.exists, "the list has no search button")
        XCTAssertEqual(place(6).frame.midY, search.frame.midY, accuracy: 4, "the place and the search are not one row")

        search.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the search button brought no field")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "the field came up without the keyboard")
        field.typeText("angels")
        Thread.sleep(forTimeInterval: 1.5)
        attachScreenshot("List search open")
        XCTAssertFalse(place(6).exists && place(6).isHittable, "the place is still up over the results")
        // The pages' own card (Abu, 2026-12-24: "have it be the same as page"): Page, Surah and Quran, each with its
        // count, on Surah to begin with.
        XCTAssertTrue(app.buttons["readerFindFilters"].exists, "the list search has no filters button")
        func scope(_ name: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH[cd] %@ AND label MATCHES '.*[0-9]'", name)).firstMatch
        }
        XCTAssertTrue(scope("Surah").isSelected, "the list search does not open on Surah")
        for name in ["Quran", "Page", "Surah"] {
            scope(name).tap()
            let picked = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in scope(name).isSelected }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [picked], timeout: 5), .completed, "a tap on \(name) did not choose it")
            Thread.sleep(forTimeInterval: 0.8)
            attachScreenshot("List search in \(name)")
        }
        app.buttons["Cancel search"].tap()
        XCTAssertTrue(place(6).waitForExistence(timeout: 5), "leaving the search did not bring the place back")

        place(6).tap()
        let wheel = app.pickerWheels.firstMatch
        XCTAssertTrue(wheel.waitForExistence(timeout: 5), "a tap on the page did not open the wheel")
        XCTAssertEqual(wheel.value as? String, "Page 6", "the wheel did not open on the page being read")
        attachScreenshot("List page wheel")
        wheel.adjust(toPickerWheelValue: "Page 9")
        app.buttons["jumpWheelGo"].tap()
        XCTAssertTrue(place(9).waitForExistence(timeout: 8), "the wheel did not take the list to page 9")
        XCTAssertFalse(app.pickerWheels.firstMatch.exists, "the wheel stayed up after its checkmark")

        // Typed, and into another surah than the one on screen: page 50 is where Ali Imran opens.
        place(9).tap()
        let keyboard = app.buttons["Type a page number"]
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), "the wheel has no keyboard button")
        keyboard.tap()
        let number = app.textFields.firstMatch
        XCTAssertTrue(number.waitForExistence(timeout: 5), "the typed Go to Page card did not open")
        Thread.sleep(forTimeInterval: 1)
        number.typeText("50")
        app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Go", "jumpWheelGo")).firstMatch.tap()
        XCTAssertTrue(place(50).waitForExistence(timeout: 10), "typing 50 did not take the list to page 50")
        XCTAssertTrue(app.buttons["readerTitleMenu"].label.contains("Imr"),
                      "page 50 is Ali Imran's, and the title reads \"\(app.buttons["readerTitleMenu"].label)\"")
        attachScreenshot("List after typing page 50")
    }

    /// The readers' two bars (2026-12-24, "put the search button at the bottom"): the Legend and Settings each take
    /// their own tap beside the title, which keeps its whole name; the place is at the bottom between search and
    /// play; search takes that row, over the keyboard, and gives it back.
    func testReaderBars() {
        for layout in ["-quranListMode", "-quranPageMode"] {
            let app = launch(["-launchTabQuran", layout, "-displayQiraah", "", "-mushafPageLanguage", "arabic", "-lastRead", "2:30",
                              "-seedBool", "simpleMode=0,THEfirstLaunch=0,saveLastReadAyah=1"])
            let search = app.buttons["readerSearch"], title = app.buttons["readerTitleMenu"]
            let legend = app.navigationBars.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Legend")).firstMatch
            XCTAssertTrue(legend.waitForExistence(timeout: 15), "\(layout): no Legend beside Settings")
            let gear = app.navigationBars.buttons["Settings"].firstMatch
            XCTAssertTrue(gear.exists, "\(layout): no Settings in the bar")
            XCTAssertGreaterThan(gear.frame.minX, legend.frame.maxX, "\(layout): the Legend and Settings are one button")
            XCTAssertLessThan(title.frame.maxX, legend.frame.minX, "\(layout): the title runs under the Legend")
            let place = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Page", "Jump to")).firstMatch
            XCTAssertTrue(place.waitForExistence(timeout: 5), "\(layout): the page is nowhere")
            XCTAssertEqual(place.frame.midY, search.frame.midY, accuracy: 4, "\(layout): the page and the search are not one row")
            XCTAssertGreaterThan(place.frame.midY, app.frame.height * 0.7, "\(layout): the page is not at the bottom")
            XCTAssertFalse(app.textFields.firstMatch.exists, "\(layout): a search field is up before it is asked for")

            search.tap()
            let field = app.textFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5), "\(layout): the search did not open")
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "\(layout): the search came up without the keyboard")
            field.typeText("mercy")
            Thread.sleep(forTimeInterval: 1.5)
            attachScreenshot("Search open \(layout)")
            XCTAssertFalse(place.exists && place.isHittable, "\(layout): the place is still up beside the search")
            app.buttons["Cancel search"].tap()
            XCTAssertTrue(place.waitForExistence(timeout: 5), "\(layout): leaving the search did not bring the place back")
            XCTAssertTrue(field.waitForNonExistence(timeout: 5), "\(layout): the field stayed after its ✕")

            legend.tap()
            XCTAssertTrue(app.segmentedControls.firstMatch.waitForExistence(timeout: 5), "\(layout): the Legend did not open")
            attachScreenshot("Legend from the bar \(layout)")
            app.terminate()
        }
    }

    /// Every layout from every other, by Reading Options, each time (Abu, 2026-12-23: "I can't switch to pdf when I am
    /// in list mode": one tap in four was lost while the switch was announced before it was stored). Nothing pins the
    /// layout here: `-mushafPageLanguage` would hold the page's style whatever is tapped.
    func testLayoutsSwitchEveryTime() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-displayQiraah", "", "-lastRead", "2:30",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0,saveLastReadAyah=1"])
        let options = app.buttons["readerModeButton"]
        XCTAssertTrue(options.waitForExistence(timeout: 15), "the reader did not open")
        func choice(_ layout: String) -> XCUIElement {
            let item = app.buttons[layout].firstMatch
            for _ in 0..<3 where !item.exists {
                options.tap()
                _ = item.waitForExistence(timeout: 3)
            }
            return item
        }
        for (turn, layout) in ["Printed PDF", "List", "Pages", "List", "Printed PDF", "Pages", "Printed PDF", "List", "Printed PDF"].enumerated() {
            let item = choice(layout)
            XCTAssertTrue(item.exists, "turn \(turn): Reading Options has no \(layout)")
            item.tap()
            Thread.sleep(forTimeInterval: 3)
            XCTAssertEqual(app.buttons["ayahActionsMenu"].exists, layout == "List", "turn \(turn): \(layout) did not take")
            XCTAssertTrue(choice(layout).isSelected, "turn \(turn): the menu does not light \(layout) after it was chosen")
            // The menu is left by choosing what is already on.
            choice(layout).tap()
            Thread.sleep(forTimeInterval: 1)
        }
        attachScreenshot("Printed PDF from the list")
    }

    /// A tap on the place opens its wheel and a hold opens Choose Surah, never both, in both readers.
    func testReaderPlaceTapAndHold() {
        for layout in ["-quranListMode", "-quranPageMode"] {
            let app = launch(["-launchTabQuran", layout, "-displayQiraah", "", "-mushafPageLanguage", "arabic",
                              "-lastRead", "2:30", "-seedBool", "simpleMode=0,THEfirstLaunch=0,saveLastReadAyah=1"])
            for name in ["Page", "Juz"] {
                let part = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", name, "Jump to")).firstMatch
                XCTAssertTrue(part.waitForExistence(timeout: 15), "\(layout): no \(name)")
                part.tap()
                XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 5), "\(layout): a tap on \(name) did not open its wheel")
                part.tap()
                XCTAssertTrue(app.pickerWheels.firstMatch.waitForNonExistence(timeout: 5), "\(layout): a second tap on \(name) left the wheel up")
                part.press(forDuration: 0.9)
                let chooser = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Choose S")).firstMatch
                XCTAssertTrue(chooser.waitForExistence(timeout: 5), "\(layout): holding \(name) did not open Choose Surah")
                XCTAssertFalse(app.pickerWheels.firstMatch.exists, "\(layout): holding \(name) opened its wheel as well")
                attachScreenshot("Holding \(name) \(layout)")
                app.buttons["Close"].firstMatch.tap()
                XCTAssertTrue(chooser.waitForNonExistence(timeout: 5), "\(layout): Choose Surah did not close")
            }
            app.terminate()
        }
    }

    /// Test Mode is on the surah's menu itself, never a level down and never trimmed by Simple Mode (Abu,
    /// 2026-12-23: "Test mode shouldn't be hidden"), in both readers.
    func testTestModeIsInTheSurahMenu() {
        for layout in ["-quranListMode", "-quranPageMode"] {
            let app = launch(["-launchTabQuran", layout, "-displayQiraah", "", "-mushafPageLanguage", "arabic",
                              "-lastRead", "2:30", "-seedBool", "simpleMode=1,THEfirstLaunch=0,saveLastReadAyah=1"])
            let title = app.buttons["readerTitleMenu"]
            XCTAssertTrue(title.waitForExistence(timeout: 15), "\(layout): the reader never opened")
            title.tap()
            let testMode = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Test Mode")).firstMatch
            XCTAssertTrue(testMode.waitForExistence(timeout: 5), "\(layout): the surah's menu has no Test Mode")
            // The star names what it marks, and Test Mode is the row under it (Abu, 2026-12-25).
            let favorite = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label ==[cd] %@ OR label ==[cd] %@", "Favorite Surah", "Unfavorite Surah")).firstMatch
            XCTAssertTrue(favorite.exists, "\(layout): the surah's menu has no Favorite Surah")
            XCTAssertGreaterThan(testMode.frame.minY, favorite.frame.minY, "\(layout): Test Mode is not under Favorite Surah")
            attachScreenshot("Surah menu \(layout)")
            app.terminate()
        }
    }

    /// The button beside Settings holds how the Quran looks (Abu, 2026-12-29: "I don't mean a button to switch between
    /// the two but rather a button edit what Quran should look like with reading options there"), in both readers: the
    /// layout, what goes with it, and the background. A hold still turns the list into the pages and back.
    func testReadingOptionsButtonHoldsHowTheQuranLooks() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-displayQiraah", "", "-mushafPageLanguage", "arabic",
                          "-lastRead", "2:30", "-seedBool", "simpleMode=0,THEfirstLaunch=0,saveLastReadAyah=1"])
        let button = app.buttons["readerModeButton"]
        XCTAssertTrue(button.waitForExistence(timeout: 20), "no Reading Options beside Settings")
        XCTAssertEqual(button.label, "Reading Options")
        button.tap()
        for item in ["List", "Pages", "Printed PDF", "Light", "Dark", "Gray", "Sepia"] {
            XCTAssertTrue(app.buttons[item].waitForExistence(timeout: 5), "Reading Options has no \(item)")
        }
        attachScreenshot("Reading Options, list")
        app.buttons["Pages"].tap()
        XCTAssertTrue(app.buttons["ayahActionsMenu"].firstMatch.waitForNonExistence(timeout: 8), "Pages did not open the pages")
        button.tap()
        XCTAssertTrue(app.buttons["Sepia"].waitForExistence(timeout: 5), "the pages' Reading Options has no background")
        attachScreenshot("Reading Options, pages")
        app.buttons["Pages"].tap()
        XCTAssertTrue(app.buttons["Sepia"].waitForNonExistence(timeout: 5), "the menu did not close")
        button.press(forDuration: 0.9)
        XCTAssertTrue(app.buttons["ayahActionsMenu"].firstMatch.waitForExistence(timeout: 8), "a hold did not go back to the list")
        app.terminate()
    }

    /// The arrows are there while the words are still being typed, in both readers (Abu, 2026-12-29: "I can't see back
    /// and forward buttons when searching in surahview or page"), and in the list a step stands on the next match.
    func testFindArrowsShowWhileTyping() {
        for layout in ["-quranListMode", "-quranPageMode"] {
            let app = launch(["-launchTabQuran", layout, "-displayQiraah", "", "-mushafPageLanguage", "arabic",
                              "-lastRead", "2:142", "-seedBool", "simpleMode=0,THEfirstLaunch=0,saveLastReadAyah=1"])
            let search = app.buttons["readerSearch"]
            XCTAssertTrue(search.waitForExistence(timeout: 20), "\(layout): no search in the reader")
            search.tap()
            let field = app.textFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5), "\(layout): the search did not open")
            field.typeText("qiblah")
            let next = app.buttons["findNext"]
            XCTAssertTrue(next.waitForExistence(timeout: 5), "\(layout): no arrows while typing")
            XCTAssertTrue(app.keyboards.firstMatch.exists, "\(layout): the keyboard went before a step was asked for")
            XCTAssertTrue(app.buttons["findPrevious"].isHittable, "\(layout): the keyboard covers the arrows")
            next.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "\(layout): the keyboard stayed over the match")
            attachScreenshot("Find arrows \(layout)")
            app.terminate()
        }
    }

    /// Simple Juz lists a surah under the juz it opens in; juz 2 and 5 have none, and show the one they begin inside
    /// (Abu, 2026-12-29: "No surha found in juz 2 for simple juz").
    func testSimpleJuzHasARowInJuzTwo() {
        let app = launch(["-launchTabQuran", "-quranSortMode", "simpleJuz", "-displayQiraah", "",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0,quranPageMode=0,quranGridMode=0"])
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[cd] %@", "2 starts at ayah 142")).firstMatch
        for _ in 0..<6 where !row.exists { app.swipeUp() }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "juz 2 is empty in Simple Juz")
        attachScreenshot("Simple Juz, juz 2")
        app.terminate()
    }

    /// The khatm's card says where to read next and opens it, in the list and in the tiles (Abu, 2026-12-29: "Make
    /// khatm surha look better list and grid").
    func testKhatmCardReadsOn() {
        for grid in [0, 1] {
            let app = launch(["-launchTabQuran", "-quranSortMode", "khatm", "-displayQiraah", "",
                              "-seedBool", "simpleMode=0,THEfirstLaunch=0,quranPageMode=0,khatmGroupByJuz=0,quranGridMode=\(grid)"])
            let next = app.buttons["khatmReadNext"]
            for _ in 0..<5 where !next.exists || !next.isHittable { app.swipeUp(velocity: .slow) }
            XCTAssertTrue(next.isHittable, "grid \(grid): the khatm has no place to read on from")
            XCTAssertTrue(app.buttons["khatmJuz30"].exists, "grid \(grid): the thirty juz are not on the card")
            attachScreenshot("Khatm, grid \(grid)")
            // A tap on a list that is still coasting from the swipe only stops it.
            Thread.sleep(forTimeInterval: 2)
            next.tap()
            XCTAssertTrue(app.buttons["readerTitleMenu"].waitForExistence(timeout: 10), "grid \(grid): it did not open the surah")
            app.terminate()
        }
    }

    /// The Legend, Reading Options and Settings are one item of the bar since 2026-12-26: each still has to
    /// answer its own tap.
    func testReaderBarButtonsEachOpenTheirOwn() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-displayQiraah", "", "-mushafPageLanguage", "arabic",
                          "-lastRead", "2:30", "-seedBool", "simpleMode=0,THEfirstLaunch=0,saveLastReadAyah=1"])
        let gear = app.navigationBars.buttons["Settings"].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 20), "no Settings in the bar")
        for button in [gear, app.buttons["readerModeButton"],
                       app.navigationBars.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Legend")).firstMatch] {
            XCTAssertGreaterThanOrEqual(button.frame.width, 40, "\(button.label) is too narrow to tap")
            XCTAssertGreaterThanOrEqual(button.frame.height, 40, "\(button.label) is too low to tap")
        }
        gear.tap()
        XCTAssertTrue(app.navigationBars.matching(NSPredicate(format: "identifier CONTAINS[c] 'Quran Settings'")).firstMatch
            .waitForExistence(timeout: 8), "the gear did not open Quran Settings")
        app.terminate()
    }

    /// How a list is ordered is a pill beside its title, on the letters and the 99 Names as on the surahs (Abu,
    /// 2026-12-26: "bring back the sort", "similar to how Quran sort works").
    func testLettersAndNamesSortFromTheirTitle() {
        for (page, orders) in [("arabicAlphabet", ["Similar Shapes", "Alphabetical"]),
                               ("namesOfAllah", ["Alphabetical", "By Theme", "By Number"])] {
            let app = launch(["-launchTabIslam", "-islamDestination", page, "-arabicPane", "letters",
                              "-seedBool", "simpleMode=0,THEfirstLaunch=0", "-seedInt", "gridModeIslamRaw=1"])
            let sort = app.buttons["Sort"].firstMatch
            sort.scrollIntoViewIfNeeded(in: app)
            XCTAssertTrue(sort.isHittable, "\(page): no sort beside the title")
            for order in orders {
                sort.scrollIntoViewIfNeeded(in: app)
                sort.tap()
                let choice = app.buttons[order].firstMatch
                XCTAssertTrue(choice.waitForExistence(timeout: 5), "\(page): the sort has no \(order)")
                choice.tap()
                let chosen = expectation(for: NSPredicate(format: "value ==[cd] %@", order), evaluatedWith: sort)
                XCTAssertEqual(XCTWaiter().wait(for: [chosen], timeout: 6), .completed, "\(page): \(order) was not taken")
                Thread.sleep(forTimeInterval: 1)
                attachScreenshot("Sort \(page) \(order)")
            }
            app.terminate()
        }
    }

    /// Every page of the Islam tab has the gear in the corner, and a lesson steps from the ends of its bottom bar
    /// (Abu, 2026-12-26: "consistency everywhere whether top bar bottom bar").
    func testLessonStepsAndSettingsFromItsBars() {
        let app = launch(["-launchTabIslam", "-islamDestination", "tajweedCourse", "-openTajweedLesson", "harakat",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] 'Next lesson'")).firstMatch
        let previous = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] 'Previous lesson'")).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 20), "no Next at the foot of a lesson")
        XCTAssertGreaterThan(next.frame.midY, app.frame.height * 0.7, "Next is not at the bottom")
        XCTAssertGreaterThan(next.frame.minX, previous.frame.maxX, "Previous and Next are not at the two ends")
        func lesson(_ number: Int) -> Bool {
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Lesson \(number) of")).firstMatch.waitForExistence(timeout: 8)
        }
        XCTAssertTrue(lesson(3))
        next.tap()
        XCTAssertTrue(lesson(4), "Next did not go on")
        previous.tap()
        XCTAssertTrue(lesson(3), "Previous did not go back")
        attachScreenshot("Lesson bars")
        openPageMenu(in: app, "a lesson")
        app.buttons["Islam Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars.matching(NSPredicate(format: "identifier CONTAINS[c] 'Islam Settings'")).firstMatch
            .waitForExistence(timeout: 8), "the menu did not open Islam Settings")
        app.terminate()
    }

    /// Opens a page's one ⋯, after checking that it is the only button at the right of its bar and stands in the
    /// corner (Design Grammar 9d), and that the menu is up.
    private func openPageMenu(in app: XCUIApplication, _ page: String) {
        let menu = app.navigationBars.buttons["pageMoreMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 20), "no ⋯ on \(page)")
        XCTAssertGreaterThan(menu.frame.midX, app.frame.width - 60, "the ⋯ of \(page) is not in the corner")
        let others = app.navigationBars.firstMatch.buttons.allElementsBoundByIndex
            // The bar wraps its button in one without a name, around the same place.
            .filter { $0.exists && $0.frame.midX > app.frame.width / 2 && $0.frame.width < 100 && !$0.frame.intersects(menu.frame) }
        XCTAssertTrue(others.isEmpty, "\(page) has other buttons at its right: \(others.map { "\($0.label) \($0.frame)" })")
        menu.tap()
        XCTAssertTrue(app.buttons["Islam Settings"].firstMatch.waitForExistence(timeout: 8), "no Islam Settings in the menu of \(page)")
    }

    /// Every page of the Islam tab has the same bar (Abu, 2026-12-29: "all places where share exists I want
    /// consistency between all of them"): one ⋯ in the corner with Share, Copy Link and Islam Settings in it, no gear
    /// or eye beside it, and Share opens the one share screen.
    func testEveryPageSharesFromItsOneMenu() {
        let pages: [(name: String, arguments: [String], english: Bool, share: String)] = [
            ("an article", ["-islamOpenArticle", "ReligionsNewProphetsView"], false, "Share Article"),
            ("the letters outside Arabic", ["-islamDestination", "arabicAlphabet", "-arabicTopic", "nonArabicLetters"], false, "Share Page"),
            ("a letter", ["-islamDestination", "arabicAlphabet", "-islamOpenLetter", "\u{067E}"], true, "Share Letter"),
            ("the Zakah calculator", ["-islamDestination", "zakahCalculator"], false, "Share Page"),
        ]
        for page in pages {
            let app = launch(["-launchTabIslam", "-seedBool", "simpleMode=0,THEfirstLaunch=0"] + page.arguments)
            openPageMenu(in: app, page.name)
            XCTAssertTrue(app.buttons["Copy Link"].firstMatch.exists, "no Copy Link on \(page.name)")
            let english = app.buttons.matching(NSPredicate(format: "label IN {'Hide English', 'Show English'}")).firstMatch
            XCTAssertEqual(english.exists, page.english, "Hide English on \(page.name)")
            attachScreenshot("Menu of \(page.name)")
            app.buttons["Share"].firstMatch.tap()
            XCTAssertTrue(app.navigationBars[page.share].waitForExistence(timeout: 10), "Share on \(page.name) did not open \(page.share)")
            for mode in ["Image", "Text", "Link"] {
                XCTAssertTrue(app.segmentedControls.buttons[mode].exists, "no \(mode) in the share of \(page.name)")
            }
            attachScreenshot("Share of \(page.name)")
            app.terminate()
        }
    }

    /// A practice is searched from the bottom, as a course is: the field narrows the page to the tests and drills
    /// it names, and a result opens.
    func testPracticeIsSearched() {
        let app = launch(["-launchTabIslam", "-islamDestination", "arabicPractice", "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20), "no search on a practice")
        XCTAssertGreaterThan(field.frame.midY, app.frame.height * 0.7, "the search is not at the bottom")
        field.tap()
        field.typeText("tanween")
        let result = app.buttons.matching(NSPredicate(format: "label CONTAINS[cd] 'Tanwin Then Wasl'")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 8), "the practice search found nothing for tanween")
        attachScreenshot("Practice search")
        result.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 8), "a result did not open")
        app.terminate()
    }

    /// The chapter pinned under a hadith reader's title opens Choose Chapter (Abu, 2026-12-25). It hangs
    /// under the navigation bar, where a bar has swallowed taps before, so the tap itself is the test.
    func testPinnedChapterOpensChooseChapter() {
        let app = launch(["-launchTabHadith", "-launchHadithOpen", "bukhari:20",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0,travelAutomatic=0"])
        let header = app.buttons["hadithChapterHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 15), "the chapter is not pinned under the title")
        header.tap()
        let picker = app.navigationBars.matching(NSPredicate(format: "identifier CONTAINS[cd] %@", "Choose Chapter")).firstMatch
        let title = app.staticTexts.matching(NSPredicate(format: "label ==[cd] %@", "Choose Chapter")).firstMatch
        // Long, for a Mac busy with other builds: a swallowed tap opens nothing however long this waits.
        XCTAssertTrue(picker.waitForExistence(timeout: 20) || title.exists, "a tap on the pinned chapter opened nothing")
        attachScreenshot("Choose Chapter from the pinned chapter")
    }

    /// A hold in select mode selects the run from the ayah checked last through the held one
    /// (2026-11-19): 112:1 checked, a hold on 112:3 checks 112:2 with it, an ayah nothing touched.
    /// A hold on the ayah the run ended at is a slow tap again and unchecks that ayah alone.
    func testSelectHoldSelectsTheRunOfAyahs() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "112:1", "-selectAyahsAt", "2",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        func eventually(_ condition: () -> Bool) -> Bool {
            for _ in 0..<20 {
                if condition() { return true }
                Thread.sleep(forTimeInterval: 0.15)
            }
            return condition()
        }

        let first = app.buttons["Select 112:1"]
        let second = app.buttons["Select 112:2"]
        let third = app.buttons["Select 112:3"]
        XCTAssertTrue(first.waitForExistence(timeout: 30), "select mode never started")
        XCTAssertTrue(second.exists && third.exists, "112:2 and 112:3 are not on screen with 112:1")
        Thread.sleep(forTimeInterval: 0.6)

        app.staticTexts["112:1"].tap()
        XCTAssertTrue(eventually { first.isSelected }, "the reference pill did not select 112:1")

        // 112:3's text, below its reference and its circle.
        let thirdText = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: app.frame.midX, dy: third.frame.maxY + 40))
        thirdText.press(forDuration: 1.0)
        let ranThrough = eventually { second.isSelected && third.isSelected }
        if !ranThrough { attachScreenshot("Select mode run") }
        XCTAssertTrue(ranThrough, "a hold on 112:3 did not select 112:2 and 112:3 with 112:1")
        XCTAssertTrue(first.isSelected, "the run unchecked the ayah it started from")

        thirdText.press(forDuration: 1.0)
        let endToggled = eventually { !third.isSelected }
        if !endToggled { attachScreenshot("Select mode run end") }
        XCTAssertTrue(endToggled, "a hold on the run's last ayah did not uncheck it")
        XCTAssertTrue(first.isSelected && second.isSelected, "that hold unchecked more than its own ayah")
        XCTAssertFalse(app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Keep Sheet Open")).firstMatch.exists,
                       "a hold opened the actions sheet in select mode")
    }

    /// Select Hadiths, the ayah list's select mode for a chapter (2026-11-19). A circle stands where
    /// each ⋯ was, so the menus cannot open mid-selection; a tap on the narration toggles the
    /// hadith; a hold on a later hadith checks the hadiths between, ones nothing touched, and opens
    /// no long-press menu; Done brings the ⋯ menus back.
    func testSelectHadithsTakesOverTheRows() {
        let app = launch(["-launchTabHadith", "-launchHadithOpen", "bukhari:20",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        func eventually(_ condition: () -> Bool) -> Bool {
            for _ in 0..<20 {
                if condition() { return true }
                Thread.sleep(forTimeInterval: 0.15)
            }
            return condition()
        }
        // Circles clear of the pinned chapter header and of the bottom bars.
        func visibleMarks() -> [XCUIElement] {
            app.buttons.matching(identifier: "hadithSelectionMark").allElementsBoundByIndex
                .filter { $0.isHittable && $0.frame.minY > 190 && $0.frame.maxY < app.frame.maxY - 260 }
                .sorted { $0.frame.minY < $1.frame.minY }
        }

        XCTAssertTrue(app.buttons["hadithActionsMenu"].firstMatch.waitForExistence(timeout: 15))
        // The chapter title, in the middle of the navigation bar, is the menu that starts select mode.
        let bar = app.navigationBars.firstMatch
        let titleY = bar.exists ? bar.frame.midY : 84
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: titleY)).tap()
        let select = app.buttons["Select Hadiths"]
        XCTAssertTrue(select.waitForExistence(timeout: 5), "the title menu has no Select Hadiths")
        select.tap()

        let anyMark = app.buttons.matching(identifier: "hadithSelectionMark").firstMatch
        XCTAssertTrue(anyMark.waitForExistence(timeout: 5), "select mode never started")
        Thread.sleep(forTimeInterval: 0.8)
        XCTAssertFalse(app.buttons["hadithActionsMenu"].exists, "the ⋯ menu is still on the rows in select mode")
        guard let started = visibleMarks().first else {
            attachScreenshot("Select Hadiths start")
            return XCTFail("no hadith's circle is on screen")
        }
        let startedLabel = started.label
        XCTAssertFalse(started.isSelected, "select mode started with a hadith checked")

        // A tap on the narration toggles the hadith.
        let startedText = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: app.frame.midX, dy: started.frame.maxY + 60))
        startedText.tap()
        let checked = eventually { app.buttons[startedLabel].isSelected }
        if !checked { attachScreenshot("Select Hadiths tap") }
        XCTAssertTrue(checked, "a tap on the text did not check the hadith")

        // A hadith is taller than the screen, so its neighbours' circles come by one at a time:
        // scroll to the next hadith's circle and leave it alone, scroll to the one after and hold
        // its text, then come back up. The one left alone is part of the run. Circles are looked up
        // again by their label after each scroll: an element found by its place in a query names
        // whatever sits at that place once the list has loaded or dropped a row.
        func scrollToMark(skipping seen: Set<String> = [], up: Bool = true, wanted: String? = nil) -> String? {
            for _ in 0..<12 {
                let match = visibleMarks().map(\.label).first { label in
                    if let wanted { return label == wanted }
                    return !seen.contains(label)
                }
                if let match { return match }
                if up { app.swipeUp(velocity: .slow) } else { app.swipeDown(velocity: .slow) }
                Thread.sleep(forTimeInterval: 1.2)
            }
            return nil
        }
        guard let betweenLabel = scrollToMark(skipping: [startedLabel]) else {
            attachScreenshot("Select Hadiths scroll")
            return XCTFail("the next hadith's circle never came on screen")
        }
        XCTAssertFalse(app.buttons[betweenLabel].isSelected, "a hadith nothing touched is already checked")
        guard let heldLabel = scrollToMark(skipping: [startedLabel, betweenLabel]) else {
            attachScreenshot("Select Hadiths scroll")
            return XCTFail("the hadith after it never came on screen")
        }
        Thread.sleep(forTimeInterval: 0.8)
        let held = app.buttons[heldLabel]
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: app.frame.midX, dy: held.frame.maxY + 40))
            .press(forDuration: 1.0)
        let heldChecked = eventually { held.isSelected }
        if !heldChecked { attachScreenshot("Select Hadiths hold") }
        XCTAssertTrue(heldChecked, "a hold did not check the held hadith")
        XCTAssertFalse(app.buttons["Study Hadith"].exists, "the hold opened the hadith's menu in select mode")
        guard scrollToMark(up: false, wanted: betweenLabel) != nil else {
            attachScreenshot("Select Hadiths run")
            return XCTFail("could not scroll back to the hadith between")
        }
        let ran = app.buttons[betweenLabel].isSelected
        if !ran {
            attachScreenshot("Select Hadiths run")
            print(app.debugDescription)
        }
        XCTAssertTrue(ran, "a hold did not select the hadith between the last pick and the held one")

        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["hadithActionsMenu"].firstMatch.waitForExistence(timeout: 5),
                      "Done did not bring the rows' menus back")
    }

    /// The grid switch is the ⋯ menu's HOLD since 2026-10-26 (a double tap made every plain tap wait
    /// out the double-tap interval, which read as lag; see `ShortcutMenu`).
    func testMoreMenuHoldChangesLayout() {
        let app = launch(["-launchTabQuran", "-seedBool", "simpleMode=0,THEfirstLaunch=0,quranGridMode=0"])
        let more = app.buttons["tabMoreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 15))
        more.press(forDuration: 0.7)
        XCTAssertFalse(app.buttons["Open a Random Sūrah"].exists, "the hold also opened More")
        more.tap()
        let changedToGrid = app.buttons["Grid"].waitForExistence(timeout: 5) && app.buttons["Grid"].isSelected
        if !changedToGrid {
            attachScreenshot("More after layout shortcut")
            print(app.debugDescription)
        }
        XCTAssertTrue(changedToGrid, "the hold did not switch to grid")
    }

    /// The ayah's ⋯ marks and studies it, with the long list behind More Actions; every way to play it is the ▶'s,
    /// Play From Ayah a menu in it, over Play This, By Word and Range at the foot (Abu, 2026-12-25 and 2026-12-29).
    func testAyahMenusSplitPlayingFromTheRest() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:1", "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        let menu = app.buttons["ayahActionsMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 15), "no ayah menu in the list reader")
        menu.tap()
        for item in ["Bookmark", "Copy", "Share", "Yellow", "See Tafsīr", "Study Āyah", "More Actions\u{2026}"] {
            XCTAssertTrue(app.buttons[item].waitForExistence(timeout: 5), "the ayah menu has no \(item)")
        }
        XCTAssertFalse(app.buttons["Play This"].exists, "the ayah's ⋯ still plays")
        XCTAssertFalse(app.buttons["Similar Āyahs"].exists, "the ayah menu still carries the long list")
        XCTAssertFalse(app.buttons["Select Text"].exists, "the ayah menu still carries the long list")

        // A color marks the ayah, and the menu names it the next time it opens; lifting it takes the name away.
        app.buttons["Yellow"].tap()
        XCTAssertTrue(app.buttons["Yellow"].waitForNonExistence(timeout: 5), "the menu stayed open over a color")
        menu.tap()
        let lift = app.buttons["Remove Highlight"]
        XCTAssertTrue(lift.waitForExistence(timeout: 5), "the menu does not know the ayah is highlighted")
        lift.tap()
        XCTAssertTrue(lift.waitForNonExistence(timeout: 5))

        let play = app.buttons["ayahPlayButton"].firstMatch
        XCTAssertTrue(play.waitForExistence(timeout: 5), "no play button on the ayah")
        play.tap()
        XCTAssertTrue(app.buttons["Play This"].waitForExistence(timeout: 5), "the play menu did not open")
        let from = app.buttons["Play From Āyah"]
        XCTAssertTrue(from.exists, "the play menu has no Play From Ayah")
        XCTAssertLessThan(from.frame.maxY, app.buttons["Play This"].frame.minY + 1, "Play This is not at the foot of the play menu")
        from.tap()
        let page = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Until' AND label CONTAINS[cd] 'Page'")).firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: 5), "Play From Ayah did not open")
        // A name on two lines holds a line break, so these are found by their last word.
        for end in ["Page", "rah", "Juz", "Quran"] {
            let until = NSPredicate(format: "label BEGINSWITH 'Until' AND label CONTAINS[cd] %@", end)
            XCTAssertTrue(app.buttons.matching(until).firstMatch.exists, "Play From Ayah has no end at: \(end)")
        }
    }


    // MARK: Pinch to zoom and the Signs legend (2026-11-01)

    /// A pinch out on an ayah's text zooms that ayah IN PLACE (no sheet, no menu): its translation line
    /// grows taller, and nothing else fires.
    func testAyahPinchZoomsAyahInPlace() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:2",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        let menu = app.buttons["ayahActionsMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 15))
        let query = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "praise"))
        let translation = query.firstMatch
        XCTAssertTrue(translation.waitForExistence(timeout: 5), "no translation line to pinch")
        translation.waitUntilStill()
        let before = translation.frame.height
        translation.pinch(withScale: 2.0, velocity: 2.0)
        Thread.sleep(forTimeInterval: 1.0)
        let after = query.firstMatch.frame.height
        if after < before * 1.3 {
            attachScreenshot("Ayah pinch")
            print(app.debugDescription)
        }
        XCTAssertGreaterThan(after, before * 1.3, "the pinch did not grow the ayah (\(before) -> \(after))")
        // Any row control still hittable: the FIRST match may have scrolled off above the grown ayah.
        XCTAssertTrue(app.buttons.matching(identifier: "ayahActionsMenu").allElementsBoundByIndex.contains { $0.isHittable },
                      "the pinch covered the reader with a sheet")
        XCTAssertFalse(app.buttons["Select Text"].exists, "the pinch opened the row actions")
        XCTAssertFalse(app.buttons["Play This"].exists, "the pinch opened the playback menu")
    }

    /// The same pinch on a hadith row grows its narration in place.
    func testHadithPinchZoomsHadithInPlace() {
        let app = launch(["-launchTabHadith", "-launchHadithOpen", "bukhari:20",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        XCTAssertTrue(app.buttons["hadithActionsMenu"].firstMatch.waitForExistence(timeout: 15))
        // A narration's English line that is on screen and clear of the bottom bars (a pinch there
        // reaches the system's home gesture instead).
        let query = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Narrated"))
        let floor = app.frame.maxY - 220
        func clearLine() -> XCUIElement? {
            query.allElementsBoundByIndex.first(where: { $0.isHittable && $0.frame.maxY < floor && $0.frame.minY > 150 })
        }
        // The chain card sits above the narration since 2026-11-15, which put hadith 20's English
        // under the bottom bars on arrival: scroll until a narration line is clear of them.
        var found = clearLine()
        for _ in 0..<4 where found == nil {
            app.swipeUp(velocity: .slow)
            // Until the list has settled: an element found by its place in the query names another
            // line once a row is loaded or dropped.
            Thread.sleep(forTimeInterval: 1.5)
            found = clearLine()
        }
        guard let line = found else {
            attachScreenshot("Hadith pinch target")
            return XCTFail("no narration line clear of the bars to pinch")
        }
        let label = line.label
        let before = line.frame.height
        line.pinch(withScale: 2.0, velocity: 2.0)
        Thread.sleep(forTimeInterval: 1.0)
        let after = app.staticTexts[label].firstMatch.frame.height
        if after < before * 1.3 {
            attachScreenshot("Hadith pinch")
            print(app.debugDescription)
        }
        XCTAssertGreaterThan(after, before * 1.3, "the pinch did not grow the hadith (\(before) -> \(after))")
        // The tab bar, which any sheet or menu would cover: a hadith grown this much can push every
        // row's ⋯ off the screen, which is what this used to look for.
        let tabReachable = app.tabBars.buttons["Hadith"].firstMatch.isHittable
        if !tabReachable { attachScreenshot("Hadith pinch cover") }
        XCTAssertTrue(tabReachable, "the pinch covered the list with a sheet")
        XCTAssertFalse(app.buttons["Share Hadith"].exists, "the pinch opened the hadith's menu")
    }

    /// The Legend's third page, Signs: the mushaf's stop signs, each row opening to what it asks.
    func testLegendSignsPageListsStopSigns() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:1",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        let legend = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Legend")).firstMatch
        XCTAssertTrue(legend.waitForExistence(timeout: 15), "no Legend button")
        legend.tap()
        let signs = app.buttons["Signs"].firstMatch
        XCTAssertTrue(signs.waitForExistence(timeout: 5), "the legend sheet has no Signs segment")
        signs.tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Mandatory Stop")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "no Mandatory Stop row")
        row.tap()
        let meaning = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Stop here.")).firstMatch
        let opened = meaning.waitForExistence(timeout: 5)
        if !opened {
            attachScreenshot("Legend signs")
            print(app.debugDescription)
        }
        XCTAssertTrue(opened, "the row did not open to its meaning")
        XCTAssertTrue(app.buttons["Learn About Waqf"].exists, "no door to the Waqf lesson")
    }

    /// A rule of the basic legend opens to its note AND an example ayah (2026-11-01): one ayah of the
    /// Hafs text with only that rule's letters colored, under its reference.
    func testLegendRuleRowShowsExample() {
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:1",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0"])
        let legend = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Legend")).firstMatch
        XCTAssertTrue(legend.waitForExistence(timeout: 15), "no Legend button")
        legend.tap()
        // The sheet remembers the page last looked at (the Signs test leaves it on Signs).
        let tajweed = app.buttons["Tajwīd"].firstMatch
        XCTAssertTrue(tajweed.waitForExistence(timeout: 5), "the legend sheet has no Tajweed segment")
        tajweed.tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Qalqalah")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "no Qalqalah row")
        row.tap()
        // The rule opens over its tile: its three strengths, each with a word of the Quran.
        let example = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Qalqalah Kubrā")).firstMatch
        let shown = example.waitForExistence(timeout: 5)
        if !shown {
            attachScreenshot("Legend rule example")
            print(app.debugDescription)
        }
        XCTAssertTrue(shown, "the open rule shows no example")
        XCTAssertTrue(example.label.contains("ٱلۡفَلَقِ"), "Qalqalah Kubra's example is not al-Falaq: \(example.label)")
    }

    /// Relaunches with the default riwayah seeded back: a seeded `displayQiraah` outlives the test on
    /// this simulator, and every other test here reads Hafs.
    private func restoreHafsAfterwards() {
        addTeardownBlock {
            let app = XCUIApplication()
            // `-settingsProbe` applies through the setters a moment after launch; "Hafs" is the default.
            app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-launchTabQuran",
                                   "-settingsProbe", "displayQiraah=Hafs@1"]
            app.launch()
            _ = app.wait(for: .runningForeground, timeout: 20)
            Thread.sleep(forTimeInterval: 4)
            app.terminate()
        }
    }

    /// The riwayah picker's Sort By (2026-11-01): Alphabetical lists every riwayah in one list, so
    /// Qalun is a row of the menu itself rather than a row of the Nafi submenu. The list reader shows
    /// its riwayah chip only in comparison mode or in a riwayah other than Hafs, so Warsh is seeded.
    func testRiwayahPickerSortsFlat() {
        restoreHafsAfterwards()
        // The riwayah is a `-settingsProbe` step (applied in-process a second after launch; the
        // launch helper's own wait covers it), not a `-seedBool` key.
        let app = launch(["-launchTabQuran", "-quranListMode", "-lastRead", "1:1",
                          "-seedBool", "simpleMode=0,THEfirstLaunch=0",
                          // The order this very test chooses below stays saved when a run is cut short.
                          "-seedString", "riwayahPickerSort=classical",
                          "-settingsProbe", "showQiraahDetails=1@1,displayQiraah=Warsh an Nafi@2"])
        // "Qirāʾah. Warsh ʿan Nāfiʿ": the chip says what it is before which one.
        let chip = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Warsh ʿan Nāfiʿ")).firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 15), "no riwayah chip in the reader's bar")
        chip.tap()
        let sortBy = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Sort By")).firstMatch
        XCTAssertTrue(sortBy.waitForExistence(timeout: 5), "the picker has no Sort By")
        // Default: the imams' submenus, Qalun inside Nafi's.
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Qālūn ʿan Nāfiʿ")).firstMatch.exists,
                       "Qalun is a top-level row in the Default order")
        sortBy.tap()
        let alphabetical = app.buttons["Alphabetical"].firstMatch
        XCTAssertTrue(alphabetical.waitForExistence(timeout: 5), "Sort By has no Alphabetical")
        alphabetical.tap()
        // The menu closes on the pick; reopen it.
        _ = chip.waitForExistence(timeout: 5)
        chip.tap()
        let qalun = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Qālūn ʿan Nāfiʿ")).firstMatch
        let flat = qalun.waitForExistence(timeout: 5)
        if !flat {
            attachScreenshot("Riwayah picker alphabetical")
            print(app.debugDescription)
        }
        XCTAssertTrue(flat, "Alphabetical did not list Qalun on the menu itself")
        // Back to Default so the simulator's other tests see the menu they expect.
        let sortAgain = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Sort By")).firstMatch
        if sortAgain.waitForExistence(timeout: 3) {
            sortAgain.tap()
            let byDefault = app.buttons["Default"].firstMatch
            if byDefault.waitForExistence(timeout: 3) { byDefault.tap() }
        }
    }
}

private extension XCUIElement {
    /// Scrolls the app until this element is on screen (a row further down a Settings list: a List
    /// row below the fold is not even in the hierarchy until it scrolls in).
    func scrollIntoViewIfNeeded(in app: XCUIApplication, tries: Int = 8) {
        var left = tries
        // Still before it is asked whether it can be tapped: in a list that is coasting the question itself fails.
        while !(exists && isHittable), left > 0 {
            app.swipeUp()
            waitUntilStill()
            left -= 1
        }
    }

    /// Drags a list a little further when this row stopped under the floating search bar or the tab bar, which count
    /// as "can be tapped" and take the tap (2026-12-28: Appearance, on the Settings tab as a list). A slow drag,
    /// held at its end, so nothing coasts.
    func liftAboveTheBars(in app: XCUIApplication) {
        guard exists, frame.maxY > app.frame.height * 0.75 else { return }
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
        waitUntilStill()
    }

    /// True once the element says it is the chosen one: a pick is announced a moment after the tap.
    func waitUntilSelected(timeout: TimeInterval = 5) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if exists, isSelected { return true }
            Thread.sleep(forTimeInterval: 0.2)
        }
        return false
    }

    /// Waits until this element's frame has stopped moving. A tap during a flick's deceleration only
    /// stops the scroll (the 2026-10-11 recordings: the Look and Feel tile took the tap a second after
    /// the swipe, while the list was still coasting, and nothing opened), and a fixed pause is not
    /// enough: a synthesized swipe coasts for two seconds or more.
    func waitUntilStill(timeout: TimeInterval = 5) {
        let deadline = Date().addingTimeInterval(timeout)
        var last = exists ? frame : .zero
        var still = 0
        while Date() < deadline, still < 3 {
            Thread.sleep(forTimeInterval: 0.25)
            let now = exists ? frame : .zero
            still = now == last ? still + 1 : 0
            last = now
        }
    }
}
