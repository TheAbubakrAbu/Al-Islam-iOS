import AVFoundation
import XCTest
@testable import iPhone

/// The prayer notification budget (iOS keeps 64 pending; the scheduler caps itself at 60). The cap,
/// the floor and the event horizon are applied inline in `schedulePrayerTimeNotifications`, so these
/// tests pin the pure inputs to that arithmetic.
final class NotificationBudgetTests: XCTestCase {

    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "UnitTests.NotificationBudget.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private func store(_ object: Any, forKey key: String) throws {
        defaults.set(try JSONSerialization.data(withJSONObject: object), forKey: key)
    }

    /// P2: Hijri events and at-time adhans share a 14-day horizon, and prayers keep at least 20 slots (D4).
    func testHorizonAndFloorConstants() {
        XCTAssertEqual(Settings.adhanHorizonDays, 14)
        XCTAssertEqual(Settings.minimumPrayerNotificationBudget, 20)
    }

    /// P2: an empty store takes nothing from the prayers' budget.
    func testNothingEnabledCountsZero() {
        XCTAssertEqual(Settings.SunnahReminderBudget.enabledCount(in: defaults), 0)
    }

    /// P2: each reminder kind is counted: enabled custom rows, 8 duas, 3 last-read nudges, 3 streak nudges, Sunnah presets.
    func testEveryReminderKindIsCounted() throws {
        typealias Budget = Settings.SunnahReminderBudget
        try store([["enabled": true], ["enabled": true], ["enabled": false], [:]], forKey: Budget.customKey)
        try store(["duaEnabled": true, "lastReadEnabled": true, "streakEnabled": true], forKey: Budget.extraKey)
        try store(["monday": ["enabled": true], "friday": ["enabled": false], "duha": ["enabled": true]], forKey: Budget.defaultsKey)
        XCTAssertEqual(Budget.duaCap, 8)
        XCTAssertEqual(Budget.nudgeDays, 3)
        XCTAssertEqual(Budget.extraCount(in: defaults), 2 + 8 + 3 + 3)
        XCTAssertEqual(Budget.enabledCount(in: defaults), 2 + 8 + 3 + 3 + 2)
    }

    /// P2: custom reminders are uncapped, so the other reminders alone can reach the whole 60, which is why the floor exists.
    func testCustomRemindersCanExhaustTheCap() throws {
        typealias Budget = Settings.SunnahReminderBudget
        try store(Array(repeating: ["enabled": true], count: 70), forKey: Budget.customKey)
        let others = Budget.enabledCount(in: defaults)
        XCTAssertEqual(others, 70)
        // The scheduler's own arithmetic (SettingsAdhan.swift, `maxPending`): 60 minus the others, floored.
        XCTAssertLessThanOrEqual(60 - others, 0)
        XCTAssertEqual(max(Settings.minimumPrayerNotificationBudget, 60 - others), 20)
    }

    /// The floor is only real if the others stay out of it: past their room, the reader's own reminders are not
    /// asked for, or iOS drops the adhans of the coming days instead (2026-12-26).
    @MainActor
    func testTheReadersOwnRemindersLeaveThePrayersTheirRoom() {
        let many = (0..<70).map { CustomReminder(id: "r\($0)", minutes: $0, enabled: $0 != 3) }
        func ids(room: Int) -> [String] {
            ExtraRemindersStore.buildRequests(ExtraRemindersStore.BuildInputs(
                custom: many, config: ExtraReminderConfig(), lastRead: nil, readToday: false, hadithLastRead: nil, hadithReadToday: false,
                streak: ActivityLog.Streak(), corpus: [], surahNames: [:], dayKey: "", now: Date(), customRoom: room)).map(\.identifier)
        }
        XCTAssertEqual(ids(room: 40).count, 40)
        XCTAssertTrue(ids(room: 5).last?.hasSuffix("r5") == true, "the first five that are on, in the list's order")
        XCTAssertEqual(ids(room: 0), [])
        XCTAssertLessThanOrEqual(40 + Settings.minimumPrayerNotificationBudget, 64)
    }

    /// P2: undecodable reminder data counts as nothing rather than breaking the count.
    func testGarbageCountsZero() {
        typealias Budget = Settings.SunnahReminderBudget
        defaults.set(Data("not json".utf8), forKey: Budget.customKey)
        defaults.set(Data("[1,2".utf8), forKey: Budget.extraKey)
        defaults.set("a string", forKey: Budget.defaultsKey)
        XCTAssertEqual(Budget.enabledCount(in: defaults), 0)
    }

    // MARK: The sounds a notification carries

    /// Every adhan on the list is really in the app, and both cuts a notification can carry fit: inside the
    /// recording, and under the 30 seconds past which iOS plays its own sound instead.
    func testEveryAdhanIsInTheAppAndItsCutsFit() throws {
        for adhan in Settings.supportedAdhanRecordings {
            let url = try XCTUnwrap(Bundle.main.url(forResource: adhan.id, withExtension: "caf"), adhan.id)
            let file = try AVAudioFile(forReading: url)
            let seconds = Double(file.length) / file.processingFormat.sampleRate
            let cuts = try XCTUnwrap(AdhanClipStore.cuts[adhan.id], adhan.id)
            for cut in [cuts.thirty, cuts.short] {
                XCTAssertLessThan(cut.length, 30, adhan.id)
                XCTAssertLessThan(cut.start + cut.length, seconds, adhan.id)
            }
            XCTAssertLessThan(cuts.short.length, cuts.thirty.length, adhan.id)
        }
        XCTAssertEqual(Set(AdhanClipStore.cuts.keys), Set(Settings.supportedAdhanRecordings.map(\.id)))
    }

    // MARK: A simulator stays quiet

    /// A simulator's sound comes out of the Mac it runs on: one left booted rang two weeks of
    /// scheduled adhans through it at its own location's times, San Francisco's, ten to twenty
    /// minutes after Irvine's (Abu, 2026-11-16). So a request built in a simulator carries no sound
    /// unless `simulatorAdhanSound` asks for it, and its text and identifier are untouched.
    func testASimulatorSchedulesPrayerNotificationsWithoutSound() {
        #if targetEnvironment(simulator)
        let key = Settings.simulatorAdhanSoundKey
        let saved = UserDefaults.standard.object(forKey: key)
        defer { UserDefaults.standard.set(saved, forKey: key) }

        let spec = Settings.PendingNotificationSpec(
            identifier: "Isha-0-2026-11-16", body: "Time for Isha", soundFile: "minshawi-2-30.caf",
            categoryIdentifier: nil, intendedFireDate: Date(timeIntervalSince1970: 1_794_880_800),
            trigger: DateComponents(year: 2026, month: 11, day: 16, hour: 18, minute: 0)
        )

        UserDefaults.standard.clearForTest(key)
        XCTAssertTrue(Settings.mutesAdhanInSimulator, "quiet is the default in a simulator")
        let quiet = Settings.buildNotificationRequest(from: spec)
        XCTAssertNil(quiet.content.sound, "a simulator's adhan must not ring through the Mac")
        XCTAssertEqual(quiet.content.body, "Time for Isha")
        XCTAssertEqual(quiet.identifier, "Isha-0-2026-11-16")

        UserDefaults.standard.set(true, forKey: key)
        XCTAssertFalse(Settings.mutesAdhanInSimulator)
        XCTAssertNotNil(Settings.buildNotificationRequest(from: spec).content.sound, "asked for, it sounds")
        #else
        XCTAssertFalse(Settings.mutesAdhanInSimulator, "a device is never muted")
        #endif
    }

    /// A schedule built under the other answer is rebuilt once: without that, a simulator already
    /// holding two weeks of adhans kept them (a plain launch reschedules nothing the same day).
    func testASimulatorRebuildsAScheduleBuiltUnderTheOtherAnswer() {
        #if targetEnvironment(simulator)
        let soundKey = Settings.simulatorAdhanSoundKey
        let builtKey = Settings.simulatorScheduleSoundKey
        let savedSound = UserDefaults.standard.object(forKey: soundKey)
        let savedBuilt = UserDefaults.standard.object(forKey: builtKey)
        defer {
            UserDefaults.standard.set(savedSound, forKey: soundKey)
            UserDefaults.standard.set(savedBuilt, forKey: builtKey)
        }

        UserDefaults.standard.clearForTest(soundKey)
        UserDefaults.standard.clearForTest(builtKey)
        XCTAssertTrue(Settings.simulatorScheduleIsStale, "a schedule from before the rule is rebuilt")

        Settings.noteSimulatorScheduleBuilt()
        XCTAssertFalse(Settings.simulatorScheduleIsStale, "and only once")

        UserDefaults.standard.set(true, forKey: soundKey)
        XCTAssertTrue(Settings.simulatorScheduleIsStale, "asking for sound rebuilds it with sound")
        Settings.noteSimulatorScheduleBuilt()
        XCTAssertFalse(Settings.simulatorScheduleIsStale)
        #else
        XCTAssertFalse(Settings.simulatorScheduleIsStale, "a device never owes this rebuild")
        #endif
    }

    /// P2: the default nag cascade is 30, 15, 10, 5, and a cascade never spends two slots on one offset.
    func testNagCascadeIsDeduplicated() {
        XCTAssertEqual(Settings.naggingCascade(start: 30, interval: 15, lastCalls: .both), [30, 15, 10, 5])
        // A start of 20 walks down to 5 and the last calls re-add 10 and 5: still four slots.
        XCTAssertEqual(Settings.naggingCascade(start: 20, interval: 5, lastCalls: .both), [20, 15, 10, 5])
        XCTAssertEqual(Settings.naggingCascade(start: 0, interval: 5, lastCalls: .both), [])
    }
}

