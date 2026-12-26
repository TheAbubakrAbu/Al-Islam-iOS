import XCTest
@testable import iPhone

/// A bookmark keeps the count it was made in (`BookmarkedAyah.qiraah`) and shows by the riwayah on screen, so it
/// stays on its words when the reader switches: Hafs's 2:255 is Warsh's 2:253 and 2:254.
@MainActor
final class BookmarkNumberingTests: XCTestCase {
    private let settings = Settings.shared
    private let warsh = Settings.Riwayah.warsh

    override func setUp() async throws {
        try await super.setUp()
        for _ in 0..<150 where QuranData.shared.quran.count < 114 { try await Task.sleep(nanoseconds: 200_000_000) }
        let riwayah = settings.displayQiraah, bookmarks = settings.bookmarkedAyahsData
        addTeardownBlock { @MainActor in
            Settings.shared.displayQiraah = riwayah
            Settings.shared.bookmarkedAyahsData = bookmarks
        }
        settings.displayQiraah = ""
        settings.removeAllBookmarks()
    }

    private func shown() -> [String] { settings.bookmarkedAyahsInMushafOrder.map(\.id) }

    func testABookmarkStaysOnItsWordsWhenTheRiwayahChanges() {
        settings.toggleBookmark(surah: 2, ayah: 255)
        settings.setBookmarkNote(surah: 2, ayah: 255, note: "Ayat al-Kursi")
        settings.setBookmarkHighlight(surah: 2, ayah: 255, color: AyahHighlightColor.allCases[0])

        settings.displayQiraah = warsh
        XCTAssertEqual(shown(), ["2-253"])
        XCTAssertTrue(settings.isBookmarked(surah: 2, ayah: 253))
        XCTAssertFalse(settings.isBookmarked(surah: 2, ayah: 255))
        XCTAssertEqual(settings.bookmarkNoteText(surah: 2, ayah: 253), "Ayat al-Kursi")
        XCTAssertNotNil(settings.bookmarkHighlight(surah: 2, ayah: 253))

        // And back, to the byte: a switch moves nothing that is stored.
        let stored = settings.storedBookmarks
        settings.displayQiraah = ""
        XCTAssertEqual(shown(), ["2-255"])
        XCTAssertEqual(settings.storedBookmarks, stored)
    }

    func testABookmarkMadeInWarshIsFoundInHafs() {
        settings.displayQiraah = warsh
        settings.toggleBookmark(surah: 2, ayah: 254)
        XCTAssertEqual(shown(), ["2-254"], "the second of the two stays where it was made")
        settings.displayQiraah = ""
        XCTAssertEqual(shown(), ["2-255"])
    }

    func testTwoAyahsThatAreOneInHafsShowAsOneWithBothNotes() {
        settings.displayQiraah = warsh
        settings.setBookmarkNote(surah: 2, ayah: 253, note: "First half")
        settings.setBookmarkNote(surah: 2, ayah: 254, note: "Second half")
        settings.toggleBookmark(surah: 3, ayah: 5)

        settings.displayQiraah = ""
        XCTAssertEqual(settings.bookmarkedAyahs.count, 2)
        let note = settings.bookmarkNoteText(surah: 2, ayah: 255)
        XCTAssertTrue(note.contains("First half") && note.contains("Second half"), note)

        // What is written here takes the place of both, and once.
        settings.setBookmarkNote(surah: 2, ayah: 255, note: "One note")
        XCTAssertEqual(settings.bookmarkNoteText(surah: 2, ayah: 255), "One note")
        settings.removeBookmarkNote(surah: 2, ayah: 255)
        XCTAssertFalse(settings.bookmarkHasNote(surah: 2, ayah: 255))
        settings.toggleBookmark(surah: 2, ayah: 255)
        XCTAssertFalse(settings.isBookmarked(surah: 2, ayah: 255))
        settings.displayQiraah = warsh
        XCTAssertEqual(shown(), ["3-5"], "both are gone, and nothing else")
    }

    func testBookmarksFromBeforeTakeTheRiwayahTheyWereMadeIn() throws {
        let old = [BookmarkedAyah(surah: 2, ayah: 255, note: "Kept")]
        let data = try Settings.encoder.encode(old)
        settings.bookmarkedAyahsData = data
        XCTAssertEqual(shown(), ["2-255"], "nothing moves on the screen it is read on")
        XCTAssertEqual(settings.bookmarkedAyahsData, data, "and reading writes nothing")

        settings.displayQiraah = warsh
        XCTAssertEqual(settings.storedBookmarks.map(\.qiraah), [""])
        XCTAssertEqual(shown(), ["2-253"])
        XCTAssertEqual(settings.bookmarkNoteText(surah: 2, ayah: 253), "Kept")
    }

