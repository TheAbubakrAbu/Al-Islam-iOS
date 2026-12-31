import XCTest

/// Choose Surah, then a reading-mode switch, must keep the surah that was picked.
///
/// Two things sent the switch elsewhere (reported 2026-10-20 as "a 50/50"):
///
/// * The mark of the ayah the reader OPENED at survived the pick (a programmatic page turn keeps the
///   mark, so that a search hit keeps its own), and a mode switch lands on the marked ayah first: Read
///   as List after picking Ibrahim from al-Baqarah reopened al-Baqarah. A pick now clears the mark, and
///   the page reader drops any mark the page it lands on does not hold.
/// * 64 of the 114 surahs start partway down a mushaf page (al-Ma'idah opens on page 106 under an-Nisa;
///   al-Falaq on page 604 under al-Ikhlas), and the page reader reported the page's FIRST surah and ayah
///   as its position: the title, the header and the last read said the previous surah, and Read as List
///   opened it. The reader now reports the surah and ayah a navigation LANDED on, and only a real page
///   turn falls back to the page's first row (`SurahPageReader.pendingLanding`).
///
/// The picks are rows that are on screen when the sheet opens standing on the current surah (this
/// simulator's persisted search filters can hide every search lane, so the tests never search).
final class ChooseSurahModeSwitchTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad {
            throw XCTSkip("the phone's stack reader; iPad and Mac open surahs in columns")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    /// Page mode on al-Baqarah (page 2); Choose Surah picks al-Ma'idah (page 106, under an-Nisa): a far
    /// page turn. The title must name al-Ma'idah at once, and Read as List must open al-Ma'idah.
    func testPickedMidPageSurahThenReadAsListOpensThatSurah() {
        let app = launch(["-quranPageMode", "-mushafPageLanguage", "arabic", "-lastRead", "2:1", "-openSurahPicker"])
        pickSurah(app, 5)
        assertTitle(app, names: "Al-Māʾidah", after: "picking al-Ma'idah in page mode")
        switchReadingMode(app, to: "List")
        assertListShows(app, surah: 5)
        assertTitle(app, names: "Al-Māʾidah", after: "List")
    }

    /// Page mode on al-Ikhlas (page 604); Choose Surah picks al-Falaq on the SAME page: nothing turns,
    /// and the position still has to move onto al-Falaq.
    func testPickedSurahOnTheSamePageThenReadAsListOpensThatSurah() {
        let app = launch(["-quranPageMode", "-mushafPageLanguage", "arabic", "-lastRead", "112:1", "-openSurahPicker"])
        pickSurah(app, 113)
        assertTitle(app, names: "Al-Falaq", after: "picking al-Falaq on its own page")
        switchReadingMode(app, to: "List")
        assertListShows(app, surah: 113)
    }

    /// List mode on al-Ikhlas; Choose Surah picks al-Falaq; Read as Pages must open page 604 titled
    /// al-Falaq, not al-Ikhlas.
    func testPickedMidPageSurahThenReadAsPagesTitlesThatSurah() {
        let app = launch(["-quranListMode", "-lastRead", "112:1", "-openSurahPicker"])
        pickSurah(app, 113)
        assertListShows(app, surah: 113)
        switchReadingMode(app, to: "Pages")
        assertTitle(app, names: "Al-Falaq", after: "Pages")
        assertPage(app, 604)
    }

    /// The round trip: pages, list, pages again, all on al-Ma'idah.
    func testPickedMidPageSurahSurvivesTheRoundTrip() {
        let app = launch(["-quranPageMode", "-mushafPageLanguage", "arabic", "-lastRead", "2:1", "-openSurahPicker"])
        pickSurah(app, 5)
        switchReadingMode(app, to: "List")
        assertListShows(app, surah: 5)
        switchReadingMode(app, to: "Pages")
        assertTitle(app, names: "Al-Māʾidah", after: "the second Read as Pages")
        assertPage(app, 106)
    }

    // MARK: As a grid