/// Nagging Mode as Prayer Notifications sets it (2026-12-22): one switch and one start for the five prayers,
/// and the same two again for a single prayer.
final class NaggingChoicesTests: XCTestCase {
    private let settings = Settings.shared
    private let keys = ["naggingMode", "naggingStartOffset", "naggingInterval", "naggingLastCalls", "naggingPerDeadlineStart",
                        "naggingDeadlineStarts", "naggingFollowUpMinutes", "naggingPausedUntil", "naggingDhuhr", "naggingSunrise",
                        "naggingAsr", "naggingMaghrib", "naggingIsha", "naggingIslamicMidnight", "naggingFajr",
                        "notificationDhuhr", "notificationFajr", "notificationAsr", "notificationMaghrib", "notificationIsha",
                        "notificationSunrise", "notificationIslamicMidnight", "preNotificationFajr", "preNotificationDhuhr",
                        "preNotificationAsr", "preNotificationMaghrib", "preNotificationIsha", "showIslamicMidnight",
                        "preNotificationsPausedUntil", "notificationsPausedUntil", "adhanSoundDhuhr", "adhanNotificationSound"]
    private var saved: [String: Any] = [:]

    override func setUp() {
        super.setUp()
        saved = keys.reduce(into: [:]) { $0[$1] = UserDefaults.standard.object(forKey: $1) }
        settings.resumeNagging()
        settings.naggingMode = false
        for deadline in NaggingDeadline.all { settings[keyPath: deadline.key] = false }
        settings.naggingLastCalls = .both
        settings.naggingInterval = 15
        settings.setNaggingStartForAll(30)
    }