    func testARiwayahOfTheSameCountChangesNoNumber() {
        settings.toggleBookmark(surah: 2, ayah: 255)
        settings.toggleBookmark(surah: 1, ayah: 7)
        settings.displayQiraah = Settings.Riwayah.shubah
        XCTAssertEqual(shown(), ["1-7", "2-255"])
    }

    func testRemovingByTheListTakesWhatItShowed() {
        settings.toggleBookmark(surah: 2, ayah: 255)
        settings.toggleBookmark(surah: 2, ayah: 253)
        settings.displayQiraah = warsh
        settings.removeBookmarks(["2-253"])
        settings.displayQiraah = ""
        XCTAssertEqual(shown(), ["2-253"], "Hafs's own 2:253 is Warsh's 2:251")
    }

    #if HAS_ICLOUD_BACKUP
    /// A backup from before says in its own settings which riwayah its numbers are in.
    func testAnOldBackupIsReadByItsOwnRiwayah() throws {
        let theirs = try Settings.encoder.encode([BookmarkedAyah(surah: 2, ayah: 253, note: "From Warsh")])
        let settled = try XCTUnwrap(Settings.settledBookmarks(theirs, riwayah: warsh))
        XCTAssertNil(Settings.settledBookmarks(settled, riwayah: ""), "settled once")

        settings.toggleBookmark(surah: 2, ayah: 253)
        let merged = CloudMergeRules.merged(local: ["bookmarkedAyahsData": settings.bookmarkedAyahsData],
                                            incoming: ["bookmarkedAyahsData": settled])
        settings.bookmarkedAyahsData = try XCTUnwrap(merged["bookmarkedAyahsData"] as? Data)
        XCTAssertEqual(shown(), ["2-253", "2-255"], "one number in two counts is two ayahs")
        XCTAssertEqual(settings.bookmarkNoteText(surah: 2, ayah: 255), "From Warsh")
    }
    #endif

    // MARK: Where the reader left off

    func testLastReadFollowsItsWords() async throws {
        let place = (settings.lastReadSurah, settings.lastReadAyah, ReadingState.shared.lastReadTimestampRaw)
        defer { ReadingState.shared.record(surah: place.0, ayah: place.1, at: place.2) }
        _ = QuranPlayer.shared
        ReadingState.shared.record(surah: 2, ayah: 255, at: 1_000)
        settings.displayQiraah = warsh
        for _ in 0..<100 where settings.lastReadAyah == 255 { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertEqual(settings.lastReadAyah, 253)
        XCTAssertEqual(ReadingState.shared.lastReadTimestampRaw, 1_000, "it was read when it was read")

        settings.displayQiraah = ""
        for _ in 0..<100 where settings.lastReadAyah == 253 { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertEqual(settings.lastReadAyah, 255)
    }

    /// Last Read moving to another surah files the place it left. History held only where a reader was OPENED,
    /// so reading on from 2:200 to 2:230 and then opening Ya-Sin left 2:230 nowhere at all.
    func testThePlaceLastReadLeavesGoesIntoHistory() {
        let place = (settings.lastReadSurah, settings.lastReadAyah, ReadingState.shared.lastReadTimestampRaw)
        let history = QuranPlayer.shared.readingHistory
        defer {
            ReadingState.shared.record(surah: place.0, ayah: place.1, at: place.2)
            QuranPlayer.shared.readingHistory = history
        }
        QuranPlayer.shared.readingHistory = []
        ReadingState.shared.record(surah: 2, ayah: 200, at: 1_000)
        settings.recordLastRead(surah: 2, ayah: 230)
        XCTAssertTrue(QuranPlayer.shared.readingHistory.isEmpty, "moving on inside a surah files nothing")
        settings.recordLastRead(surah: 36, ayah: 4)
        XCTAssertEqual(QuranPlayer.shared.readingHistory.first?.surahNumber, 2)
        XCTAssertEqual(QuranPlayer.shared.readingHistory.first?.ayahNumber, 230)
    }

    // MARK: The widgets' translation

    func testAWidgetCardHasTheMeaningOfItsOwnWords() throws {
        let surah = try XCTUnwrap(QuranData.shared.surah(2))
        let kursi = settings.quranWidgetAyahCard(surah: surah, ayah: surah.ayahs[254]).english
        XCTAssertFalse(kursi.isEmpty)
        settings.displayQiraah = warsh
        XCTAssertEqual(settings.quranWidgetAyahCard(surah: surah, ayah: surah.ayahs[252]).english, kursi)
    }
}
