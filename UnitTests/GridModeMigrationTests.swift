import XCTest
@testable import iPhone

/// The grid switches' split (2026-10-10, `Settings.migrateGridModes`): every screen keeps its own
/// grid/list choice, and the update itself changes nothing on screen. Until then the Quran tab's switch
/// was the fallback four other screens followed, and the Hadith chapters read the collections' key with
/// the opposite default.
///
/// And the defaults themselves: every screen with the switch opens as a grid until chosen (Abu,
/// 2026-11-15: "Use grid mode everywhere default"). The Quran tab was a list from 2026-11-13 until
/// then, and the Hadith chapters a list from the start; neither default pulls on another screen.
@MainActor
final class GridModeMigrationTests: XCTestCase {
    private let keys = ["quranGridMode", "hadithGridMode", "hadithChapterGridMode", "gridModesPerScreenMigrated"]
        + Settings.gridModeFollowerKeys
    private var saved: [String: Any] = [:]

    override func setUp() {
        super.setUp()
        let defaults = UserDefaults.standard
        saved = [:]
        for key in keys {
            if let value = defaults.object(forKey: key) { saved[key] = value }
            defaults.clearForTest(key)
        }
    }

    override func tearDown() {
        let defaults = UserDefaults.standard
        for key in keys {
            if let value = saved[key] { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
        }
        super.tearDown()
    }

    func testAListUserKeepsTheirListsEverywhere() {
        // The old fallback showed this person lists on all four screens; after the split it still does.
        UserDefaults.standard.set(false, forKey: "quranGridMode")
        Settings.migrateGridModes()
        for key in Settings.gridModeFollowerKeys {
            XCTAssertEqual(UserDefaults.standard.object(forKey: key) as? Int, 0, key)
        }
        let settings = Settings.shared
        XCTAssertFalse(settings.islamGridMode)
        XCTAssertFalse(settings.arabicGridMode)
        XCTAssertFalse(settings.namesGridMode)
        XCTAssertFalse(settings.settingsGridMode)
    }

    func testTheQuranTabNoLongerMovesTheOtherScreens() {
        Settings.migrateGridModes()
        let settings = Settings.shared
        XCTAssertTrue(settings.islamGridMode, "a fresh install is grid, the default")
        // Flipping the Quran tab to lists (or a Scroll To Surah, before the fix) used to take these along.
        UserDefaults.standard.set(false, forKey: "quranGridMode")
        XCTAssertTrue(settings.islamGridMode)
        XCTAssertTrue(settings.arabicGridMode)
        XCTAssertTrue(settings.namesGridMode)
        XCTAssertTrue(settings.settingsGridMode)
    }

    func testEveryScreenOpensAsAGrid() {
        // Nothing stored, not even by the split: what a reset leaves behind.
        let settings = Settings.shared
        XCTAssertTrue(settings.gridMode, "the Quran tab is a grid until chosen")
        XCTAssertTrue(settings.islamGridMode)
        XCTAssertTrue(settings.arabicGridMode)
        XCTAssertTrue(settings.namesGridMode)
        XCTAssertTrue(settings.settingsGridMode)
        // A list chosen there is kept, like any stored choice.
        settings.gridMode = false
        XCTAssertEqual(UserDefaults.standard.object(forKey: "quranGridMode") as? Bool, false)
        XCTAssertFalse(settings.gridMode)
    }

    func testANewInstallIsGridsEverywhere() {
        // A new install: nothing is stored, and the split writes a grid for the four followers and
        // leaves the Quran tab to its own default, a grid too.
        Settings.migrateGridModes()
        for key in Settings.gridModeFollowerKeys {
            XCTAssertEqual(UserDefaults.standard.object(forKey: key) as? Int, 1, key)
        }
        XCTAssertNil(UserDefaults.standard.object(forKey: "quranGridMode"))
        XCTAssertTrue(Settings.shared.gridMode)
    }

    func testAChoiceAlreadyMadeIsKept() {
        UserDefaults.standard.set(false, forKey: "quranGridMode")
        UserDefaults.standard.set(1, forKey: "gridModeIslamRaw")
        Settings.migrateGridModes()
        XCTAssertEqual(UserDefaults.standard.object(forKey: "gridModeIslamRaw") as? Int, 1)
        XCTAssertTrue(Settings.shared.islamGridMode)
    }

    func testChaptersTakeTheCollectionsStoredChoice() {
        UserDefaults.standard.set(true, forKey: "hadithGridMode")
        Settings.migrateGridModes()
        XCTAssertEqual(UserDefaults.standard.object(forKey: "hadithChapterGridMode") as? Bool, true)
    }

    func testChaptersAreAGridWhenNothingWasChosen() {
        Settings.migrateGridModes()
        XCTAssertEqual(UserDefaults.standard.object(forKey: "hadithChapterGridMode") as? Bool, true)
    }

    func testChaptersKeepAListChosenForTheCollections() {
        UserDefaults.standard.set(false, forKey: "hadithGridMode")
        Settings.migrateGridModes()
        XCTAssertEqual(UserDefaults.standard.object(forKey: "hadithChapterGridMode") as? Bool, false)
    }

    func testEveryScreenIsWrittenSoBackupsCarryIt() {
        Settings.migrateGridModes()
        for key in Settings.gridModeFollowerKeys {
            XCTAssertEqual(UserDefaults.standard.object(forKey: key) as? Int, 1, key)
        }
    }

    func testItRunsOnceUnlessForced() {
        Settings.migrateGridModes()
        // A later list choice on the Quran tab must not be copied anywhere by a second launch.
        UserDefaults.standard.set(false, forKey: "quranGridMode")
        Settings.migrateGridModes()
        XCTAssertEqual(UserDefaults.standard.object(forKey: "gridModeIslamRaw") as? Int, 1)
        // Nor by a restore of a NEW backup, which carries every screen's own choice.
        Settings.migrateGridModes(force: true)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "gridModeIslamRaw") as? Int, 1)
    }

    func testAnOldBackupKeepsItsOldMeaning() {
        // A pre-split backup restored: its followers come back unset beside a stored Quran list, which
        // on the device that made it meant lists on all four screens.
        Settings.migrateGridModes()
        for key in Settings.gridModeFollowerKeys { UserDefaults.standard.clearForTest(key) }
        UserDefaults.standard.clearForTest("hadithChapterGridMode")
        UserDefaults.standard.set(false, forKey: "quranGridMode")
        UserDefaults.standard.set(true, forKey: "hadithGridMode")
        Settings.migrateGridModes(force: true)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "gridModeIslamRaw") as? Int, 0)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "hadithChapterGridMode") as? Bool, true)
    }
}