    override func tearDown() {
        for key in keys { UserDefaults.standard.set(saved[key], forKey: key) }
        settings.objectWillChange.send()
        super.tearDown()
    }

    func testOnForAllLeavesTheOrdinaryNotificationsAlone() {
        settings.notificationDhuhr = false
        settings.notificationFajr = true
        settings.setNaggingMode(true)
        XCTAssertEqual(settings.naggedPrayers, Settings.naggablePrayers)
        XCTAssertFalse(settings.notificationDhuhr, "nagging turned a prayer's own notification on")
        XCTAssertTrue(settings.notificationFajr)
    }

    func testOnePrayerOnItsOwn() {
        settings.setNagging(true, for: "Dhuhr")
        XCTAssertTrue(settings.naggingMode)
        XCTAssertEqual(settings.naggedPrayers, ["Dhuhr"])
        settings.setNagging(true, for: "Isha")
        XCTAssertEqual(settings.naggedPrayers, ["Dhuhr", "Isha"])

        settings.setNagging(false, for: "Dhuhr")
        settings.setNagging(false, for: "Isha")
        XCTAssertFalse(settings.naggingMode, "the last prayer turned off left the mode on with nothing to ask about")
    }

    func testOffKeepsWhichPrayersWereChosen() {
        settings.setNagging(true, for: "Fajr")
        settings.setNagging(true, for: "Asr")
        settings.setNaggingMode(false)
        XCTAssertEqual(settings.naggedPrayers, [])
        settings.setNaggingMode(true)
        XCTAssertEqual(settings.naggedPrayers, ["Fajr", "Asr"])
    }

