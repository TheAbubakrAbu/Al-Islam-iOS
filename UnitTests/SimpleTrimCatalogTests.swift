import XCTest
@testable import iPhone

/// The Simple Mode catalog (Docs/Product/Simple Mode v2 Design.md, section 5): every hideable thing is
/// one `SimpleTrim` case with exactly one entry, so the Simple Mode page and the checking script can
/// trust the table. These pin the table's shape, not any one view's behavior.
final class SimpleTrimCatalogTests: XCTestCase {
    func testEveryCaseHasOneEntryInOrder() {
        XCTAssertEqual(SimpleTrim.entries.map(\.trim), SimpleTrim.allCases)
    }

    func testTitlesAreUniqueAndNonEmpty() {
        let titles = SimpleTrim.entries.map(\.title)
        XCTAssertFalse(titles.contains { $0.isEmpty })
        XCTAssertEqual(Set(titles).count, titles.count)
    }

    func testEveryDoorReads() {
        for entry in SimpleTrim.entries {
            XCTAssertFalse(entry.door.text.isEmpty, "\(entry.trim) has a blank door")
            switch entry.door {
            case .moreMenu(let s), .settings(let s), .longPress(let s), .elsewhere(let s):
                XCTAssertFalse(s.isEmpty, "\(entry.trim) names no place")
            case .dropped:
                break
            }
        }
    }

    func testEverySurfaceHasAnEntry() {
        for surface in SimpleTrim.Surface.allCases {
            XCTAssertTrue(SimpleTrim.entries.contains { $0.surface == surface }, "\(surface) has no entry")
        }
    }

    func testGroupedFollowsSurfaceOrder() {
        XCTAssertEqual(SimpleTrim.grouped.map(\.surface), SimpleTrim.Surface.allCases)
    }

    func testDoorText() {
        XCTAssertEqual(SimpleTrim.Door.moreMenu("Today").text, "⋯ menu › Today")
        XCTAssertEqual(SimpleTrim.Door.settings("Prayer Settings › Optional Prayers").text,
                       "Settings › Prayer Settings › Optional Prayers")
        XCTAssertEqual(SimpleTrim.Door.longPress("Favorite").text, "Press and hold › Favorite")
        XCTAssertEqual(SimpleTrim.Door.elsewhere("the bottom pair").text, "The bottom pair")
        XCTAssertEqual(SimpleTrim.Door.dropped().text, "Dropped")
        XCTAssertEqual(SimpleTrim.Door.dropped("the figures").text, "Dropped: the figures")
    }

    func testUnlessKeepsTheControl() {
        let settings = Settings.shared
        let previous = settings.simpleMode
        // Turning Simple Mode on folds every Advanced switch (rule 9), so the host app's are put back.
        let storedAdvanced = Settings.AdvancedScreen.allCases.map { ($0.storageKey, UserDefaults.standard.object(forKey: $0.storageKey)) }
        defer {
            settings.simpleMode = previous
            for (key, value) in storedAdvanced {
                if let value {
                    UserDefaults.standard.set(value, forKey: key)
                } else {
                    UserDefaults.standard.removeObject(forKey: key)
                }
            }
        }

        settings.simpleMode = true
        XCTAssertFalse(settings.hides(.qadaRow, unless: true))
        XCTAssertTrue(settings.hides(.qadaRow, unless: false))

        settings.simpleMode = false
        XCTAssertFalse(settings.hides(.qadaRow, unless: true))
        XCTAssertFalse(settings.hides(.qadaRow, unless: false))
    }

    /// Pinned on purpose: a new hide is a new catalog case, and the number moves with it. 45 from
    /// 2026-11-18, when the Hadith tab's NARRATORS section got its case (`.hadithNarrators`): it had
    /// been reading the flag raw, which Scripts/check_simple_trims.py fails. 44 since 2026-11-25:
    /// `.wordOfDayTile` went with the tile it hid, when YOUR SUMMARY became lines and the Word of the
    /// Day stayed the capsule under them in both modes. 45 since 2026-12-06: `.qadaRow`, the Qada
    /// Prayers row Simple Mode leaves out of the Adhan tab's PRAYER TRACKER until a count is set up.
    /// 44 since 2026-12-13: `.sortRow` went, when the Quran tab's sort row started showing in Simple
    /// too and the ⋯ menu's copy of it was dropped. 45 since 2026-12-20: `.hadithGrades`, the Hadith
    /// tab's grades chart, which Simple Mode leaves to the Stats page until it is turned on.
    /// 44 since 2026-12-22: `.dateStepper` went, when the Adhan tab's day stepper moved behind the
    /// calendar button beside PRAYER TIMES for everyone. 42 later that day: `.quranTodayPill` and
    /// `.surahShuffle` went, when the Quran tab's More menu took Today and Random Surah for everyone.
    /// 36 since 2026-12-23: the calmer Quran reader is everyone's, so `.pageJuzLine`, `.topSurahPair`, `.ayahPlayMenu`,
    /// `.ayahLongMenu` and `.translationCaption` went, and `.playTestMode` with them, since Test Mode is in plain
    /// sight for everyone.
    /// 34 later that day: `.historyExpanders` and `.hadithTodayPill` went, when the Hadith tab's summary took the Quran
    /// tab's form for everyone.
    /// 33 since 2026-12-24: `.globalSearch` went, when the list reader's search took the pages' Page, Surah, Quran
    /// switch for everyone.
    /// 32 later that day: `.topChapterPair` went, when the hadith reader's top Previous and Next went for everyone.
    /// 31 later that day: `.mushafMeters` went with the page reader's progress bar, which only the layout with the
    /// search field at the bottom drew.
    func testCatalogCount() {
        XCTAssertEqual(SimpleTrim.allCases.count, 31)
    }
}