/// The Adhan tab's sky background and Compact Rows, on for everyone (2026-12-19,
/// `Settings.adoptSkyAndCompactRowsOnce`): the default on a new install, and once, on the update, for
/// someone who had either set another way.
@MainActor
final class SkyAndCompactRowsDefaultTests: XCTestCase {
    private let keys = ["skyFillsAdhanTab", "prayerDisplayModeV2", "skyAndCompactRowsAdopted.2026-12-19", "showSkyView"]
    private var saved: [String: Any] = [:]

    override func setUp() {
        super.setUp()
        let defaults = UserDefaults.standard
        saved = [:]
        for key in keys {
            if let value = defaults.object(forKey: key) { saved[key] = value }
            defaults.clearForTest(key)
        }
    }

    override func tearDown() {
        let defaults = UserDefaults.standard
        for key in keys {
            if let value = saved[key] { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
        }
        super.tearDown()
    }

    /// What the Adhan tab draws from the stored layout, the way it reads it.
    private var layout: PrayerList.PrayerDisplayMode {
        UserDefaults.standard.string(forKey: "prayerDisplayModeV2").flatMap(PrayerList.PrayerDisplayMode.init) ?? .standard
    }

    func testANewInstallHasBoth() {
        Settings.adoptSkyAndCompactRowsOnce()
        XCTAssertTrue(Settings.shared.skyFillsAdhanTab)
        XCTAssertEqual(layout, .row)
    }

    func testAnUpdateMovesEveryoneOver() {
        UserDefaults.standard.set(false, forKey: "skyFillsAdhanTab")
        UserDefaults.standard.set(PrayerList.PrayerDisplayMode.tiles.rawValue, forKey: "prayerDisplayModeV2")
        Settings.adoptSkyAndCompactRowsOnce()
        XCTAssertTrue(Settings.shared.skyFillsAdhanTab)
        XCTAssertEqual(layout, .row)
    }

    func testAChoiceMadeAfterwardsIsKept() {
        Settings.adoptSkyAndCompactRowsOnce()
        Settings.shared.skyFillsAdhanTab = false
        UserDefaults.standard.set(PrayerList.PrayerDisplayMode.list.rawValue, forKey: "prayerDisplayModeV2")
        Settings.adoptSkyAndCompactRowsOnce()
        XCTAssertFalse(Settings.shared.skyFillsAdhanTab)
        XCTAssertEqual(layout, .list)
        // A settings reset keeps the mark, so the next launch cannot undo what was chosen after it.
        XCTAssertTrue(Settings.isResetSpared("skyAndCompactRowsAdopted.2026-12-19"))
    }

    func testSomeoneWithoutTheSkyStaysWithoutIt() {
        UserDefaults.standard.set(false, forKey: "showSkyView")
        Settings.adoptSkyAndCompactRowsOnce()
        XCTAssertFalse(Settings.shared.showSkyView)
    }

    func testTheAdhanTabsHeadersAreOneColor() {
        for section in TabSection.allCases where section.area == .adhan {
            XCTAssertFalse(section.accentTitle, section.header)
        }
    }
}

/// Multicolor for an app still storing the green it came with (2026-12-23, `Settings.adoptMulticolorOnce`).
/// On a throwaway app group, so the simulator's own accent is never touched.
@MainActor
final class MulticolorAdoptionTests: XCTestCase {
    private let sentinel = "multicolorAdopted.2026-12-23"
    private let suite = "MulticolorAdoptionTests"
    private var saved: Any?
    private var group: UserDefaults!