    func testStartsAreSharedUntilOneIsSetApart() {
        settings.setNaggingMode(true)
        XCTAssertEqual(settings.sharedNaggingStart, 30)

        settings.setNaggingStart(60, forPrayer: "Isha")
        XCTAssertNil(settings.sharedNaggingStart)
        XCTAssertEqual(settings.naggingStart(forPrayer: "Isha"), 60)
        XCTAssertEqual(settings.naggingStart(forPrayer: "Dhuhr"), 30, "setting one prayer apart moved another")

        settings.setNaggingStart(30, forPrayer: "Isha")
        XCTAssertEqual(settings.sharedNaggingStart, 30, "agreeing again did not go back to one start")
        XCTAssertFalse(settings.naggingPerDeadlineStart)

        settings.setNaggingStart(60, forPrayer: "Fajr")
        settings.setNaggingStartForAll(45)
        XCTAssertEqual(settings.sharedNaggingStart, 45)
        XCTAssertEqual(settings.naggingStart(forPrayer: "Fajr"), 45)
    }

    func testIshaHasTwoEnds() {
        settings.setNagging(true, for: "Isha")
        XCTAssertEqual(settings.nagIshaEnd, .both)
        settings.nagIshaEnd = .midnight
        XCTAssertTrue(settings.naggingIslamicMidnight)
        XCTAssertFalse(settings.naggingFajr)
        settings.nagIshaEnd = .fajr
        XCTAssertFalse(settings.naggingIslamicMidnight)
        XCTAssertTrue(settings.naggingFajr)
        XCTAssertTrue(settings.isNagged("Isha"))
    }

    /// The timeline tells the same story the scheduler builds, in order.
    func testTheDaysTimeline() {
        let begins = Date(timeIntervalSince1970: 1_800_000_000)
        let ends = [(name: "Asr", time: begins.addingTimeInterval(3 * 3600))]
        func ids(notifies: Bool, lead: Int) -> [String] {
            PrayerNotificationDay.moments(prayer: "Dhuhr", begins: begins, ends: ends, notifies: notifies, lead: lead, settings: settings).map(\.id)
        }
        XCTAssertEqual(ids(notifies: false, lead: 10), ["begins", "end.Asr"], "a reminder without a notification sends nothing")
        XCTAssertEqual(ids(notifies: true, lead: 10), ["lead", "begins", "end.Asr"])

        settings.setNagging(true, for: "Dhuhr")
        settings.naggingFollowUpMinutes = 20
        XCTAssertEqual(ids(notifies: true, lead: 0), ["begins", "checkin", "nag.Asr", "end.Asr"])
        let day = PrayerNotificationDay.moments(prayer: "Dhuhr", begins: begins, ends: ends, notifies: true, lead: 15, settings: settings)
        XCTAssertEqual(day.map(\.time), day.map(\.time).sorted())
        XCTAssertEqual(day.first { $0.id == "nag.Asr" }?.time, ends[0].time.addingTimeInterval(-30 * 60))
        XCTAssertEqual(day.filter { !$0.sends }.map(\.id), ["end.Asr"])

        settings.pauseNagging(forHours: 24)
        XCTAssertEqual(ids(notifies: true, lead: 0), ["begins", "end.Asr"], "a paused day still promised reminders")
    }

    /// One prayer's own page promises what will be sent and nothing more (2026-12-26): no check-in once the closing
    /// reminders have begun, no reminder before while those are paused, and a traveler's pair as one prayer.
    func testTheDaysTimelinePromisesNothingThatWillNotCome() {
        let begins = Date(timeIntervalSince1970: 1_800_000_000)
        let ends = [(name: "Asr", time: begins.addingTimeInterval(3600))]
        settings.preNotificationsPausedUntil = 0
        func day(_ second: String? = nil) -> [PrayerNotificationDay.Moment] {
            PrayerNotificationDay.moments(prayer: "Dhuhr", pairedWith: second, begins: begins, ends: ends, notifies: true, lead: 10, settings: settings)
        }
        settings.setNagging(true, for: "Dhuhr")
        settings.naggingFollowUpMinutes = 20
        XCTAssertTrue(day().map(\.id).contains("checkin"), "20 minutes in, 40 before the end")
        settings.naggingFollowUpMinutes = 45
        XCTAssertFalse(day().map(\.id).contains("checkin"), "the closing reminders begin 30 minutes before the end")

        settings.preNotificationsPausedUntil = Date().addingTimeInterval(3600).timeIntervalSince1970
        XCTAssertFalse(day().map(\.id).contains("lead"), "paused reminders were still promised")
        settings.preNotificationsPausedUntil = 0
        XCTAssertTrue(day().map(\.id).contains("lead"))

        settings.setNagging(false, for: "Dhuhr")
        settings.setNagging(true, for: "Asr")
        XCTAssertFalse(day().map(\.id).contains("nag.Asr"))
        XCTAssertTrue(day("Asr").map(\.id).contains("nag.Asr"), "a pair is asked about as its second prayer")
        XCTAssertTrue(day("Asr").first { $0.id == "nag.Asr" }?.title.contains("/") == true, "and named as both")
    }

