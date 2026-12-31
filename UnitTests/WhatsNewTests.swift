import XCTest
@testable import iPhone

/// What's New's rules (WhatsNew.swift, 2026-12-09): which releases' notes a launch shows, and what it
/// records as seen.
final class WhatsNewTests: XCTestCase {
    private typealias Gate = WhatsNewGate

    private func release(_ version: String) -> WhatsNewRelease {
        WhatsNewRelease(version: version, items: [
            WhatsNewItem(id: "\(version)-x", symbol: "sparkles", tint: .green, title: "T", detail: "D"),
        ])
    }

    private lazy var catalog = [release("4.7"), release("4.6.8"), release("4.6.7"), release("4.6.5"), release("4.6.2")]

    private func versions(_ releases: [WhatsNewRelease]) -> [String] { releases.map(\.version) }

    func testNewInstallSeesNothing() {
        XCTAssertEqual(versions(Gate.releasesToShow(lastSeen: nil, installed: "4.6.8", isNewInstall: true, catalog: catalog)), [])
    }

    func testReaderFromBeforeTheFeatureSeesTheNewestNotesOnly() {
        XCTAssertEqual(versions(Gate.releasesToShow(lastSeen: nil, installed: "4.6.8", isNewInstall: false, catalog: catalog)), ["4.6.8"])
        XCTAssertEqual(versions(Gate.releasesToShow(lastSeen: "", installed: "4.6.8", isNewInstall: false, catalog: catalog)), ["4.6.8"])
    }

    func testOneUpdateShowsThatRelease() {
        XCTAssertEqual(versions(Gate.releasesToShow(lastSeen: "4.6.7", installed: "4.6.8", isNewInstall: false, catalog: catalog)), ["4.6.8"])
    }

    func testSeenAlreadyShowsNothing() {
        XCTAssertEqual(versions(Gate.releasesToShow(lastSeen: "4.6.8", installed: "4.6.8", isNewInstall: false, catalog: catalog)), [])
        XCTAssertEqual(versions(Gate.releasesToShow(lastSeen: "4.6.8.0", installed: "4.6.8", isNewInstall: false, catalog: catalog)), [],
                       "a trailing zero is the same version")
    }

    func testSkippedUpdatesShowTheNewestOnly() {
        let shown = Gate.releasesToShow(lastSeen: "4.6.0", installed: "4.7", isNewInstall: false, catalog: catalog)
        XCTAssertEqual(versions(shown), ["4.7"])
        XCTAssertEqual(shown.count, Gate.maxReleases)
    }

    /// Abu, 2026-12-30, of a release with 188 notes: "We have way too many things in what's new only do big important
    /// things and keep it to one or two lines". From 4.7.0 on; the releases before it had shipped.
    func testAReleaseIsTenBigThingsInALineOrTwoEach() {
        for release in WhatsNewCatalog.releases where !AppUpdateChecker.isVersion("4.7.0", newerThan: release.version) {
            XCTAssertLessThanOrEqual(release.items.count, 10, "\(release.version): only the big things, see the rule at the top of WhatsNewNotes.swift")
            for item in release.items {
                XCTAssertLessThanOrEqual(item.title.count, 32, "\(item.id): the title is one short line")
                XCTAssertLessThanOrEqual(item.detail.count, 90, "\(item.id): one or two lines")
                XCTAssertNotNil(FeatureArt.byNote[item.id], "\(item.id) has no picture")
            }
        }
    }

    func testNotesWrittenAheadOfTheInstalledVersionWait() {
        XCTAssertEqual(versions(Gate.releasesToShow(lastSeen: "4.6.5", installed: "4.6.8", isNewInstall: false, catalog: catalog)),
                       ["4.6.8"], "4.7's notes are for a version not installed yet")
    }

    func testAPatchWithoutNotesShowsNothingNew() {
        XCTAssertEqual(versions(Gate.releasesToShow(lastSeen: "4.6.8", installed: "4.6.9", isNewInstall: false, catalog: catalog)), [])
    }

    func testNumbersCompareAsNumbers() {
        let unordered = [release("4.6.10"), release("4.6.9")]
        XCTAssertEqual(versions(Gate.releasesToShow(lastSeen: "4.6.8", installed: "4.6.10", isNewInstall: false, catalog: unordered)),
                       ["4.6.10"])
    }

    func testRecordNeverGoesBack() {
        XCTAssertEqual(Gate.versionToRecord(installed: "4.6.8", stored: nil), "4.6.8")
        XCTAssertEqual(Gate.versionToRecord(installed: "4.6.8", stored: "4.6.7"), "4.6.8")
        XCTAssertEqual(Gate.versionToRecord(installed: "4.6.8", stored: "4.7"), "4.7", "an older TestFlight build keeps the newer record")
    }

    func testTheShippedNotesAreWellFormed() {
        let releases = WhatsNewCatalog.releases
        XCTAssertFalse(releases.isEmpty)
        XCTAssertEqual(versions(releases), versions(releases.sorted { AppUpdateChecker.isVersion($0.version, newerThan: $1.version) }),
                       "newest release first")
        XCTAssertEqual(Set(versions(releases)).count, releases.count, "one entry per version")
        let ids = releases.flatMap { $0.items.map(\.id) }
        XCTAssertEqual(Set(ids).count, ids.count, "item ids are unique")
        let installed = WhatsNewCenter.installedVersion
        for release in releases {
            XCTAssertFalse(release.items.isEmpty, "\(release.version) has no notes")
            for item in release.items {
                XCTAssertNotNil(UIImage(systemName: item.symbol), "\(item.id): no such SF Symbol")
                XCTAssertFalse(item.title.contains("\u{2014}") || item.detail.contains("\u{2014}"), "\(item.id): no em dashes")
            }
        }
        XCTAssertTrue(releases.contains { $0.version == installed },
                      "MARKETING_VERSION \(installed) has no What's New notes: add its release at the top of WhatsNewNotes.swift")
    }
}
