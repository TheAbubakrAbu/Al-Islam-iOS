import XCTest

/// Crash sweep: one cold launch per screen, each opened by its DEBUG launch arguments (the same
/// "name|seconds|args" lines as Scripts/qa/screens.txt), a wait, a screenshot kept in the result
/// bundle, and a failure for every screen the app did not survive. Runs anywhere XCUITest does,
/// including "My Mac (Designed for iPad)", where the shell sweep cannot launch the app.
///
/// The full list comes in through the environment: `TEST_RUNNER_QA_SCREENS="$(cat Scripts/qa/screens.txt)"`
/// on the `xcodebuild test` line (xcodebuild strips the prefix). Without it the core list below runs.
/// `QA_SCREEN_FILTER=quran` keeps only the screens whose name contains that text, and
/// `QA_ORIENTATION=landscape` turns the device first (a simulator only: the app's own DEBUG
/// "-landscape" request is ignored on iPadOS 27, which leaves the orientation to the device).
/// `QA_SWIPES=6` then scrolls each screen six times, with a screenshot after each ("name-1" to "name-6"), for
/// the long pages nothing headless can scroll. A screen's `-qaTap "The Names in Pictures"` is not passed to the
/// app: the sweep taps the first button whose label starts with those words, for a page no launch flag opens.
/// `-qaTap 0.5,0.49` taps that point of the screen instead, for a page too full to search in time.
final class ScreenSweepTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
        // A page with an endless animation (the sky, a turning picture) never goes idle.
        MonkeyTests.skipQuiescenceWait()
    }

    func testEveryScreenSurvivesLaunch() throws {
        let environment = ProcessInfo.processInfo.environment
        var screens = SweepScreen.parse(environment["QA_SCREENS"] ?? SweepScreen.coreList)
        if let filter = environment["QA_SCREEN_FILTER"], !filter.isEmpty {
            screens = screens.filter { $0.name.localizedCaseInsensitiveContains(filter) }
        }
        XCTAssertFalse(screens.isEmpty, "no screens to sweep")
        if environment["QA_ORIENTATION"] == "landscape", !ProcessInfo.processInfo.isiOSAppOnMac {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        let swipes = Int(environment["QA_SWIPES"] ?? "") ?? 0
        var dead: [String] = []
        for screen in screens {
            let app = XCUIApplication()
            var arguments = screen.arguments
            var tap: String?
            if let at = arguments.firstIndex(of: "-qaTap"), arguments.indices.contains(at + 1) {
                tap = arguments[at + 1]
                arguments.removeSubrange(at ... at + 1)
            }
            app.launchArguments = ["-skipNotificationPrompt"] + arguments
            app.launch()
            // The cover lifts after 4-6 s; the per-screen wait is the shell sweep's, which already
            // allows for it. Waiting on `.runningForeground` first keeps a slow launch from reading
            // as a crash.
            _ = app.wait(for: .runningForeground, timeout: 20)
            Thread.sleep(forTimeInterval: screen.seconds)
            if let tap, let point = Self.point(tap) {
                app.coordinate(withNormalizedOffset: point).tap()
                Thread.sleep(forTimeInterval: 3)
            } else if let tap {
                let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", tap)).firstMatch
                if button.waitForExistence(timeout: 10) {
                    button.tap()
                    Thread.sleep(forTimeInterval: 3)
                } else {
                    XCTFail("\(screen.name): no button starting \"\(tap)\"")
                }
            }
            keep(screen.name)
            for swipe in 0 ..< swipes where app.state == .runningForeground {
                // Down the page's side margin, where no chart takes the finger, and slowly enough to stop where the finger does.
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.04, dy: 0.80))
                    .press(forDuration: 0.02, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.04, dy: 0.18)),
                           withVelocity: .fast, thenHoldForDuration: 0.1)
                Thread.sleep(forTimeInterval: 0.8)
                keep("\(screen.name)-\(swipe + 1)")
            }
            let alive = app.state == .runningForeground || app.state == .runningBackground
            if !alive {
                dead.append(screen.name)
                XCTFail("\(screen.name): the app is not running after \(screen.seconds) s (\(screen.arguments.joined(separator: " ")))")
            }
            app.terminate()
        }
        if environment["QA_ORIENTATION"] == "landscape", !ProcessInfo.processInfo.isiOSAppOnMac {
            XCUIDevice.shared.orientation = .portrait
        }
        let summary = XCTAttachment(string: "\(screens.count - dead.count) of \(screens.count) screens alive"
                                    + (dead.isEmpty ? "" : "; dead: \(dead.joined(separator: ", "))"))
        summary.name = "sweep summary"
        summary.lifetime = .keepAlways
        add(summary)
    }

    /// "0.5,0.49" as a point of the screen, each a share of its side.
    private static func point(_ text: String) -> CGVector? {
        let parts = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 2, text.allSatisfy({ $0.isNumber || $0 == "." || $0 == "," || $0 == " " }) else { return nil }
        return CGVector(dx: parts[0], dy: parts[1])
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

struct SweepScreen {
    let name: String
    let seconds: Double
    let arguments: [String]

    /// Twelve screens, one per tab root and the heaviest readers.
    static let coreList = """
    adhan|9|
    adhan-tracker|8|-openPrayerTracker
    adhan-qibla|8|-showBigQibla
    quran-list|8|-launchTabQuran -quranListMode -noAutoOpenMushaf
    quran-list-surah|9|-launchTabQuran -quranListMode -lastRead 2:255
    quran-page|10|-launchTabQuran -quranPageMode -lastRead 2:255
    quran-page-arabic|10|-launchTabQuran -quranPageMode -mushafPageLanguage arabic -lastRead 18:1
    quran-page-pdf|10|-launchTabQuran -quranPageMode -mushafPageLanguage pdf -lastRead 36:1
    hadith|8|-launchTabHadith
    islam|8|-launchTabIslam
    settings|8|-launchTabSettings
    settings-aboutYou|8|-showAboutYou
    """

    /// "name|seconds|args" lines; blank lines, "#" comments and "!" shell lines are skipped. The
    /// arguments are split like a shell does for the list's needs: spaces separate, double quotes
    /// group (`-displayQiraah "Warsh an Nafi"`, and `""` is an empty argument).
    static func parse(_ list: String) -> [SweepScreen] {
        list.split(whereSeparator: \.isNewline).compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#"), !line.hasPrefix("!") else { return nil }
            let parts = line.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 2 else { return nil }
            return SweepScreen(name: parts[0], seconds: Double(parts[1]) ?? 8,
                               arguments: parts.count > 2 ? words(parts[2]) : [])
        }
    }

    static func words(_ text: String) -> [String] {
        var words: [String] = []
        var current = ""
        var quoted = false
        var started = false
        for character in text {
            if character == "\"" {
                quoted.toggle()
                started = true
            } else if character == " " && !quoted {
                if started { words.append(current) }
                current = ""
                started = false
            } else {
                current.append(character)
                started = true
            }
        }
        if started { words.append(current) }
        return words
    }
}
