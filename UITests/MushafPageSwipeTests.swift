import XCTest

/// A page of the mushaf is never drawn empty, and never as a loading symbol, when a finger turns to it: it is the page,
/// or for a moment the page's own lines (`MushafPageLines`), and the page follows.
///
/// Abu, 2026-12-12: "I NEVER WANT PROGRESS VIEW TO HAPPEN LIKE WHY DOES IT HAPPEN SOMETIMES WHEN I GO
/// THROUGH MULTIPLE PAGES"; and 2026-12-31: "any time it does need progress view instead show the skeleton
/// lines". A page's fit is made on a background lane, and a run of quick turns on a phone under load can
/// arrive before it. The pager tells each page whether it is on screen (`mushafPageOnScreen`).
///
/// The reader's scripted turns (`-pageTurnScript`) go through `MushafPagerView.Coordinator.show`; only
/// a real drag goes through the pager's gesture (`willTransitionTo`), which is where a page that was
/// prepared out of sight learns it is coming on screen. So this test swipes.
///
/// `-slowFits 2500` makes every background fit take two and a half seconds longer: the Mac behind the
/// simulator prepares pages faster than any finger turns them, and a test swipe takes about a second,
/// so with quicker fits the prepared pages keep ahead and the run proves nothing (350 ms: one page
/// late in 32 swipes). `-pageBlankProbe` puts the reader's own counts on an invisible element: pages
/// that came as their lines, pages the gesture brought in, and pages made on the spot.
final class MushafPageSwipeTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        if ProcessInfo.processInfo.isiOSAppOnMac || UIDevice.current.userInterfaceIdiom == .pad {
            throw XCTSkip("the phone's single page; iPad and Mac read a two-page spread")
        }
        MonkeyTests.skipQuiescenceWait()
    }

    /// Twelve quick turns forward from page 6, then four back, with the bars up.
    func testQuickSwipesFindThePageOrItsLines() {
        let app = launch([])
        let start = pageNumber(app)
        XCTAssertNotNil(start, "the mushaf's page pill is not on screen")
        let opened = probeCounts(app)
        turn(app, forward: true, times: 12)
        turn(app, forward: false, times: 4)
        assertPagesCame(app, afterSwipes: 16, since: opened)
        if let start, let end = pageNumber(app) {
            NSLog("MushafPageSwipeTests: page %d to page %d", start, end)
            XCTAssertGreaterThan(end, start, "the swipes forward did not turn the mushaf forward")
        }
    }

    // MARK: Helpers

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipNotificationPrompt", "-travelingMode", "0", "-launchTabQuran",
                               "-seedBool", "THEfirstLaunch=0",
                               "-quranPageMode", "-mushafPageLanguage", "arabic", "-displayQiraah", "",
                               "-lastRead", "2:30", "-pageBlankProbe", "-slowFits", "2500",
                               "-pageFitLog", "-windowTrace"] + arguments
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        // The launch cover sits over the reader for its first seconds (SurahSwapTests waits the same 8 s).
        Thread.sleep(forTimeInterval: 8)
        return app
    }

    /// A mushaf is bound on the right: the next page comes in from the LEFT, so forward is a drag to
    /// the right. The drag starts inside the page, clear of the screen edge's back gesture.
    private func turn(_ app: XCUIApplication, forward: Bool, times: Int) {
        let window = app.windows.firstMatch
        for _ in 0..<times {
            let from = window.coordinate(withNormalizedOffset: CGVector(dx: forward ? 0.25 : 0.75, dy: 0.5))
            let to = window.coordinate(withNormalizedOffset: CGVector(dx: forward ? 0.9 : 0.1, dy: 0.5))
            from.press(forDuration: 0.03, thenDragTo: to, withVelocity: .fast, thenHoldForDuration: 0)
            Thread.sleep(forTimeInterval: 0.2)
        }
    }

    private func pageNumber(_ app: XCUIApplication) -> Int? {
        let pill = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Page ")).firstMatch
        guard pill.waitForExistence(timeout: 8) else { return nil }
        return pill.label.split(whereSeparator: { !$0.isNumber }).first.flatMap { Int($0) }
    }

    /// The reader's own counts, off the probe's value ("lines=9 swipes=16 made=1").
    private func probeCounts(_ app: XCUIApplication) -> [String: Int] {
        let probe = app.descendants(matching: .any).matching(identifier: "mushafBlankProbe").firstMatch
        XCTAssertTrue(probe.waitForExistence(timeout: 8), "the blank-page probe is not on screen (-pageBlankProbe)")
        let value = (probe.value as? String) ?? ""
        var counts: [String: Int] = [:]
        for pair in value.split(separator: " ") {
            let parts = pair.split(separator: "=")
            if parts.count == 2, let count = Int(parts[1]) { counts[String(parts[0])] = count }
        }
        return counts
    }

    private func assertPagesCame(_ app: XCUIApplication, afterSwipes swipes: Int, since opened: [String: Int]) {
        // The page stopped on takes the place of its lines (its fit is slowed), and the probe's counts land.
        let lines = app.descendants(matching: .any).matching(identifier: "mushafPageLines")
        let middle = CGPoint(x: app.frame.midX, y: app.frame.midY), end = Date().addingTimeInterval(25)
        var waiting = true
        while waiting, Date() < end {
            Thread.sleep(forTimeInterval: 0.5)
            waiting = lines.allElementsBoundByIndex.contains { $0.frame.contains(middle) }
        }
        XCTAssertFalse(waiting, "the page stayed on its lines")
        let counts = probeCounts(app)
        NSLog("MushafPageSwipeTests: probe reads %@ after %d swipes",
              String(describing: counts.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }), swipes)
        // Most swipes must have turned a page, or the run proved nothing. Not all: a drag that begins
        // while the last slide is still settling can be swallowed by it.
        XCTAssertGreaterThanOrEqual(counts["swipes"] ?? 0, swipes / 2, "the swipes did not turn pages: \(counts)")
        // And the finger must have outrun the prepared pages at least once, or the cold path this
        // guards went unexercised (see `-slowFits` above): that page came as its lines.
        XCTAssertGreaterThan(counts["lines"] ?? 0, opened["lines"] ?? 0, "every page was ready before its swipe: \(counts)")
    }
}