    // MARK: The preview of the day

    private let dawn = Date(timeIntervalSince1970: 1_800_000_000)

    private func prayer(_ name: String, hour: Double) -> Prayer {
        Prayer(nameArabic: "", nameTransliteration: name, nameEnglish: "", time: dawn.addingTimeInterval(hour * 3600),
               image: "sun.max", rakah: "0", sunnahBefore: "0", sunnahAfter: "0")
    }

    private var day: [Prayer] {
        [prayer("Fajr", hour: 0), prayer("Shurooq", hour: 1.5), prayer("Dhuhr", hour: 7), prayer("Asr", hour: 10),
         prayer("Maghrib", hour: 12), prayer("Isha", hour: 13.5)]
    }

    private func plainDay() {
        for key in [\Settings.notificationFajr, \.notificationDhuhr, \.notificationAsr, \.notificationMaghrib, \.notificationIsha] {
            settings[keyPath: key] = true
        }
        for key in [\Settings.preNotificationFajr, \.preNotificationDhuhr, \.preNotificationAsr, \.preNotificationMaghrib, \.preNotificationIsha] {
            settings[keyPath: key] = 0
        }
        settings.notificationSunrise = false
        settings.showIslamicMidnight = false
        settings.naggingFollowUpMinutes = 0
        settings.preNotificationsPausedUntil = 0
        settings.notificationsPausedUntil = 0
    }

    private func hours(_ dates: [Date]) -> [Int] { dates.map { Int($0.timeIntervalSince(dawn) / 60) } }

    func testThePreviewListsTheFivePrayers() {
        plainDay()
        settings.adhanNotificationSound = "default"
        let rows = settings.notificationDay(day, nextFajr: prayer("Fajr", hour: 24))
        XCTAssertEqual(rows.map(\.name), Settings.naggablePrayers, "Shurooq is off, so it is not in the day")
        XCTAssertTrue(rows.allSatisfy { $0.isOn && $0.reminder == nil && $0.questions.isEmpty && !$0.playsAdhan })

        settings.notificationSunrise = true
        settings.setNotification(false, forPrayer: "Asr")
        let changed = settings.notificationDay(day, nextFajr: prayer("Fajr", hour: 24))
        XCTAssertEqual(changed.map(\.name), ["Fajr", "Shurooq", "Dhuhr", "Asr", "Maghrib", "Isha"])
        XCTAssertEqual(changed.filter { !$0.isOn }.map(\.name), ["Asr"], "a prayer that is off stays in the day, as off")

        settings.setNotification(false, forPrayer: "Shurooq")
        let kept = settings.notificationDay(day, nextFajr: prayer("Fajr", hour: 24), keeping: ["Shurooq"])
        XCTAssertEqual(kept.first { $0.name == "Shurooq" }?.isOn, false, "a time turned off in the preview can be tapped back on")
    }