    override func setUp() {
        super.setUp()
        saved = UserDefaults.standard.object(forKey: sentinel)
        UserDefaults.standard.clearForTest(sentinel)
        group = UserDefaults(suiteName: suite)
        group.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        if let saved { UserDefaults.standard.set(saved, forKey: sentinel) } else { UserDefaults.standard.removeObject(forKey: sentinel) }
        group.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private var accent: String? { group.string(forKey: "accentColor") }

    func testTheOldDefaultMovesOver() {
        group.set("green", forKey: "accentColor")
        Settings.adoptMulticolorOnce(in: group)
        XCTAssertEqual(accent, "multicolor")
    }

    func testAPickedColorStays() {
        group.set("blue", forKey: "accentColor")
        Settings.adoptMulticolorOnce(in: group)
        XCTAssertEqual(accent, "blue")
    }

    func testANewInstallStoresNothing() {
        Settings.adoptMulticolorOnce(in: group)
        XCTAssertNil(accent, "it follows the default, which is Multicolor")
    }

    func testGreenPickedAfterwardsIsKept() {
        Settings.adoptMulticolorOnce(in: group)
        group.set("green", forKey: "accentColor")
        Settings.adoptMulticolorOnce(in: group)
        XCTAssertEqual(accent, "green")
        XCTAssertTrue(Settings.isResetSpared(sentinel))
    }

    /// The Al-Islam Glow stored on from the green days would paint every tab under Multicolor.
    func testTheOldGlowIsDroppedOnceUnderMulticolorOnly() {
        group.set(true, forKey: "alIslamGlow")
        Settings.dropStoredGlowUnderMulticolorOnce(accent: .green, own: group)
        XCTAssertEqual(group.object(forKey: "alIslamGlow") as? Bool, true, "one color keeps it")

        group.removeObject(forKey: "multicolorGlow.2026-12-23")
        Settings.dropStoredGlowUnderMulticolorOnce(accent: .multicolor, own: group)
        XCTAssertNil(group.object(forKey: "alIslamGlow"))

        group.set(true, forKey: "alIslamGlow")
        Settings.dropStoredGlowUnderMulticolorOnce(accent: .multicolor, own: group)
        XCTAssertEqual(group.object(forKey: "alIslamGlow") as? Bool, true, "turned on afterwards, it stays")
        XCTAssertTrue(Settings.isResetSpared("multicolorGlow.2026-12-23"))
    }
}
