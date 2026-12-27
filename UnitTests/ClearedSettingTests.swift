import XCTest
@testable import iPhone

extension UserDefaults {
    /// Clears a setting so it reads as it does on a new install, for a test that needs it empty.
    ///
    /// `removeObject(forKey:)` alone is not enough on a simulator. `simctl spawn <sim> defaults write
    /// <bundle id>` seeds a second, device-wide settings file; the app's reads fall back to it, and
    /// clearing the app's own settings never reaches it. Ten tests failed on the iPhone 17 Pro that way
    /// (2026-12-23), each reading a value an earlier session had left there. A phone has no such file.
    ///
    /// Save the value first and put it back afterwards, as for any setting a test moves: it goes back
    /// into the app's own settings, so the app reads the same as before.
    func clearForTest(_ key: String) {
        Self.simulatorWide?.removeObject(forKey: key)
        removeObject(forKey: key)
    }

    /// The device-wide settings file, opened by its path as the `defaults` tool does. Nil on a device.
    fileprivate static let simulatorWide: UserDefaults? = {
        guard let shared = ProcessInfo.processInfo.environment["SIMULATOR_SHARED_RESOURCES_DIRECTORY"],
              let app = Bundle.main.bundleIdentifier else { return nil }
        return UserDefaults(suiteName: "\(shared)/Library/Preferences/\(app)")
    }()
}

/// `clearForTest` really empties a setting that was also seeded for the whole simulator.
final class ClearedSettingTests: XCTestCase {
    func testALeftoverForTheWholeSimulatorIsClearedToo() throws {
        guard let simulatorWide = UserDefaults.simulatorWide else {
            throw XCTSkip("a device has no second settings file")
        }
        let key = "ClearedSettingTests.leftover"
        defer { UserDefaults.standard.clearForTest(key) }
        simulatorWide.set("left behind", forKey: key)

        UserDefaults.standard.removeObject(forKey: key)
        XCTAssertEqual(UserDefaults.standard.string(forKey: key), "left behind",
                       "the fallback this guards against; if it is gone, so is the need for clearForTest")

        UserDefaults.standard.clearForTest(key)
        XCTAssertNil(UserDefaults.standard.object(forKey: key))
    }

    /// The Watch shows a switch for each of these and the iPhone sends the notification: without the sync the
    /// Watch's switch did nothing.
    func testTheWatchSendsWhatItsNotificationSwitchesSay() {
        let synced = Set(Settings.watchSyncedAppStorageKeys)
        for key in ["dateNotifications", "dateNotificationsDayBefore", "prayerNotificationEnglishNames",
                    "prayerNotificationEndTimes", "prayerNotificationIshaEndsAtFajr"] {
            XCTAssertTrue(synced.contains(key), key)
        }
        XCTAssertEqual(synced.count, Settings.watchSyncedAppStorageKeys.count, "a key is listed twice")
        XCTAssertFalse(synced.contains("naggingPausedUntil"), "a pause is a moment, not a preference")
    }
}
