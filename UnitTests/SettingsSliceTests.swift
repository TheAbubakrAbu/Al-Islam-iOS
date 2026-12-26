import XCTest
import Combine
@testable import iPhone

/// The slices (Performance Guide, section 18, Stage 2): a write of a stored setting publishes the ONE
/// slice that owns its key, so a view observing `QuranDisplay` never re-renders for a Duha toggle.
/// `Settings` itself still publishes (the safety net until Stage 4), which `SettingPublishTests` pins.
///
/// Hosted in iPhone.app; every test puts back the value it touched.
@MainActor
final class SettingsSliceTests: XCTestCase {
    private var originalHelper = false
    private var originalDuha = false
    private var originalAccentHex = ""

    override func setUp() {
        super.setUp()
        // Let the debounced follow-ups of the previous test (a prayer refetch 150 ms after a Duha
        // flip) land before the counting starts, or they are counted here.
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        originalHelper = Settings.shared.showMuqattaatHelper
        originalDuha = Settings.shared.showDuha
        originalAccentHex = Settings.shared.customAccentColorHex
    }

    override func tearDown() {
        Settings.shared.showMuqattaatHelper = originalHelper
        Settings.shared.showDuha = originalDuha
        Settings.shared.customAccentColorHex = originalAccentHex
        super.tearDown()
    }

    private func publishes<Object: ObservableObject>(of object: Object, during work: () -> Void) -> Int
    where Object.ObjectWillChangePublisher == ObservableObjectPublisher {
        var count = 0
        let sink = object.objectWillChange.sink { _ in count += 1 }
        work()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        sink.cancel()
        return count
    }

    func testQuranDisplayKeyPublishesItsSliceOnce() {
        let flipped = !Settings.shared.showMuqattaatHelper
        XCTAssertEqual(publishes(of: QuranDisplay.shared) { Settings.shared.showMuqattaatHelper = flipped }, 1)
    }

    func testQuranDisplayKeyLeavesTheOtherSlicesAlone() {
        let flipped = !Settings.shared.showMuqattaatHelper
        XCTAssertEqual(publishes(of: AdhanSettings.shared) { Settings.shared.showMuqattaatHelper = flipped }, 0)
        XCTAssertEqual(publishes(of: HadithSettings.shared) { Settings.shared.showMuqattaatHelper = !flipped }, 0)
    }

    func testAdhanKeyPublishesOnlyTheAdhanSlice() {
        let flipped = !Settings.shared.showDuha
        XCTAssertEqual(publishes(of: AdhanSettings.shared) { Settings.shared.showDuha = flipped }, 1)
        XCTAssertEqual(publishes(of: QuranDisplay.shared) { Settings.shared.showDuha = !flipped }, 0)
    }

    func testUnchangedWritePublishesNoSlice() {
        let same = Settings.shared.showMuqattaatHelper
        XCTAssertEqual(publishes(of: QuranDisplay.shared) { Settings.shared.showMuqattaatHelper = same }, 0)
    }

    /// The app-group preferences stay `@Published` on `Settings`; their key routes to a slice too.
    func testPublishedAppGroupFieldRoutesToItsSlice() {
        let next = Settings.shared.customAccentColorHex == "FF2D55" ? "34C759" : "FF2D55"
        XCTAssertEqual(publishes(of: AppearanceSettings.shared) { Settings.shared.customAccentColorHex = next }, 1)
        XCTAssertEqual(publishes(of: QuranDisplay.shared) { Settings.shared.customAccentColorHex = originalAccentHex }, 0)
    }

