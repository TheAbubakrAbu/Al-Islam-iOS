import SwiftUI
import XCTest
@testable import iPhone

/// The sections a tab can fold or put away (TabSections.swift), the permission questions' one-day snooze, and what
/// becomes of Simple Mode in an app that still has its key.
@MainActor
final class TabSectionsTests: XCTestCase {
    func testSnooze() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertTrue(PermissionSnooze.isOn(until: now.timeIntervalSince1970 + 1, now: now))
        XCTAssertFalse(PermissionSnooze.isOn(until: now.timeIntervalSince1970 - 1, now: now))
        XCTAssertFalse(PermissionSnooze.isOn(until: 0, now: now), "never snoozed")
        XCTAssertEqual(PermissionSnooze.length, 86_400, "Abu, 2026-10-10: make it wait a day")
    }

    /// Ignore on a permission dialog quiets it for exactly one day.
    func testSnoozeSetsADay() {
        let settings = Settings.shared
        let savedLocation = settings.locationAlertSnoozedUntil
        let savedNotification = settings.notificationAlertSnoozedUntil
        defer {
            settings.locationAlertSnoozedUntil = savedLocation
            settings.notificationAlertSnoozedUntil = savedNotification
        }
        let now = Date(timeIntervalSince1970: 2_000_000)
        settings.snoozePermissionAlert(location: true, now: now)
        XCTAssertEqual(settings.locationAlertSnoozedUntil, 2_000_000 + 86_400)
        settings.snoozePermissionAlert(location: false, now: now)
        XCTAssertEqual(settings.notificationAlertSnoozedUntil, 2_000_000 + 86_400)
        XCTAssertTrue(PermissionSnooze.isOn(until: settings.locationAlertSnoozedUntil, now: now.addingTimeInterval(86_399)))
        XCTAssertFalse(PermissionSnooze.isOn(until: settings.locationAlertSnoozedUntil, now: now.addingTimeInterval(86_401)))
    }

    /// The traveler's door to full prayers is a row on the Traveling Mode page, so search must find it.
    func testShowFullPrayersIsSearchable() {
        let entry = SettingsSearchEntry.adhanEntries.first { $0.title == "Show Full Prayers" }
        XCTAssertNotNil(entry, "no Show Full Prayers entry in Settings search")
        XCTAssertTrue(entry?.keywords.contains("qasr") == true)
        XCTAssertTrue(entry?.keywords.contains("traveling") == true)
    }

    // MARK: - Tab sections (TabSections.swift)

    /// The choices string: malformed entries are skipped, a key this build does not know survives a
    /// write, and the same choices always store as the same string.
    func testTabSectionStoreRoundTrip() {
        let parsed = TabSectionStore.choices("adhan.tracker:0,adhan.glance:1,quran.later:1,broken,bad:2")
        XCTAssertEqual(parsed, ["adhan.tracker": false, "adhan.glance": true, "quran.later": true])
        XCTAssertEqual(TabSectionStore.choicesRaw(parsed), "adhan.glance:1,adhan.tracker:0,quran.later:1")
        XCTAssertEqual(TabSectionStore.choices(""), [:])
        XCTAssertEqual(TabSectionStore.keysRaw(TabSectionStore.keys("adhan.tracker,adhan.glance")), "adhan.glance,adhan.tracker")
    }

    /// The reader's choice wins; with none, a section shows unless it waits for its first use.
    func testTabSectionChoiceWins() {
        XCTAssertTrue(TabSectionStore.shows(choice: nil) { false }, "no choice, nothing to wait for: shown")
        XCTAssertFalse(TabSectionStore.shows(choice: nil) { true }, "no choice: it waits for its first use")
        XCTAssertTrue(TabSectionStore.shows(choice: true) { true }, "turned on: it does not wait")
        XCTAssertFalse(TabSectionStore.shows(choice: false) { false }, "put away: gone")
    }

    /// Simple Mode is gone (2026-12-30). An app that had it on keeps the sections it kept off the tabs put away,
    /// unless the reader had chosen; one that had it off is left alone. Either way the key goes, so it runs once.
    func testRetiringSimpleModeKeepsItsSectionsAway() {
        let defaults = UserDefaults.standard
        let stored = ["simpleMode", "tabSectionChoices"].map { ($0, defaults.object(forKey: $0)) }
        defer {
            for (key, value) in stored {
                if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
            }
        }
        defaults.set("adhan.glance:1,adhan.tracker:0", forKey: "tabSectionChoices")
        defaults.set(true, forKey: "simpleMode")
        Settings.retireSimpleMode()
        XCTAssertEqual(defaults.string(forKey: "tabSectionChoices"), "adhan.glance:1,adhan.tracker:0,hadith.grades:0,hadith.shelf:0")
        XCTAssertNil(defaults.object(forKey: "simpleMode"))
        // The keys it writes are the sections' own.
        let choices = TabSectionStore.choices("adhan.glance:0,hadith.grades:0,hadith.shelf:0")
        XCTAssertEqual(Set(choices.keys), Set([TabSection.adhanGlance, .hadithGrades, .hadithShelf].map(\.key)))

        defaults.set("", forKey: "tabSectionChoices")
        defaults.set(false, forKey: "simpleMode")
        Settings.retireSimpleMode()
        XCTAssertEqual(defaults.string(forKey: "tabSectionChoices"), "")
        XCTAssertNil(defaults.object(forKey: "simpleMode"))
        Settings.retireSimpleMode()
        XCTAssertEqual(defaults.string(forKey: "tabSectionChoices"), "", "nothing left to do the second time")
    }

    /// The same through `Settings`, as the Adhan tab and the ON THE ADHAN TAB switches read it.
    func testTabSectionsThroughSettings() {
        let settings = Settings.shared
        let storedChoices = settings.tabSectionChoicesRaw
        let storedCollapsed = settings.tabSectionsCollapsedRaw
        let storedMarks = settings.prayerTrackerData
        let storedQada = settings.qadaBaselineData
        let storedFasts = (settings.fastingLogData, settings.fastingOwedData)
        defer {
            (settings.fastingLogData, settings.fastingOwedData) = storedFasts
            settings.tabSectionChoicesRaw = storedChoices
            settings.tabSectionsCollapsedRaw = storedCollapsed
            settings.qadaBaselineData = storedQada
            settings.prayerTrackerData = storedMarks
            Settings.invalidateTrackerCaches()
        }
        settings.qadaBaselineData = Data()
        settings.prayerTrackerData = Data()
        // A fast counts as using it as well: it is the Fasting Tracker's door on the tab.
        (settings.fastingLogData, settings.fastingOwedData) = (Data(), Data())
        Settings.invalidateTrackerCaches()
        settings.tabSectionChoicesRaw = ""
        settings.tabSectionsCollapsedRaw = ""

        for section in [TabSection.adhanGlance, .quranSummary, .hadithSummary, .hadithGrades, .hadithShelf] {
            XCTAssertTrue(settings.showsTabSection(section), "\(section.key) shows by itself")
        }
        settings.setTabSectionChoice(.adhanGlance, false)
        XCTAssertFalse(settings.showsTabSection(.adhanGlance), "put away")
        XCTAssertEqual(settings.tabSectionChoicesRaw, "adhan.glance:0")

        XCTAssertFalse(settings.showsTabSection(.adhanTracker), "the tracker waits for the first marked prayer")
        settings.setTabSectionChoice(.adhanTracker, true)
        XCTAssertTrue(settings.showsTabSection(.adhanTracker), "turned on, it does not wait")
        settings.setTabSectionChoice(.adhanTracker, nil)
        settings.setFast(.fasted, onKeys: ["2026-01-05"])
        XCTAssertTrue(settings.showsTabSection(.adhanTracker), "one marked fast brings the tracker to the tab")
        (settings.fastingLogData, settings.fastingOwedData) = (Data(), Data())
        XCTAssertFalse(settings.showsTabSection(.adhanTracker))
        settings.setPrayerMark("Fajr", on: Date().addingTimeInterval(-86_400), mark: .onTime)
        XCTAssertTrue(settings.showsTabSection(.adhanTracker), "one marked prayer brings the tracker to the tab")
        settings.setTabSectionChoice(.adhanTracker, false)
        XCTAssertFalse(settings.showsTabSection(.adhanTracker), "put away, the tracker stays away")
        settings.setTabSectionChoice(.adhanTracker, nil)
        XCTAssertTrue(settings.showsTabSection(.adhanTracker), "with the choice forgotten, the marked prayer shows it again")

        settings.setTabSectionExpanded(.adhanGlance, false)
        XCTAssertFalse(settings.tabSectionExpanded(.adhanGlance))
        XCTAssertTrue(settings.tabSectionExpanded(.adhanTracker), "folding one section leaves the other open")
        settings.setTabSectionChoice(.adhanGlance, false)
        settings.setTabSectionChoice(.adhanGlance, true)
        XCTAssertTrue(settings.tabSectionExpanded(.adhanGlance), "a section brought back comes back open")
    }

    /// Each tab's switches list its sections in the order the tab shows them.
    func testTabSectionsPerTab() {
        XCTAssertEqual(TabSection.sections(on: .adhan), [.adhanTraveling, .adhanFlight, .adhanTracker, .adhanGlance])
        XCTAssertEqual(TabSection.sections(on: .quran), [.quranSummary])
        XCTAssertEqual(TabSection.sections(on: .hadith), [.hadithSummary, .hadithGrades, .hadithShelf])
        XCTAssertEqual(Set(TabSection.allCases.map(\.key)).count, TabSection.allCases.count, "every key is its own")
    }

    /// The switches are found by the words someone tidying a tab would type.
    func testTabSectionSwitchesAreSearchable() {
        let titles = [
            ("Prayer Tracker on the Adhan Tab", SettingsSearchEntry.adhanEntries),
            ("At a Glance on the Adhan Tab", SettingsSearchEntry.adhanEntries),
            ("Your Summary on the Quran Tab", SettingsSearchEntry.quranEntries),
            ("Your Summary on the Hadith Tab", SettingsSearchEntry.hadithEntries),
            ("The Shelf on the Hadith Tab", SettingsSearchEntry.hadithEntries),
            // "About Hadith & the Sunnah on the Hadith Tab" left with its section (2026-12-01, now
            // the About capsule); the dead entry went 2026-12-13.
        ]
        for (title, entries) in titles {
            let entry = entries.first { $0.englishTitle == title }
            XCTAssertNotNil(entry, "no \(title) entry in Settings search")
            XCTAssertTrue(entry?.keywords.contains("hide") == true)
            XCTAssertTrue(entry?.keywords.contains("collapse") == true)
        }
    }
}