    /// The sheet follows the Quran tab's grid (Abu, 2026-12-16). It was rows only for three months because
    /// the grid could not be scrolled, so it has to open on the surah being read, and a tapped tile has to
    /// be the surah that opens.
    func testTheGridOpensOnTheSurahBeingReadAndATilePicksItsSurah() {
        let app = launch(["-quranListMode", "-lastRead", "67:1", "-openSurahPicker"], grid: true)
        XCTAssertTrue(app.staticTexts["Choose Sūrah"].waitForExistence(timeout: 15), "the Choose Surah sheet did not open")
        let tile = surah(app, 67), beside = surah(app, 68)
        XCTAssertTrue(tile.waitForExistence(timeout: 5), "the grid did not open on Al-Mulk")
        XCTAssertTrue(tile.isHittable, "Al-Mulk is off the screen")
        XCTAssertEqual(tile.frame.midY, beside.frame.midY, accuracy: 2, "67 and 68 are not side by side: the sheet is not a grid")

        pickSurah(app, 68)
        assertTitle(app, names: "Al-Qalam", after: "tapping Al-Qalam's tile")
    }

    /// Scroll To Surah on a tile found by searching goes to its place in the grid, which stays a grid: the
    /// sheet has no button to bring one back.
    func testScrollToSurahStaysInTheGrid() {
        let app = launch(["-quranListMode", "-lastRead", "2:1", "-openSurahPicker", "-pickerSearch", "mulk"], grid: true)
        let tile = surah(app, 67)
        XCTAssertTrue(tile.waitForExistence(timeout: 15), "the search did not find Al-Mulk")
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(surah(app, 68).exists)

        tile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 1)
        let item = app.buttons["Scroll To Sūrah"].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5), "holding the tile did not open its menu")
        item.tap()

        let beside = surah(app, 68)
        XCTAssertTrue(beside.waitForExistence(timeout: 5), "the sheet did not scroll to Al-Mulk")
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(tile.isHittable, "Al-Mulk is off the screen")
        XCTAssertEqual(tile.frame.midY, beside.frame.midY, accuracy: 2, "the grid turned into a list")
    }

    // MARK: Helpers

    private func surah(_ app: XCUIApplication, _ id: Int) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Sūrah \(id),")).firstMatch
    }

    /// `switches`: settings to start with ("showArabicText=1,..."). The app reads one `-seedBool` alone.
    private func launch(_ arguments: [String], grid: Bool = false, switches: String = "") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-launchTabQuran",
                               "-seedBool", "quranGridMode=\(grid ? 1 : 0)" + (switches.isEmpty ? "" : "," + switches), "-quranSortMode", "surah",
                               "-seedString", "quranSortDirection=ascending"] + arguments
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        // The launch cover sits over the reader for its first seconds (SurahSwapTests waits the same 8 s).
        Thread.sleep(forTimeInterval: 8)
        return app
    }

    /// Taps the surah's row in the Choose Surah sheet (its spoken label opens "Surah 5, Al-Ma'idah, ...").
    /// The sheet opens standing on the current surah; the row is a few below it, and the list is lazy, so
    /// it is nudged up until the row exists and sits wholly inside the sheet's list band (between the
    /// title and the sort row), and the tap waits for the list to come to rest: a tap on a list that is
    /// still settling only stops it. The tap is a COORDINATE in the row's middle: `tap()` on the row
    /// element lands on the number badge, whose own tap gesture favorites the surah (the recording of
    /// the first run showed "Remove from favorites?" instead of a pick).
    private func pickSurah(_ app: XCUIApplication, _ id: Int) {
        let sheetTitle = app.staticTexts["Choose Sūrah"]
        XCTAssertTrue(sheetTitle.waitForExistence(timeout: 15), "the Choose Surah sheet did not open")
        let row = surah(app, id)
        let sort = app.buttons["Asc"]

        func band() -> (top: CGFloat, bottom: CGFloat) {
            let top = sheetTitle.exists ? sheetTitle.frame.maxY + 4 : app.frame.height * 0.55
            let bottom = sort.exists ? sort.frame.minY - 4 : app.frame.height * 0.84
            return (top, bottom)
        }
        func rowIsInBand() -> Bool {
            guard row.exists else { return false }
            let frame = row.frame, limits = band()
            return frame.minY >= limits.top && frame.maxY <= limits.bottom
        }
        func nudge(by fraction: CGFloat) {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.76))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.76 - fraction))
            from.press(forDuration: 0.1, thenDragTo: to)
            Thread.sleep(forTimeInterval: 0.8)
        }

        var nudges = 0
        while !rowIsInBand(), nudges < 24 {
            // A long pull while the row is not even mounted; a short one to seat it once it is.
            nudge(by: row.exists ? 0.07 : 0.16)
            nudges += 1
        }
        XCTAssertTrue(rowIsInBand(), "the row for surah \(id) could not be seated in the sheet")

        for attempt in 0..<2 {
            // At rest: the same frame twice in a row.
            var last = row.frame
            for _ in 0..<8 {
                Thread.sleep(forTimeInterval: 0.4)
                let now = row.frame
                if now == last { break }
                last = now
            }
            row.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5)).tap()
            // The pick is performed when the sheet has finished dismissing; the page turn follows.
            Thread.sleep(forTimeInterval: 4)
            if !sheetTitle.exists { return }
            NSLog("ChooseSurahModeSwitchTests: the sheet stayed open after tap %d on surah %d", attempt + 1, id)
        }
        XCTFail("the Choose Surah sheet is still open after tapping surah \(id)")
    }

    /// The title menu's pairs (Abu, 2026-12-29: "left and right Surah left and right juz and only on list left and right
    /// page"): the menu stays open from tap to tap and its names move with the reader. Then the next surah opens at its own
    /// first ayah, whatever was landed on in the one before it (it opened at 3:142 after 2:142 and a step to juz 3).
    func testTheTitleMenuStepsBySurahJuzAndPage() {
        var app = launch(["-quranListMode", "-lastRead", "2:142"])
        openTitleMenu(app)
        XCTAssertTrue(step(app, "Page 21").exists)
        // Under the star and Surah Info, with only Test Mode below; the list's arrows are up and down, the one before first.
        let previous = step(app, "1 Al-Fātiḥah").frame, next = step(app, "3 Āli .Imrān").frame
        XCTAssertLessThan(previous.midX, next.midX)
        XCTAssertGreaterThan(previous.minY, app.buttons["Sūrah Info"].frame.midY)
        XCTAssertLessThan(step(app, "Page 23").frame.midY, testMode(app).frame.midY)
        XCTAssertEqual(step(app, "Juz.? 3").frame.height, next.height, accuracy: 2, "the juz pair is another height than the surah pair")
        step(app, "Page 23").tap()
        XCTAssertTrue(step(app, "Page 24").waitForExistence(timeout: 5), "the menu closed, or did not move on to page 23")
        XCTAssertTrue(step(app, "Page 22").exists)
        step(app, "Juz.? 3").tap()
        XCTAssertTrue(step(app, "Page 43").waitForExistence(timeout: 5), "juz 3 begins on page 42")
        step(app, "3 Āli .Imrān").tap()
        XCTAssertTrue(step(app, "Page 51").waitForExistence(timeout: 5), "Ali Imran did not open at its beginning, page 50")
        step(app, "2 Al-Baqarah").tap()
        step(app, "1 Al-Fātiḥah").tap()
        XCTAssertTrue(step(app, "Page 2").waitForExistence(timeout: 5))
        let end = step(app, "First Sūrah")
        XCTAssertTrue(end.exists && !end.isEnabled, "nothing is before al-Fatihah, and the button says so")

        app = launch(["-quranPageMode", "-mushafPageLanguage", "arabic", "-lastRead", "60:1"])
        openTitleMenu(app)
        XCTAssertFalse(step(app, "Page 550").exists, "a page is turned by a swipe")
        // A mushaf turns to the right: what is next stands on the left.
        XCTAssertLessThan(step(app, "61 Aṣ-Ṣaff").frame.midX, step(app, "59 Al-Ḥashr").frame.midX)
        XCTAssertLessThan(step(app, "Juz.? 29").frame.midX, step(app, "Juz.? 27").frame.midX)
        step(app, "Juz.? 29").tap()
        XCTAssertTrue(step(app, "Juz.? 30").waitForExistence(timeout: 8))
        XCTAssertTrue(step(app, "68 Al-Qalam").exists, "juz 29 opens on al-Mulk")
    }

    /// Reading Options in the list: each of the texts is a switch, and the menu stays open under it; the font is chosen
    /// there, and Customize opens the English's own page (Abu, 2026-12-30).
    func testReadingOptionsTurnTheListsTextsOnAndOff() {
        // The switches are saved: whatever becomes of this test, the ones after it find the Arabic on.
        addTeardownBlock { [self] in
            _ = launch([], switches: "showArabicText=1,showEnglishSaheeh=1,showEnglishMustafa=0,showTransliteration=1")
        }
        let app = launch(["-quranListMode", "-lastRead", "94:6"],
                         switches: "showArabicText=1,showEnglishSaheeh=1,showEnglishMustafa=0,showTransliteration=0")
        let menu = app.buttons["readerModeButton"]
        XCTAssertTrue(menu.waitForExistence(timeout: 15), "no Reading Options on screen")
        Thread.sleep(forTimeInterval: 3)
        menu.tap()
        let clear = app.buttons["Clear Quran"].firstMatch, saheeh = app.buttons["Ṣaḥīḥ"].firstMatch
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "Reading Options has no Clear Quran")
        clear.tap()
        XCTAssertTrue(saheeh.waitForExistence(timeout: 2), "the menu closed")
        saheeh.tap()
        app.buttons["Arabic"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(clear.isEnabled, "the last text on can be turned off")
        app.buttons["Arabic"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Arabic Font'")).firstMatch.waitForExistence(timeout: 5),
                      "no Arabic font in Reading Options")
        app.buttons["Customize"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["English Text"].waitForExistence(timeout: 8), "Customize did not open the English's page")
        XCTAssertTrue(app.steppers.firstMatch.waitForExistence(timeout: 5), "no size of its own for a line that is on")
        // An open menu hides the reader from the test, so what the switches did is looked at once it is alone again.
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Clear Quran (Mustafa Khattab)"].firstMatch.waitForExistence(timeout: 5), "the Clear Quran did not come on")
        XCTAssertFalse(app.staticTexts["Saheeh International"].firstMatch.exists, "Saheeh International is still on")
    }

    private func openTitleMenu(_ app: XCUIApplication) {
        let title = app.buttons["readerTitleMenu"]
        XCTAssertTrue(title.waitForExistence(timeout: 15), "no reader on screen")
        Thread.sleep(forTimeInterval: 3)
        title.tap()
        XCTAssertTrue(app.buttons["Choose Sūrah"].waitForExistence(timeout: 5), "the title opened no menu")
    }

    /// A side of a pair, by all of its name ("Page 2" is not "Page 21"). A menu has no other label for it: which side it
    /// is, is where it stands.
    private func step(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label MATCHES %@", name)).firstMatch
    }

    private func testMode(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Test Mode'")).firstMatch
    }

    /// Opens Reading Options and taps List, Pages or Printed PDF.
    private func switchReadingMode(_ app: XCUIApplication, to item: String) {
        let menu = app.buttons["readerModeButton"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "no Reading Options on screen")
        menu.tap()
        let button = app.buttons[item].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Reading Options has no \(item)")
        button.tap()
        Thread.sleep(forTimeInterval: 4)
    }

    /// The reader's title names `name`: the title menu's label carries the surah's number, names and
    /// meaning, and the name also stands as text in the bar.
    private func assertTitle(_ app: XCUIApplication, names name: String, after context: String) {
        let title = app.buttons["readerTitleMenu"]
        XCTAssertTrue(title.waitForExistence(timeout: 10), "no reader title menu after \(context)")
        NSLog("ChooseSurahModeSwitchTests: after %@ the title reads \"%@\"", context, title.label)
        let text = app.staticTexts[name]
        let inBar = text.exists && text.frame.midY < app.frame.height * 0.15
        XCTAssertTrue(title.label.contains(name) || inBar,
                      "after \(context) the title reads \"\(title.label)\", not \(name)")
    }

    /// The mushaf footer shows this page.
    private func assertPage(_ app: XCUIApplication, _ page: Int) {
        let pill = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Page \(page)")).firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 8), "the mushaf is not on page \(page)")
    }

    /// The list reader is on screen showing rows of `surah` and of no other (every row carries a
    /// "surah:ayah" label; a mushaf page carries none).
    private func assertListShows(_ app: XCUIApplication, surah: Int) {
        var seen: Set<String> = []
        let deadline = Date().addingTimeInterval(8)
        repeat {
            seen = []
            if let snapshot = try? app.snapshot() {
                visit(snapshot) { element in
                    guard element.elementType == .staticText, element.frame.intersects(app.frame),
                          element.label.range(of: #"^\d+:\d+$"#, options: .regularExpression) != nil else { return }
                    seen.insert(String(element.label.split(separator: ":")[0]))
                }
            }
            if !seen.isEmpty { break }
            Thread.sleep(forTimeInterval: 0.5)
        } while Date() < deadline
        XCTAssertEqual(seen, ["\(surah)"], "expected the list rows of surah \(surah), saw surahs \(seen.sorted())")
    }

    private func visit(_ element: XCUIElementSnapshot, _ body: (XCUIElementSnapshot) -> Void) {
        body(element)
        for child in element.children { visit(child, body) }
    }
}
