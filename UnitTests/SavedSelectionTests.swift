import XCTest
@testable import iPhone

/// Select mode on the lists of bookmarks and favorites, and the tab the app comes back to.
@MainActor
final class SavedSelectionTests: XCTestCase {
    private let selection = SavedSelection.shared

    override func tearDown() async throws { selection.end() }

    func testPickingOneListAtATime() {
        selection.begin(.ayahs, listed: ["2-255", "3-8", "18-10"])
        selection.toggle("3-8")
        XCTAssertEqual(selection.picked, ["3-8"])
        XCTAssertFalse(selection.hasAll)
        selection.toggleAll()
        XCTAssertEqual(selection.picked, ["2-255", "3-8", "18-10"])
        XCTAssertTrue(selection.hasAll)
        selection.toggleAll()
        XCTAssertTrue(selection.picked.isEmpty)
        // Another list starts with nothing ticked.
        selection.toggle("3-8")
        selection.begin(.surahs, listed: ["2", "18"])
        XCTAssertTrue(selection.picked.isEmpty)
        XCTAssertEqual(selection.kind, .surahs)
        selection.end()
        XCTAssertNil(selection.kind)
    }

    /// Only what was ticked goes, from the surahs, the names, the letters and the Islam tab alike.
    func testRemovesOnlyWhatWasTicked() throws {
        let settings = Settings.shared
        let kept = (settings.favoriteSurahs, settings.favoriteNameNumbers, settings.favoriteLetters)
        defer {
            settings.favoriteSurahs = kept.0
            settings.favoriteNameNumbers = kept.1
            settings.favoriteLetters = kept.2
        }
        settings.favoriteSurahs = [2, 18, 36]
        SavedKind.surahs.remove(["2", "36"])
        XCTAssertEqual(settings.favoriteSurahs, [18])

        settings.favoriteNameNumbers = [1, 2, 99]
        SavedKind.names.remove(["99"])
        XCTAssertEqual(settings.favoriteNameNumbers, [1, 2])

        settings.favoriteLetters = Array(standardArabicLetters.prefix(3))
        SavedKind.letters.remove([standardArabicLetters[0].letter])
        XCTAssertEqual(settings.favoriteLetters.map(\.letter), standardArabicLetters[1...2].map(\.letter))

        let resource = "journal", was = settings.isIslamResourceFavorite(resource)
        if !was { settings.toggleIslamResourceFavorite(resource) }
        SavedKind.resources.remove([resource])
        XCTAssertFalse(settings.isIslamResourceFavorite(resource))
        if was { settings.toggleIslamResourceFavorite(resource) }
    }

    func testRemovesTickedBookmarks() {
        let settings = Settings.shared
        let had = Set((1...3).filter { settings.isBookmarked(surah: 112, ayah: $0) })
        defer {
            for ayah in 1...3 where settings.isBookmarked(surah: 112, ayah: ayah) != had.contains(ayah) {
                settings.toggleBookmark(surah: 112, ayah: ayah)
            }
        }
        for ayah in 1...3 where !had.contains(ayah) { settings.toggleBookmark(surah: 112, ayah: ayah) }
        SavedKind.ayahs.remove(["112-1", "112-3"])
        XCTAssertFalse(settings.isBookmarked(surah: 112, ayah: 1))
        XCTAssertTrue(settings.isBookmarked(surah: 112, ayah: 2))
        XCTAssertFalse(settings.isBookmarked(surah: 112, ayah: 3))
    }

    /// A launch soon after leaving is a return; later it is a new visit.
    func testComesBackToTheTabThatWasLeft() throws {
        let name = "TabReturnTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let left = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(TabReturn.tab(now: left, in: defaults))
        TabReturn.left(on: "quran", at: left, in: defaults)
        XCTAssertEqual(TabReturn.tab(now: left.addingTimeInterval(60), in: defaults), "quran")
        XCTAssertEqual(TabReturn.tab(now: left.addingTimeInterval(TabReturn.limit - 1), in: defaults), "quran")
        XCTAssertNil(TabReturn.tab(now: left.addingTimeInterval(TabReturn.limit), in: defaults))
        // A window built again while the app lived on is the one that was left; a second one beside it is not.
        XCTAssertEqual(TabReturn.tab(besides: 0, now: left.addingTimeInterval(60), in: defaults), "quran")
        XCTAssertNil(TabReturn.tab(besides: 1, now: left.addingTimeInterval(60), in: defaults))
        XCTAssertNil(TabReturn.tab(besides: 0, now: left.addingTimeInterval(TabReturn.limit), in: defaults))
        // A clock set back is not a return.
        XCTAssertNil(TabReturn.tab(now: left.addingTimeInterval(-60), in: defaults))
        XCTAssertTrue(Settings.deviceOnlyStorageKeys.contains("tabLeftOn"), "where this device was left, never backed up")
    }

    /// A search held to one collection names it in the field, and its own way out is not the Reset button's.
    func testASearchOfTheBookmarksSaysSo() {
        var filters = QuranSearchFilters()
        XCTAssertNil(filters.collection)
        filters.libraries = [.bookmarks]
        XCTAssertEqual(filters.collection, .bookmarks)
        XCTAssertTrue(filters.hasSessionFilters)
        XCTAssertFalse(filters.hasOtherSessionFilters)
        filters.revelation = .makkan
        XCTAssertTrue(filters.hasOtherSessionFilters)
        filters.libraries = [.bookmarks, .favorites]
        XCTAssertNil(filters.collection)
    }
}
