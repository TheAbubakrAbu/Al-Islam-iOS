import XCTest
@testable import iPhone

/// The pulse, the notices and the Undo behind them, and the app icon's quick actions (2026-12-16).
@MainActor
final class ConfirmFeedbackTests: XCTestCase {

    // MARK: - The pulse

    /// An icon pulses for the mark that was just saved, and for no other.
    func testOnlyTheMarkJustSavedIsFresh() {
        SaveMoment.note(.ayah(surah: 112, ayah: 2))
        XCTAssertTrue(SaveMoment.isFresh(.ayah(surah: 112, ayah: 2)))
        XCTAssertFalse(SaveMoment.isFresh(.ayah(surah: 112, ayah: 3)))
        XCTAssertFalse(SaveMoment.isFresh(.surah(112)))
    }

    /// A row that scrolls in later was not just saved.
    func testAMarkStopsBeingFresh() {
        SaveMoment.note(.surah(18))
        XCTAssertFalse(SaveMoment.isFresh(.surah(18), at: Date().addingTimeInterval(SaveMoment.freshness + 0.01)))
    }

    /// The card's circle and the history grid's cell name a prayer by its day, whatever the hour.
    func testAPrayerSlotIsNamedByItsDay() {
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
        let evening = Calendar.current.date(bySettingHour: 21, minute: 30, second: 0, of: Date())!
        let dayBefore = Calendar.current.date(byAdding: .day, value: -1, to: noon)!
        XCTAssertEqual(SavedMark.prayerSlot("Fajr", on: noon), .prayerSlot("Fajr", on: evening))
        XCTAssertNotEqual(SavedMark.prayerSlot("Fajr", on: noon), .prayerSlot("Fajr", on: dayBefore))
    }

    // MARK: - The notices

    /// `current` is set a turn after the notice is asked for, so the card is seen arriving.
    private func settle() async {
        try? await Task.sleep(nanoseconds: 80_000_000)
    }

    func testUndoRunsOnceAndSaysSo() async {
        var undone = 0
        AppNotice.shared.removed("Note removed") { undone += 1 }
        await settle()
        XCTAssertNotNil(AppNotice.shared.current?.undo)
        AppNotice.shared.undoCurrent()
        await settle()
        XCTAssertEqual(undone, 1)
        XCTAssertNil(AppNotice.shared.current?.undo, "Restored is only said, not undone")
        AppNotice.shared.undoCurrent()
        XCTAssertEqual(undone, 1)
        AppNotice.shared.dismiss()
    }

    /// The copy is said every time, and takes the place of an Undo still on show.
    func testACopyIsSaid() async {
        AppClipboard.copy("Bismillah", countsForReview: false)
        await settle()
        XCTAssertNotNil(AppNotice.shared.current)
        XCTAssertNil(AppNotice.shared.current?.undo)
        XCTAssertEqual(UIPasteboard.general.string, "Bismillah")
        AppNotice.shared.dismiss()
        XCTAssertNil(AppNotice.shared.current)
    }

    // MARK: - Undo puts back exactly what went

    func testAnAyahNoteComesBack() async throws {
        let settings = Settings.shared
        let saved = settings.bookmarkedAyahsData
        defer { settings.bookmarkedAyahsData = saved }

        settings.setBookmarkNote(surah: 114, ayah: 6, note: "From jinn and mankind")
        settings.removeBookmarkNoteWithUndo(surah: 114, ayah: 6)
        XCTAssertFalse(settings.bookmarkHasNote(surah: 114, ayah: 6))
        XCTAssertTrue(settings.isBookmarked(surah: 114, ayah: 6), "the bookmark stays")
        await settle()
        AppNotice.shared.undoCurrent()
        XCTAssertEqual(settings.bookmarkedAyah(surah: 114, ayah: 6)?.note, "From jinn and mankind")
        AppNotice.shared.dismiss()
    }

    /// Never over a note written since, and never onto an ayah unbookmarked since.
    func testAnAyahNoteIsNotPutOverANewerOne() {
        let settings = Settings.shared
        let saved = settings.bookmarkedAyahsData
        defer { settings.bookmarkedAyahsData = saved }

        settings.setBookmarkNote(surah: 114, ayah: 6, note: "Newer")
        settings.restoreBookmarkNote("Older", surah: 114, ayah: 6)
        XCTAssertEqual(settings.bookmarkedAyah(surah: 114, ayah: 6)?.note, "Newer")

        settings.toggleBookmark(surah: 114, ayah: 6)
        XCTAssertFalse(settings.isBookmarked(surah: 114, ayah: 6))
        settings.restoreBookmarkNote("Older", surah: 114, ayah: 6)
        XCTAssertFalse(settings.isBookmarked(surah: 114, ayah: 6))
    }

