import XCTest
import Combine
import SwiftUI
import UIKit
@testable import iPhone

/// The publish contract of a stored setting (Performance Guide, section 18, Stage 1).
///
/// `Settings` used to keep its fields in `@AppStorage`, which inside an `ObservableObject` publishes
/// TWICE per write (the wrapper's own set plus SwiftUI's defaults-observer echo) and again for a
/// write of the value already stored. Every view observing `Settings` re-rendered for each. The
/// `@Setting` wrapper keeps the same key, the same default and the same standard-defaults storage,
/// and publishes exactly once, only when the value changes.
///
/// Hosted in iPhone.app, so `Settings.shared` is the live object: every test puts the value it
/// touched back.
@MainActor
final class SettingPublishTests: XCTestCase {
    private var originalHelper = false
    private var originalSortDirection = ""
    private var originalFavoriteLetters = Data()

    override func setUp() {
        super.setUp()
        // Let the debounced follow-ups of the previous test (a prayer refetch 150 ms after a Duha
        // flip) land before the counting starts, or they are counted here.
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        let settings = Settings.shared
        originalHelper = settings.showMuqattaatHelper
        originalSortDirection = settings.quranSortDirectionRaw
        originalFavoriteLetters = settings.favoriteLetterData
    }

    override func tearDown() {
        let settings = Settings.shared
        settings.showMuqattaatHelper = originalHelper
        settings.quranSortDirectionRaw = originalSortDirection
        settings.favoriteLetterData = originalFavoriteLetters
        super.tearDown()
    }

    /// Settings publishes while `work` runs, plus anything a defaults observer echoes on the next
    /// turns of the run loop (SwiftUI's `@AppStorage` echo is what this counts in the old shape).
    private func publishes(during work: () -> Void) -> Int {
        var count = 0
        let sink = Settings.shared.objectWillChange.sink { _ in count += 1 }
        work()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        sink.cancel()
        return count
    }

    func testChangedBoolWritePublishesExactlyOnce() {
        let settings = Settings.shared
        let flipped = !settings.showMuqattaatHelper
        XCTAssertEqual(publishes { settings.showMuqattaatHelper = flipped }, 1,
                       "one publish per changed write: no defaults-observer echo")
        XCTAssertEqual(settings.showMuqattaatHelper, flipped)
    }

    /// A view the announcement redraws at once reads the NEW value. Announced first and stored after, as `@Published`
    /// does it, the reader's switch from List to Printed PDF was drawn with the old layout about one time in four and
    /// stayed there (2026-12-23).
    func testTheValueIsStoredBeforeItIsAnnounced() {
        let settings = Settings.shared
        let flipped = !settings.showMuqattaatHelper
        var seen: Bool?
        let sink = settings.objectWillChange.sink { _ in seen = settings.showMuqattaatHelper }
        settings.showMuqattaatHelper = flipped
        sink.cancel()
        XCTAssertEqual(seen, flipped, "a redraw set off by the announcement would read the old value")
    }

    func testUnchangedWriteDoesNotPublish() {
        let settings = Settings.shared
        let same = settings.showMuqattaatHelper
        XCTAssertEqual(publishes { settings.showMuqattaatHelper = same }, 0,
                       "writing the stored value again changes nothing a view could show")
    }

    func testChangedStringWritePublishesExactlyOnce() {
        let settings = Settings.shared
        let next = settings.quranSortDirectionRaw == "descending" ? "ascending" : "descending"
        XCTAssertEqual(publishes { settings.quranSortDirectionRaw = next }, 1)
        XCTAssertEqual(settings.quranSortDirectionRaw, next)
    }

    func testChangedDataWritePublishesExactlyOnce() {
        let settings = Settings.shared
        let next = Data([0x01, 0x02, 0x03]) == settings.favoriteLetterData ? Data([0x04]) : Data([0x01, 0x02, 0x03])
        XCTAssertEqual(publishes { settings.favoriteLetterData = next }, 1)
        XCTAssertEqual(settings.favoriteLetterData, next)
    }

    /// Same storage as before: the key, the suite and the value shape a `defaults read` shows.
    func testWriteLandsInStandardDefaultsUnderTheSameKey() {
        let settings = Settings.shared
        let flipped = !settings.showMuqattaatHelper
        settings.showMuqattaatHelper = flipped
        XCTAssertEqual(UserDefaults.standard.object(forKey: "showMuqattaatHelper") as? Bool, flipped)
    }

    /// A raw defaults write (a restore, a `-seedBool`, a probe) shows through the property.
    func testRawDefaultsWriteIsVisibleThroughTheProperty() {
        let settings = Settings.shared
        let flipped = !settings.showMuqattaatHelper
        UserDefaults.standard.set(flipped, forKey: "showMuqattaatHelper")
        XCTAssertEqual(settings.showMuqattaatHelper, flipped)
    }