    func testThePreviewAsksAboutThePrayerThatIsEnding() {
        plainDay()
        settings.preNotificationDhuhr = 10
        settings.setNaggingMode(true)
        settings.nagIshaEnd = .both
        let midnight = prayer("Islamic Midnight", hour: 18)
        let rows = settings.notificationDay(day + [midnight], nextFajr: prayer("Fajr", hour: 24))
        XCTAssertEqual(rows.map(\.name), Settings.naggablePrayers, "midnight is only the end of Isha here, not a time of its own")
        let byName = Dictionary(uniqueKeysWithValues: rows.map { ($0.name, $0) })

        XCTAssertEqual(byName["Fajr"].map { hours($0.questions) }, [60, 75, 80, 85], "Fajr is asked about before Shurooq")
        XCTAssertEqual(byName["Dhuhr"].map { hours($0.questions) }, [570, 585, 590, 595])
        XCTAssertEqual(byName["Dhuhr"]?.reminder, dawn.addingTimeInterval(7 * 3600 - 600))
        XCTAssertEqual(byName["Isha"].map { hours($0.questions) }, [1050, 1065, 1070, 1075, 1410, 1425, 1430, 1435],
                       "Isha has two ends, its midnight and tomorrow's Fajr")
        XCTAssertEqual(rows.reduce(0) { $0 + $1.questions.count }, settings.naggingRemindersPerDay,
                       "the preview and the count under How Often disagree")

        settings.naggingFollowUpMinutes = 30
        let checked = settings.notificationDay(day + [midnight], nextFajr: prayer("Fajr", hour: 24))
        XCTAssertEqual(checked.first { $0.name == "Dhuhr" }.map { hours($0.questions).first }, 450)
        XCTAssertEqual(checked.reduce(0) { $0 + $1.questions.count }, settings.naggingRemindersPerDay)
    }

    func testThePreviewKeepsATravelersPairsTogether() {
        plainDay()
        settings.setNaggingMode(true)
        settings.nagIshaEnd = .fajr
        let pairs = [prayer("Fajr", hour: 0), prayer("Shurooq", hour: 1.5), prayer("Dhuhr/Asr", hour: 7), prayer("Maghrib/Isha", hour: 12)]
        let rows = settings.notificationDay(pairs, nextFajr: prayer("Fajr", hour: 24))
        XCTAssertEqual(rows.map(\.name), ["Fajr", "Dhuhr/Asr", "Maghrib/Isha"])
        XCTAssertEqual(rows.first { $0.name == "Dhuhr/Asr" }.map { hours($0.questions) }, [690, 705, 710, 715])
        XCTAssertEqual(rows.last.map { hours($0.questions) }, [1410, 1425, 1430, 1435])
        settings.setNotification(false, forPrayer: "Dhuhr/Asr")
        XCTAssertFalse(settings.notificationDhuhr)
        XCTAssertTrue(settings.notificationAsr, "turning a pair off reached the prayer that does not ring")
    }

    func testThePreviewKeepsAPausesPromise() {
        plainDay()
        settings.preNotificationDhuhr = 10
        settings.setNaggingMode(true)
        settings.pauseNagging(forHours: 24)
        settings.preNotificationsPausedUntil = Date().addingTimeInterval(3600).timeIntervalSince1970
        let rows = settings.notificationDay(day, nextFajr: prayer("Fajr", hour: 24))
        XCTAssertTrue(rows.allSatisfy { $0.questions.isEmpty && $0.reminder == nil && $0.isOn })
    }
}

/// A pause ("Pause for Today", or the nagging pause) belongs to the phone it was set on: a backup saved
/// during one must not silence the phone it is restored to, and a reset must not leave the adhans quiet.
final class PauseStorageTests: XCTestCase {
    func testAPauseIsNeverBackedUp() {
        for key in Settings.pauseStorageKeys {
            XCTAssertFalse(CloudManifest.preferenceKeySet.contains(key), key)
            XCTAssertFalse(CloudManifest.contentKeySet.contains(key), key)
            XCTAssertTrue(CloudManifest.deviceOnlyKeySet.contains(key), key)
        }
    }

    func testAResetEndsAPause() {
        for key in Settings.pauseStorageKeys {
            XCTAssertFalse(Settings.isResetSpared(key), key)
        }
    }

    func testThePausesAreSavedUnderTheListedKeys() {
        let settings = Settings.shared
        let store = UserDefaults.standard
        let saved = Settings.pauseStorageKeys.map { ($0, store.object(forKey: $0)) }
        defer { for (key, value) in saved { store.set(value, forKey: key) } }

        for key in Settings.pauseStorageKeys { store.removeObject(forKey: key) }
        let end = Date().addingTimeInterval(3600).timeIntervalSince1970
        settings.naggingPausedUntil = end
        settings.preNotificationsPausedUntil = end
        settings.notificationsPausedUntil = end
        for key in Settings.pauseStorageKeys {
            XCTAssertEqual(store.double(forKey: key), end, key)
        }
        settings.naggingPausedUntil = 0
        settings.preNotificationsPausedUntil = 0
        settings.notificationsPausedUntil = 0
    }
}