    func testAHadithNoteComesBack() throws {
        let store = HadithUserData.shared
        let book = try XCTUnwrap(HadithCatalogBook.bySlug["nawawi40"] ?? HadithCatalogBook.bySlug.values.first)
        // A number no book has, so nothing the reader kept is touched.
        let hadith = HadithBookData.Hadith(id: 999_999, idInBook: 999_999, chapterId: 1, arabic: "",
                                           english: .init(narrator: "", text: ""))
        defer { store.removeBookmarks(["\(book.slug)|999999"]) }

        store.setNote(book: book, hadith: hadith, note: "Intentions")
        store.removeNote(slug: book.slug, idInBook: 999_999)
        XCTAssertNil(store.note(slug: book.slug, idInBook: 999_999))
        store.restoreNote("Intentions", slug: book.slug, idInBook: 999_999)
        XCTAssertEqual(store.note(slug: book.slug, idInBook: 999_999), "Intentions")
        store.restoreNote("Older", slug: book.slug, idInBook: 999_999)
        XCTAssertEqual(store.note(slug: book.slug, idInBook: 999_999), "Intentions")
    }

    /// A kept reflection comes back in its own place, once.
    func testAReflectionComesBackWhereItWas() throws {
        let store = SavedReflectionsStore.shared
        let cards = (1 ... 3).map { number in
            SavedReflection(id: "test-\(number)", key: "test:\(number)", kind: "ayah", arabic: "",
                            english: "Card \(number)", source: "Test", savedAt: Date())
        }
        defer { cards.forEach { store.remove(id: $0.id) } }
        for (index, card) in cards.enumerated() { store.restore(card, at: index) }
        XCTAssertEqual(store.items.prefix(3).map(\.id), cards.map(\.id))

        store.remove(id: "test-2")
        store.restore(cards[1], at: 1)
        XCTAssertEqual(store.items.prefix(3).map(\.id), cards.map(\.id))
        store.restore(cards[1], at: 0)
        XCTAssertEqual(store.items.filter { $0.id == "test-2" }.count, 1)
    }

    func testAConversationComesBackOnce() {
        let store = AskAIConversation.shared
        let chat = AskAIConversation.SavedChat(messages: [], topic: nil, updated: Date())
        defer { store.deleteRecent(chat.id) }
        store.restoreRecent(chat, at: 0)
        store.restoreRecent(chat, at: 0)
        XCTAssertEqual(store.recentChats.filter { $0.id == chat.id }.count, 1)
        XCTAssertEqual(store.recentChats.first?.id, chat.id)
    }

    // MARK: - Quick actions

    func testQuickActionsNameThemselvesAndNothingElse() {
        for action in QuickAction.allCases {
            XCTAssertEqual(QuickAction(type: action.type), action)
        }
        XCTAssertNil(QuickAction(type: "search"))
        XCTAssertNil(QuickAction(type: AppIdentifiers.bundleIdentifier + ".quick.somethingElse"))
        XCTAssertLessThanOrEqual(QuickAction.available.count, 4, "the system shows four")
    }

    func testTheMenuIsWritten() throws {
        QuickAction.refresh()
        let items = try XCTUnwrap(UIApplication.shared.shortcutItems)
        XCTAssertEqual(items.map(\.type), QuickAction.available.map(\.type))
        XCTAssertTrue(items.allSatisfy { !$0.localizedTitle.isEmpty && $0.icon != nil })
    }

    /// The delegate that hears them is the app's windows' alone: CarPlay keeps the scene Info.plist names.
    func testOnlyWindowsGetTheQuickActionDelegate() throws {
        let window = try XCTUnwrap(AppDelegate.sceneConfiguration(for: .windowApplication))
        XCTAssertTrue(window.delegateClass == QuickActionSceneDelegate.self)
        let car = try XCTUnwrap(AppDelegate.sceneConfiguration(for: .carTemplateApplication))
        XCTAssertEqual(car.name, "CarPlay")
        XCTAssertNotNil(car.delegateClass, "read from Info.plist by its name")
        XCTAssertFalse(car.delegateClass == QuickActionSceneDelegate.self)
    }
}