    /// A store that keeps its own defaults key (hadith favorites, the reading history, a sheet's
    /// draft) never publishes `Settings`: the only views that may show its value observe that store.
    func testRawWriteOfAForeignKeyDoesNotPublishSettings() {
        let key = "SettingPublishTests.foreignKey"
        defer { UserDefaults.standard.removeObject(forKey: key) }
        XCTAssertEqual(publishes { UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: key) }, 0)
    }

    /// A raw write of a SETTINGS key is the bulk-restore shape: the caller publishes once through
    /// `storedContentWasReplaced`, so the wrapper itself must stay silent.
    func testRawWriteOfASettingsKeyDoesNotPublishByItself() {
        let settings = Settings.shared
        let flipped = !settings.showMuqattaatHelper
        XCTAssertEqual(publishes { UserDefaults.standard.set(flipped, forKey: "showMuqattaatHelper") }, 0)
    }
}

/// A setting reaches the row that draws it, whoever its host is (2026-11-29).
///
/// `HadithRow` used to observe nothing: it took a snapshot of the hadith settings when it was built
/// and waited for a parent to build it again. That holds only where some ancestor observes the hadith
/// settings. The iPad and Mac detail column, an opened citation, the full-screen reader and the sheet
/// that shows one hadith have no such ancestor, so the hadith kept its old text size until the
/// screen was left and reopened (Abu: "English text doesn't change unless I leave"). The row
/// observes its own slices now, as `AyahRow` always has, and this is that promise, tested in the
/// worst host there is: one that observes nothing and is handed nothing new.
///
/// `python3 Scripts/qa/settings_observers.py --stale` holds every other view in the app to the same
/// rule from the source; this test is the proof that the rule is the right one.
@MainActor
final class SettingRedrawTests: XCTestCase {
    /// A host whose body SwiftUI has no reason to run twice: no observed object, no state, and the
    /// same two values every time.
    private struct StillHost: View {
        let book: HadithCatalogBook
        let hadith: HadithBookData.Hadith

        var body: some View {
            HadithRow(book: book, hadith: hadith)
                .equatable()
                .frame(width: 340)
        }
    }

    func testAHadithRowRedrawsForItsSizeInAHostThatObservesNothing() throws {
        let book = try XCTUnwrap(HadithCatalogBook.bySlug["bukhari"])
        let data = try XCTUnwrap(HadithStore.shared.book(book), "Sahih al-Bukhari's pack must open")
        let hadith = try XCTUnwrap(data.hadith(referenced: 13))

        let settings = Settings.shared
        let originalSize = settings.hadithEnglishFontSize
        let originalEnglish = settings.showHadithEnglish
        defer {
            settings.hadithEnglishFontSize = originalSize
            settings.showHadithEnglish = originalEnglish
        }
        settings.showHadithEnglish = true
        settings.hadithEnglishFontSize = 12

        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let host = UIHostingController(rootView: StillHost(book: book, hadith: hadith))
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }

        let fitting = CGSize(width: 340, height: CGFloat.greatestFiniteMagnitude)
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        let small = host.sizeThatFits(in: fitting).height
        XCTAssertGreaterThan(small, 60, "the row must have laid its hadith out")

        // Through the slider's own door: one write, one publish of the slice that owns the key.
        settings.hadithEnglishFontSize = 30
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        let large = host.sizeThatFits(in: fitting).height

        XCTAssertGreaterThan(large, small + 20,
                             "the hadith's English went from 12 pt to 30 pt and the row on screen did not grow: it is waiting for a parent to rebuild it")
    }

    /// The Quran reader asks its list whether a finger is on it. iOS 18 tells it so; before that it needs the list
    /// itself, which `ListFinder` looks for from an overlay. No simulator here runs an iOS that old (2026-12-26).
    func testTheListIsFoundForOlderSystems() async throws {
        var found: [UIScrollView] = []
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let list = List(0..<60, id: \.self) { Text("Row \($0)") }
            .overlay(ListFinder(found: { found.append($0) }).allowsHitTesting(false))
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        window.rootViewController = UIHostingController(rootView: list)
        window.isHidden = false
        defer { window.isHidden = true }

        let deadline = Date().addingTimeInterval(5)
        // Slept through, not run through a run loop: the finder looks again from the main queue, which waits for this
        // test to let go of it.
        while found.isEmpty, Date() < deadline { try await Task.sleep(nanoseconds: 100_000_000) }
        try await Task.sleep(nanoseconds: 1_500_000_000) // past its last look, and the rows are laid out
        XCTAssertEqual(found.count, 1, "the list must be handed over, and once")
        XCTAssertGreaterThan(try XCTUnwrap(found.first).contentSize.height, 844, "it must be the list with the rows in it")
    }
}