    func testSliceForwarderReadsAndWritesTheSameStorage() {
        let flipped = !Settings.shared.showMuqattaatHelper
        QuranDisplay.shared.showMuqattaatHelper = flipped
        XCTAssertEqual(Settings.shared.showMuqattaatHelper, flipped)
        XCTAssertEqual(QuranDisplay.shared.showMuqattaatHelper, flipped)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "showMuqattaatHelper") as? Bool, flipped)
    }

    /// The numbers down the right edge (`JumpIndexRail`): the Quran tab's 1 to 30 and every other
    /// list's are on until switched off (Abu, 2026-11-30, gave the juz its own switch; 2026-12-14:
    /// "Sure side numbers by default"). Each switch publishes the slice the rails watch, so a flip in
    /// Settings reaches a list that is already open, and each one moves only its own rails
    /// (`JumpRailSwitch`).
    func testJuzAndSideNumbersAreOnUntilSwitchedOff() {
        let keys = ["showJumpRail", "showJuzRail"]
        let stored = keys.map { UserDefaults.standard.object(forKey: $0) }
        defer {
            for (key, value) in zip(keys, stored) {
                if let value { UserDefaults.standard.set(value, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
            }
        }
        keys.forEach { UserDefaults.standard.clearForTest($0) }
        XCTAssertTrue(Settings.shared.showJuzRail)
        XCTAssertTrue(Settings.shared.showJumpRail)
        XCTAssertTrue(JumpRailSwitch.juz.isOn(SystemSettings.shared))
        XCTAssertTrue(JumpRailSwitch.lists.isOn(SystemSettings.shared))
        for key in keys { XCTAssertTrue(SystemSettings.keys.contains(key), key) }

        XCTAssertEqual(publishes(of: SystemSettings.shared) { Settings.shared.showJumpRail = false }, 1)
        XCTAssertFalse(JumpRailSwitch.lists.isOn(SystemSettings.shared))
        XCTAssertTrue(JumpRailSwitch.juz.isOn(SystemSettings.shared))
        XCTAssertEqual(publishes(of: SystemSettings.shared) { Settings.shared.showJuzRail = false }, 1)
        XCTAssertFalse(JumpRailSwitch.juz.isOn(SystemSettings.shared))
        XCTAssertFalse(JumpRailSwitch.lists.isOn(SystemSettings.shared))
        XCTAssertEqual(publishes(of: QuranDisplay.shared) { Settings.shared.showJuzRail = true }, 0)
    }

    /// Every `@Setting` on `Settings` belongs to exactly one slice: a new field that nobody assigned
    /// would publish no slice, and the views observing slices would miss it.
    func testEveryStoredSettingBelongsToExactlyOneSlice() {
        var keys: [String] = []
        for child in Mirror(reflecting: Settings.shared).children {
            if let stored = child.value as? SettingKeyed { keys.append(stored.settingKey) }
        }
        XCTAssertGreaterThan(keys.count, 200, "the Mirror walk should see the stored settings")
        var unowned: [String] = []
        var shared: [String] = []
        for key in keys {
            let owners = SettingsSlices.all.filter { type(of: $0).keys.contains(key) }
            if owners.isEmpty { unowned.append(key) }
            if owners.count > 1 { shared.append(key) }
        }
        XCTAssertEqual(unowned, [], "stored settings with no slice")
        XCTAssertEqual(shared, [], "stored settings claimed by two slices")
    }

    // MARK: Resets and restores (2026-12-25)

    /// What a full erase runs on its empty store, so the next launch has nothing left to undo.
    func testTheOneTimeMigrationsLeaveLaterChoicesAlone() {
        let defaults = UserDefaults.standard
        let saved = ["skyFillsAdhanTab", "prayerDisplayModeV2", "tutorialNudgesSeen"].map { ($0, defaults.object(forKey: $0)) }
        defer { for (key, value) in saved { defaults.set(value, forKey: key) } }
        Settings.runOneTimeMigrations(in: nil)
        defaults.set(false, forKey: "skyFillsAdhanTab")
        defaults.set("adhan", forKey: "tutorialNudgesSeen")
        Settings.runOneTimeMigrations(in: nil)
        XCTAssertEqual(defaults.object(forKey: "skyFillsAdhanTab") as? Bool, false)
        XCTAssertEqual(defaults.string(forKey: "tutorialNudgesSeen"), "adhan")
    }

    /// The glow a backup was saved with stands, though the accent beside it moves as it is restored.
    func testARestoredGlowOutlivesTheAccentThatCameWithIt() throws {
        let settings = Settings.shared
        let group = try XCTUnwrap(UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName))
        let accent = settings.accentColor, glow = settings.alIslamGlow
        defer { settings.accentColor = accent; settings.alIslamGlow = glow }
        settings.accentColor = AppIdentifiers.mainColor
        UserDefaults.standard.set(true, forKey: "alIslamGlow")
        group.set(AccentColor.multicolor.rawValue, forKey: "accentColor")
        settings.storedContentWasReplaced(includingPreferences: true)
        XCTAssertEqual(settings.accentColor, .multicolor)
        XCTAssertTrue(settings.alIslamGlow)
    }

    // MARK: Small things set right (2026-12-26)

    /// One step of a text size stays inside its range, and a size already outside it only moves back
    /// toward the range: "larger" used to throw a size above the range down to the range's top.
    func testATextSizeOutsideItsRangeStepsBackTowardIt() {
        let range = 10.0...32.0
        XCTAssertEqual(Settings.steppedTextSize(17, by: 1, in: range), 18)
        XCTAssertEqual(Settings.steppedTextSize(17, by: -1, in: range), 16)
        XCTAssertEqual(Settings.steppedTextSize(32, by: 1, in: range), 32)
        XCTAssertEqual(Settings.steppedTextSize(10, by: -1, in: range), 10)
        XCTAssertEqual(Settings.steppedTextSize(40, by: 1, in: range), 40)
        XCTAssertEqual(Settings.steppedTextSize(40, by: -1, in: range), 39)
        XCTAssertEqual(Settings.steppedTextSize(5, by: -1, in: range), 5)
        XCTAssertEqual(Settings.steppedTextSize(5, by: 1, in: range), 6)
    }

    /// Every size range holds the size the app itself starts at, and the two the Dynamic Type switch
    /// gives (the body size and one over), at any text size the device is set to.
    func testEveryTextSizeRangeHoldsTheSizesTheAppGives() {
        let body = Double(UIFont.preferredFont(forTextStyle: .body).pointSize)
        // The Quran's English ends at 20 on an iPhone, further where the device's text size asks for more.
        for (range, usualTop) in [(Settings.quranEnglishSizeRange, 20.0), (Settings.hadithEnglishSizeRange, 32.0)] {
            XCTAssertEqual(range.lowerBound, 10)
            XCTAssertGreaterThanOrEqual(range.upperBound, usualTop)
            XCTAssertTrue(range.contains(body) && range.contains(body + 1))
        }
        XCTAssertEqual(Settings.hadithArabicSizeRange.lowerBound, 15)
        XCTAssertGreaterThanOrEqual(Settings.hadithArabicSizeRange.upperBound, 40)
        XCTAssertTrue(Settings.hadithArabicSizeRange.contains(body + Double(Settings.hadithArabicBodyOffset) + 1))
        XCTAssertEqual(Settings.textSizeRange(10...32).lowerBound, 10)
    }

    /// The journal keeps one unsaved entry. Closing a different entry leaves it alone; saving, closing
    /// or discarding the kept one removes it.
    func testClosingOneJournalEntryKeepsAnothersUnsavedWriting() {
        let store = JournalStore.shared
        let before = store.draft()
        defer {
            store.dropDraft()
            if let before { store.keepDraft(before) }
        }
        var kept = JournalEntry()
        kept.text = "Unsaved"
        store.keepDraft(kept)
        store.dropDraft(of: JournalEntry().id)
        XCTAssertEqual(store.draft()?.id, kept.id)
        store.dropDraft(of: kept.id)
        XCTAssertNil(store.draft())
        store.keepDraft(kept)
        store.dropDraft()
        XCTAssertNil(store.draft())
    }
}
