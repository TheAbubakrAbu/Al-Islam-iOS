#if HAS_ICLOUD_BACKUP
import XCTest
@testable import iPhone

/// Two devices on one backup (`CloudSyncMerge`, `CloudSyncRound`): made-up devices and a made-up iCloud, so nothing
/// here reads or writes the app's own data. Every test ends on the same two questions: do both devices say the same,
/// and is anything either of them had missing?
@MainActor
final class CloudSyncTests: XCTestCase {
    // MARK: The stand-ins

    private final class Device: CloudSyncDevice {
        let id: String
        var defaults: [String: Any] = [:]
        var appGroup: [String: Any] = [:]
        var files: [String: Data] = [:]
        /// The real one is a file and a word that names it (`CloudSyncFiles`).
        var agreed: CloudSyncBase?
        var uploads: [CloudSnapshot] = []
        var copies: [CloudSnapshot] = []
        var damaged: Set<String> = []
        var canChangeNow = true
        var lastSavedDigest: String?
        var stamps: [String: Double] = [:]
        /// Runs at every look at the device: a tap that lands meanwhile.
        var beforeCapture: (() -> Void)?

        let kind: String

        init(_ id: String, kind: String? = nil) { (self.id, self.kind) = (id, kind ?? id) }

        func capture() -> CloudSnapshot {
            beforeCapture?()
            var snapshot = CloudSnapshot()
            (snapshot.deviceID, snapshot.deviceKind) = (id, kind)
            (snapshot.defaults, snapshot.appGroup, snapshot.files) = (defaults, appGroup, files)
            return snapshot
        }
        func base() async -> CloudSyncBase? { agreed }
        func prepare(_ base: CloudSyncBase) async {}
        func agree(on base: CloudSyncBase) {
            if agreed?.tag != base.tag { uploads = [] }
            agreed = base
        }
        func prepareUpload(_ snapshot: CloudSnapshot) async { uploads.append(snapshot) }
        func landed(as base: CloudSyncBase) { agree(on: base) }
        func unansweredUploads() async -> [CloudSnapshot] { uploads.reversed() }
        var hasRoom = true
        func keepCopy(of local: CloudSnapshot, joining: Bool) async -> Bool {
            if hasRoom { copies.append(local) }
            return hasRoom
        }
        func recognizes(_ remote: CloudSnapshot) -> Bool {
            remote.sync == nil && remote.deviceID == id && remote.contentDigest == lastSavedDigest
        }
        func changeStamps(for local: CloudSnapshot, against base: CloudSnapshot?) -> [String: Double] { stamps }
        func write(_ outcome: CloudSyncMerge.Outcome, agreeingOn base: CloudSyncBase) {
            agree(on: base)
            for (key, value) in outcome.defaults { defaults[key] = value }
            for (key, value) in outcome.appGroup { appGroup[key] = value }
            for (name, data) in outcome.files { files[name] = data }
        }

        subscript(json key: String) -> Any? {
            get { CloudJSON.object(defaults[key]) }
            set { defaults[key] = newValue.flatMap { CloudJSON.data($0) } }
        }
        func set(_ key: String, _ value: Any?, at time: Double) { defaults[key] = value; stamps[key] = time }
        func numbers(_ key: String) -> Set<Int> { Set((self[json: key] as? [Int]) ?? []) }
        func notes() -> [Int: String] {
            (self[json: "bookmarkedAyahsData"] as? [[String: Any]] ?? []).reduce(into: [:]) { $0[$1["ayah"] as! Int] = $1["note"] as? String ?? "" }
        }
        var journal: [[String: Any]] {
            get { CloudJSON.object(files["journal.json"]) as? [[String: Any]] ?? [] }
            set { files["journal.json"] = CloudJSON.data(newValue) }
        }
    }

    private final class Store: CloudSyncStore {
        var snapshot: CloudSnapshot?
        var version = 0
        var failsNextSave = false
        /// The save arrives, and its answer does not.
        var losesNextAnswer = false
        /// The save is given up on, and arrives after all, ahead of the next one.
        var delaysNextSave = false
        private var late: (snapshot: CloudSnapshot, tag: String?)?
        /// Runs once, just before a save lands: the other device got there first.
        var beforeSave: (() async throws -> Void)?
        var downloads = 0, uploads = 0

        func currentTag() async throws -> String? { snapshot == nil ? nil : "\(version)" }
        func fetch() async throws -> (snapshot: CloudSnapshot, tag: String)? {
            downloads += 1
            // Through the bytes, as it really travels.
            return try snapshot.map { (try CloudSnapshot.decode(try $0.encoded()), "\(version)") }
        }
        func save(_ new: CloudSnapshot, replacing tag: String?) async throws -> String {
            if let race = beforeSave { beforeSave = nil; try await race() }
            if let arrived = late {
                late = nil
                if arrived.tag == (snapshot == nil ? nil : "\(version)") { uploads += 1; version += 1; snapshot = arrived.snapshot }
            }
            if failsNextSave { failsNextSave = false; throw URLError(.notConnectedToInternet) }
            if delaysNextSave { delaysNextSave = false; late = (new, tag); throw URLError(.timedOut) }
            guard tag == (snapshot == nil ? nil : "\(version)") else { throw CloudSyncConflict() }
            uploads += 1; version += 1; snapshot = new
            if losesNextAnswer { losesNextAnswer = false; throw URLError(.timedOut) }
            return "\(version)"
        }
    }

    private func bookmark(_ ayah: Int, note: String? = nil) -> [String: Any] {
        var row: [String: Any] = ["surah": 2, "ayah": ayah, "qiraah": ""]
        if let note { row["note"] = note }
        return row
    }
    @discardableResult
    private func sync(_ device: Device, _ store: Store) async throws -> CloudSyncRound.Result {
        try await CloudSyncRound.run(device: device, store: store)
    }
    /// A phone and a Mac that already share a backup and hold the same things.
    private func pair(_ prepare: (Device) -> Void) async throws -> (Device, Device, Store) {
        let phone = Device("phone"), mac = Device("mac"), store = Store()
        prepare(phone)
        try await sync(phone, store); try await sync(mac, store); try await sync(phone, store)
        return (phone, mac, store)
    }
    private func settle(_ a: Device, _ b: Device, _ store: Store) async throws {
        try await sync(a, store); try await sync(b, store); try await sync(a, store)
        for key in CloudManifest.contentKeys + CloudManifest.preferenceKeys where !CloudSyncMerge.staysOnDevice(key) && key != "hadithBookCounts" {
            XCTAssertTrue(CloudSyncMerge.same(a.defaults[key], b.defaults[key]), "\(key) differs")
        }
        for name in CloudManifest.files { XCTAssertTrue(CloudSyncMerge.same(a.files[name], b.files[name]), "\(name) differs") }
        let uploads = store.uploads
        try await sync(a, store); try await sync(b, store)
        XCTAssertEqual(store.uploads, uploads, "two devices that agree send nothing")
    }

    // MARK: Joining

    func testJoiningKeepsBothDevicesThings() async throws {
        let phone = Device("phone"), mac = Device("mac"), store = Store()
        phone[json: "bookmarkedAyahsData"] = [bookmark(1, note: "phone"), bookmark(2)]
        phone[json: "prayerTrackerData"] = ["2026-12-01": ["Fajr": "onTime"]]
        phone.defaults["tasbihLifetimeCount"] = 100
        phone.appGroup["accentColor"] = "pink"
        phone.defaults["quranPageMode"] = true
        phone.journal = [["id": "p", "text": "from the phone", "updatedAt": 1]]
        mac[json: "bookmarkedAyahsData"] = [bookmark(1), bookmark(3)]
        mac[json: "prayerTrackerData"] = ["2026-12-01": ["Asr": "late"], "2026-12-02": ["Fajr": "onTime"]]
        mac.defaults["tasbihLifetimeCount"] = 40
        mac.appGroup["accentColor"] = "blue"
        mac.defaults["fontArabicSize"] = 44.0
        mac.journal = [["id": "m", "text": "from the Mac", "updatedAt": 2]]

        try await sync(phone, store)
        try await sync(mac, store)
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.notes(), [1: "phone", 2: "", 3: ""])
        XCTAssertEqual(mac[json: "prayerTrackerData"] as? [String: [String: String]],
                       ["2026-12-01": ["Fajr": "onTime", "Asr": "late"], "2026-12-02": ["Fajr": "onTime"]])
        XCTAssertEqual(mac.defaults["tasbihLifetimeCount"] as? Int, 100, "the larger, since they may be the same dhikr")
        XCTAssertEqual(Set(phone.journal.map { $0["id"] as! String }), ["p", "m"])
        XCTAssertEqual(mac.appGroup["accentColor"] as? String, "pink", "the settings are the phone's")
        XCTAssertEqual(mac.defaults["quranPageMode"] as? Bool, true)
        XCTAssertEqual(mac.defaults["fontArabicSize"] as? Double, 44, "a text size stays with its device")
        XCTAssertNil(phone.defaults["fontArabicSize"])
        XCTAssertEqual(store.snapshot?.sync?.deviceSettings["mac"]?["fontArabicSize"] as? Double, 44)
        XCTAssertEqual(Set(store.snapshot?.sync?.devices.keys.map { $0 } ?? []), ["phone", "mac"])
    }

    func testJoiningKeepsWhatWasWrittenOnBoth() async throws {
        let phone = Device("phone"), mac = Device("mac"), store = Store()
        phone.journal = [["id": "a", "text": "on the phone", "updatedAt": 5]]
        phone[json: "bookmarkedAyahsData"] = [bookmark(1, note: "phone note")]
        phone[json: "quranPlanData"] = ["startDate": 5, "pagesPerDay": 2]
        mac.journal = [["id": "a", "text": "on the Mac", "updatedAt": 9]]
        mac[json: "bookmarkedAyahsData"] = [bookmark(1, note: "Mac note")]
        mac[json: "quranPlanData"] = ["startDate": 9, "pagesPerDay": 20]
        try await sync(phone, store)
        try await settle(mac, phone, store)
        XCTAssertEqual(Set(phone.journal.map { $0["text"] as! String }), ["on the phone", "on the Mac"])
        let note = try XCTUnwrap(phone.notes()[1])
        XCTAssertTrue(note.contains("phone note") && note.contains("Mac note"), note)
        XCTAssertEqual((phone[json: "quranPlanData"] as? [String: Any])?["pagesPerDay"] as? Int, 2, "one plan can stay: the backup's")
    }

    /// Tapped on the iPhone instead of the Mac: the iPhone's settings are still the ones both have.
    func testAnIPhoneJoiningItsMacKeepsItsSettings() async throws {
        let phone = Device("phone", kind: "iPhone"), mac = Device("mac", kind: "Mac"), store = Store()
        mac.defaults["quranPageMode"] = false
        mac[json: "favoriteSurahsData"] = [1]
        phone.defaults["quranPageMode"] = true
        phone[json: "favoriteSurahsData"] = [2]
        try await sync(mac, store)
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.defaults["quranPageMode"] as? Bool, true)
        XCTAssertEqual(mac.numbers("favoriteSurahsData"), [1, 2])
    }

    func testANewIPhoneStartsFromTheLastOne() async throws {
        let (phone, mac, store) = try await pair { $0.defaults["fontArabicSize"] = 40.0; $0.defaults["notificationFajr"] = false }
        mac.defaults["fontArabicSize"] = 60.0
        try await settle(phone, mac, store)
        let newPhone = Device("new", kind: "phone")
        _ = try await CloudSyncRound.run(device: newPhone, store: store, joining: .isNew)
        XCTAssertEqual(newPhone.defaults["fontArabicSize"] as? Double, 40)
        XCTAssertEqual(newPhone.defaults["notificationFajr"] as? Bool, false)
        try await settle(newPhone, mac, store)
        XCTAssertEqual(mac.defaults["fontArabicSize"] as? Double, 60)
    }

    /// Another riwayah counts the ayahs another way: the place read moves with the count, on both devices.
    func testAChangeOfRiwayahMovesTheReadingPlace() async throws {
        let (phone, mac, store) = try await pair {
            ($0.defaults["lastReadSurah"], $0.defaults["lastReadAyah"], $0.defaults["lastReadTimestamp"]) = (2, 255, 100.0)
        }
        phone.defaults["displayQiraah"] = "Warsh an Nafi"
        let warsh = CloudSnapshot.readingPlacesRenumbered(phone.defaults, from: Settings.numberingTag(for: ""),
                                                          to: Settings.numberingTag(for: "Warsh an Nafi"))
        phone.defaults["lastReadAyah"] = warsh["lastReadAyah"]
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.defaults["displayQiraah"] as? String, "Warsh an Nafi")
        XCTAssertEqual(mac.defaults["lastReadAyah"] as? Int, warsh["lastReadAyah"] as? Int)
        XCTAssertNotEqual(warsh["lastReadAyah"] as? Int, 255, "the test means nothing if the count is the same")
    }

    /// The backup this device made alone, before two could share one, is what it last agreed on: a bookmark removed
    /// since that save stays removed, and a setting changed since stays changed.
    func testUpdatingADeviceThatBackedUpAlone() async throws {
        let phone = Device("phone"), store = Store()
        phone[json: "bookmarkedAyahsData"] = [bookmark(1), bookmark(2)]
        phone.defaults["quranPageMode"] = true
        let old = phone.capture()
        (store.snapshot, store.version, phone.lastSavedDigest) = (old, 1, old.contentDigest)
        phone[json: "bookmarkedAyahsData"] = [bookmark(2)]
        phone.defaults["quranPageMode"] = false
        try await sync(phone, store)
        XCTAssertEqual(phone.notes(), [2: ""])
        XCTAssertEqual(phone.defaults["quranPageMode"] as? Bool, false)
        XCTAssertEqual(store.snapshot?.defaults["quranPageMode"] as? Bool, false)

        // The same backup with no word of what was last saved: nothing is taken for a deletion.
        let other = Device("phone")
        other[json: "bookmarkedAyahsData"] = [bookmark(3)]
        other.defaults["quranPageMode"] = false
        (store.snapshot, store.version) = (old, 7)
        try await sync(other, store)
        XCTAssertEqual(Set(other.notes().keys), [1, 2, 3])
        XCTAssertEqual(other.defaults["quranPageMode"] as? Bool, false, "its own backup, its own settings")
    }

    // MARK: Adding, deleting, changing

    func testAddedOnEitherAndDeletedOnOne() async throws {
        let (phone, mac, store) = try await pair {
            $0[json: "bookmarkedAyahsData"] = [self.bookmark(1), self.bookmark(2), self.bookmark(3)]
            $0[json: "favoriteSurahsData"] = [1, 18, 36]
        }
        phone[json: "bookmarkedAyahsData"] = [bookmark(1), bookmark(3), bookmark(4)]
        phone[json: "favoriteSurahsData"] = [18, 36, 67]
        mac[json: "bookmarkedAyahsData"] = [bookmark(1), bookmark(2), bookmark(5)]
        mac[json: "favoriteSurahsData"] = [1, 18, 55]
        try await settle(phone, mac, store)
        XCTAssertEqual(Set(mac.notes().keys), [1, 4, 5])
        XCTAssertEqual(mac.numbers("favoriteSurahsData"), [18, 67, 55])
    }

    func testAChangeOutlivesADeletion() async throws {
        let (phone, mac, store) = try await pair { $0[json: "bookmarkedAyahsData"] = [self.bookmark(1), self.bookmark(2)] }
        phone[json: "bookmarkedAyahsData"] = [bookmark(2)]
        mac[json: "bookmarkedAyahsData"] = [bookmark(1, note: "written since"), bookmark(2)]
        try await settle(phone, mac, store)
        XCTAssertEqual(phone.notes(), [1: "written since", 2: ""])
    }

    func testEverythingDeletedOnOneDeviceGoesFromTheOther() async throws {
        let (phone, mac, store) = try await pair {
            $0[json: "bookmarkedAyahsData"] = [self.bookmark(1), self.bookmark(2)]
            $0.defaults["themeHighlightsLit"] = CloudJSON.data([["id": "patience"]])
        }
        mac[json: "bookmarkedAyahsData"] = [[String: Any]]()
        mac.defaults["themeHighlightsLit"] = nil
        try await settle(mac, phone, store)
        XCTAssertEqual(phone.notes(), [:])
        XCTAssertNil(phone.defaults["themeHighlightsLit"])
    }

    func testWritingChangedOnBothIsKeptFromBoth() async throws {
        let (phone, mac, store) = try await pair {
            $0[json: "bookmarkedAyahsData"] = [self.bookmark(1, note: "first")]
            $0.journal = [["id": "a", "text": "first", "title": "Khutbah", "updatedAt": 1]]
        }
        phone[json: "bookmarkedAyahsData"] = [bookmark(1, note: "on the phone")]
        phone.journal = [["id": "a", "text": "on the phone", "title": "Khutbah", "updatedAt": 5]]
        mac[json: "bookmarkedAyahsData"] = [bookmark(1, note: "on the Mac")]
        mac.journal = [["id": "a", "text": "on the Mac", "title": "Khutbah", "updatedAt": 9]]
        try await settle(phone, mac, store)
        let note = try XCTUnwrap(phone.notes()[1])
        XCTAssertTrue(note.contains("on the phone") && note.contains("on the Mac"), note)
        XCTAssertEqual(phone.journal.count, 2, "both pages are there, once each")
        XCTAssertEqual(phone.journal.first { $0["id"] as? String == "a" }?["text"] as? String, "on the Mac", "the later keeps its place")
        XCTAssertTrue(phone.journal.contains { $0["text"] as? String == "on the phone" })
    }

    // MARK: Counting

    func testCountsAddUp() async throws {
        let (phone, mac, store) = try await pair {
            $0.defaults["tasbihLifetimeCount"] = 100
            $0.defaults["tasbihFreeCount"] = 10
            $0.defaults["tasbihPresetCounts"] = ["1": 7]
            $0.defaults["tasbihCountsByDay"] = ["2026-12-28": 100]
            $0.defaults["letterQuizBestStreak"] = 4
            $0.files["activity-log.json"] = CloudJSON.data(["2026-12-28": ["dhikr": 100]])
            $0.files["usage-log.json"] = CloudJSON.data(["2026-12-28": ["o": 3, "x": 900]])
        }
        for (device, dhikr, best) in [(phone, 33, 6), (mac, 33, 9)] {
            device.defaults["tasbihLifetimeCount"] = 100 + dhikr
            device.defaults["tasbihFreeCount"] = 10 + dhikr
            device.defaults["tasbihPresetCounts"] = ["1": 7, "2": dhikr]
            device.defaults["tasbihCountsByDay"] = ["2026-12-28": 100, "2026-12-29": dhikr]
            device.defaults["letterQuizBestStreak"] = best
            device.files["activity-log.json"] = CloudJSON.data(["2026-12-28": ["dhikr": 100], "2026-12-29": ["dhikr": dhikr]])
            device.files["usage-log.json"] = CloudJSON.data(["2026-12-28": ["o": 4, "x": 900 + best]])
        }
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.defaults["tasbihLifetimeCount"] as? Int, 166)
        XCTAssertEqual(mac.defaults["tasbihFreeCount"] as? Int, 76)
        XCTAssertEqual(mac.defaults["tasbihPresetCounts"] as? [String: Int], ["1": 7, "2": 66])
        XCTAssertEqual(mac.defaults["tasbihCountsByDay"] as? [String: Int], ["2026-12-28": 100, "2026-12-29": 66])
        XCTAssertEqual(mac.defaults["letterQuizBestStreak"] as? Int, 9, "a record is the best of the two, not their sum")
        XCTAssertEqual(CloudJSON.object(mac.files["activity-log.json"]) as? [String: [String: Int]], ["2026-12-28": ["dhikr": 100], "2026-12-29": ["dhikr": 66]])
        XCTAssertEqual(CloudJSON.object(mac.files["usage-log.json"]) as? [String: [String: Int]], ["2026-12-28": ["o": 5, "x": 909]])
    }

    func testACounterStartedAgain() async throws {
        let (phone, mac, store) = try await pair { $0.defaults["tasbihFreeCount"] = 100 }
        phone.defaults["tasbihFreeCount"] = 0
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.defaults["tasbihFreeCount"] as? Int, 0)
        phone.defaults["tasbihFreeCount"] = 20
        mac.defaults["tasbihFreeCount"] = 5
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.defaults["tasbihFreeCount"] as? Int, 25)
    }

    // MARK: Prayers and places

    func testPrayers() async throws {
        let (phone, mac, store) = try await pair {
            $0[json: "prayerTrackerData"] = ["d1": ["Fajr": "onTime", "Asr": "late", "Isha": "missed"]]
        }
        // Taken back on the phone; set two ways; added on each.
        phone[json: "prayerTrackerData"] = ["d1": ["Asr": "late", "Isha": "late"], "d2": ["Fajr": "missed"]]
        mac[json: "prayerTrackerData"] = ["d1": ["Fajr": "onTime", "Asr": "late", "Isha": "missed"], "d2": ["Fajr": "onTime", "Dhuhr": "onTime"]]
        try await settle(phone, mac, store)
        XCTAssertEqual(mac[json: "prayerTrackerData"] as? [String: [String: String]],
                       ["d1": ["Asr": "late", "Isha": "late"], "d2": ["Fajr": "onTime", "Dhuhr": "onTime"]])
    }

    func testTheLaterReadingPlaceIsTakenWhole() async throws {
        let (phone, mac, store) = try await pair {
            ($0.defaults["lastReadSurah"], $0.defaults["lastReadAyah"], $0.defaults["lastReadTimestamp"]) = (2, 10, 100.0)
        }
        (phone.defaults["lastReadSurah"], phone.defaults["lastReadAyah"], phone.defaults["lastReadTimestamp"]) = (18, 5, 300.0)
        (mac.defaults["lastReadSurah"], mac.defaults["lastReadAyah"], mac.defaults["lastReadTimestamp"]) = (36, 40, 200.0)
        try await settle(mac, phone, store)
        XCTAssertEqual([mac.defaults["lastReadSurah"] as? Int, mac.defaults["lastReadAyah"] as? Int], [18, 5])
    }

    func testAKhatmReadOnTwoDevicesInOneDay() async throws {
        func plan(_ day: String, _ start: Int) -> [String: Any] {
            ["startDate": 1, "dayKey": day, "dayStartCompleted": start, "startCompleted": 0, "pagesPerDay": 4, "history": ["d0": 7]]
        }
        let (phone, mac, store) = try await pair {
            $0[json: "khatmCompletedAyahsData"] = [1, 2, 3]
            $0[json: "quranPlanData"] = plan("d1", 3)
        }
        phone[json: "khatmCompletedAyahsData"] = [1, 2, 3, 4, 5]
        phone[json: "quranPlanData"] = plan("d2", 3)
        mac[json: "khatmCompletedAyahsData"] = [1, 2, 3, 9]
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.numbers("khatmCompletedAyahsData"), [1, 2, 3, 4, 5, 9])
        let merged = try XCTUnwrap(mac[json: "quranPlanData"] as? [String: Any])
        XCTAssertEqual(merged["dayStartCompleted"] as? Int, 3, "all three were read today")
        XCTAssertEqual(merged["dayKey"] as? String, "d2")
    }

    /// Where a plan begins is newer than some devices: one on an older version writes the plan back without it, alone or
    /// while the other device changed it too.
    func testAPlansStartOutlivesAnOlderVersion() async throws {
        func plan(_ day: String, _ read: Int, start: Int?) -> [String: Any] {
            var plan: [String: Any] = ["startDate": 1, "dayKey": day, "dayStartCompleted": read, "startCompleted": 0, "pagesPerDay": 4]
            if let start { plan["start"] = start }
            return plan
        }
        func start(_ device: Device) -> Int? { (device[json: "quranPlanData"] as? [String: Any])?["start"] as? Int }
        let (phone, mac, store) = try await pair { $0[json: "quranPlanData"] = plan("d1", 3, start: 36_001) }
        mac[json: "quranPlanData"] = plan("d2", 9, start: nil)
        try await settle(mac, phone, store)
        XCTAssertEqual([start(phone), start(mac)], [36_001, 36_001], "changed on the older one alone")
        XCTAssertEqual((phone[json: "quranPlanData"] as? [String: Any])?["dayKey"] as? String, "d2")

        phone[json: "quranPlanData"] = plan("d3", 9, start: 36_001)
        mac[json: "quranPlanData"] = plan("d4", 12, start: nil)
        try await settle(phone, mac, store)
        XCTAssertEqual([start(phone), start(mac)], [36_001, 36_001], "changed on both")

        // Another plan, begun later with no start: not this one's.
        var later = plan("d5", 0, start: nil)
        later["startDate"] = 50
        mac[json: "quranPlanData"] = later
        try await settle(mac, phone, store)
        XCTAssertEqual([start(phone), start(mac)], [nil, nil])
    }

    // MARK: Settings

    func testTheLaterSettingWinsAndEachDeviceKeepsItsOwn() async throws {
        let (phone, mac, store) = try await pair { $0.appGroup["accentColor"] = "pink" }
        (phone.appGroup["accentColor"], phone.stamps["accentColor"]) = ("blue", 50)
        phone.set("showTajweedColors", false, at: 10)
        phone.defaults["notificationFajr"] = false
        (mac.appGroup["accentColor"], mac.stamps["accentColor"]) = ("red", 40)
        mac.set("showTajweedColors", true, at: 20)
        try await settle(mac, phone, store)
        XCTAssertEqual(mac.appGroup["accentColor"] as? String, "blue")
        XCTAssertEqual(phone.appGroup["accentColor"] as? String, "blue")
        XCTAssertEqual(phone.defaults["showTajweedColors"] as? Bool, true)
        XCTAssertNil(mac.defaults["notificationFajr"])
        XCTAssertEqual(phone.defaults["notificationFajr"] as? Bool, false)

        // Back to its default on one device, and so on the other.
        phone.appGroup["accentColor"] = nil
        try await settle(phone, mac, store)
        XCTAssertNil(mac.appGroup["accentColor"])
    }

    func testTheCalculationStaysWhileTheAppPicksItByPlace() async throws {
        let (phone, mac, store) = try await pair { _ in }
        phone.appGroup["prayerCalculation"] = "Egypt"
        mac.appGroup["prayerCalculation"] = "North America"
        try await sync(phone, store); try await sync(mac, store); try await sync(phone, store)
        XCTAssertEqual(phone.appGroup["prayerCalculation"] as? String, "Egypt")
        XCTAssertEqual(mac.appGroup["prayerCalculation"] as? String, "North America")
        phone.defaults["calculationAutomatic"] = false
        (phone.appGroup["prayerCalculation"], phone.stamps["prayerCalculation"]) = ("Karachi", 90)
        mac.stamps["prayerCalculation"] = 10
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.appGroup["prayerCalculation"] as? String, "Karachi")
    }

    // MARK: What must never read as a deletion

    func testWhatAnOlderVersionLeavesOutStays() async throws {
        let (phone, mac, store) = try await pair {
            $0.defaults["quranBackground"] = "sepia"
            $0[json: "bookmarkedAyahsData"] = [self.bookmark(1)]
        }
        // A version that knows nothing of sharing, or of this setting, saves over the backup.
        var old = CloudSnapshot()
        old.deviceID = "old phone"
        old.defaults["bookmarkedAyahsData"] = CloudJSON.data([bookmark(1), bookmark(2)])
        (store.snapshot, store.version) = (old, store.version + 1)
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.defaults["quranBackground"] as? String, "sepia")
        XCTAssertEqual(Set(mac.notes().keys), [1, 2])
    }

    func testWhatANewerVersionAddsTravelsOn() async throws {
        let (phone, mac, store) = try await pair { _ in }
        store.snapshot?.defaults["aSettingFromNextYear"] = "kept"
        store.snapshot?.files["next-year.json"] = Data("[1]".utf8)
        store.version += 1
        phone.defaults["showTajweedColors"] = false
        try await settle(phone, mac, store)
        XCTAssertEqual(store.snapshot?.defaults["aSettingFromNextYear"] as? String, "kept")
        XCTAssertNotNil(store.snapshot?.files["next-year.json"])
        XCTAssertNil(mac.defaults["aSettingFromNextYear"])
    }

    func testWhatCouldNotBeReadIsNotDeleted() async throws {
        let (phone, mac, store) = try await pair {
            $0[json: "bookmarkedAyahsData"] = [self.bookmark(1), self.bookmark(2)]
            $0.journal = [["id": "a", "text": "mine", "updatedAt": 1]]
        }
        phone.files["journal.json"] = nil
        phone.defaults["bookmarkedAyahsData"] = nil
        phone.damaged = ["bookmarkedAyahsData"]
        try await settle(phone, mac, store)
        XCTAssertEqual(phone.journal.count, 1, "and it comes back")
        XCTAssertEqual(Set(phone.notes().keys), [1, 2])
        XCTAssertEqual(mac.journal.count, 1)

        // Set aside, and begun again since: the new one joins the old ones.
        phone[json: "bookmarkedAyahsData"] = [bookmark(9)]
        phone.journal = [["id": "b", "text": "new", "updatedAt": 2]]
        phone.damaged = ["bookmarkedAyahsData", "journal.json"]
        try await sync(phone, store)
        phone.damaged = []
        try await settle(phone, mac, store)
        XCTAssertEqual(Set(mac.notes().keys), [1, 2, 9])
        XCTAssertEqual(mac.journal.count, 2)
    }

    /// A device that lost its last writes (a battery that died) has a base it can no longer trust, and comes back
    /// with none.
    func testADeviceWithoutItsBaseDeletesNothing() async throws {
        let (phone, mac, store) = try await pair { $0[json: "bookmarkedAyahsData"] = [self.bookmark(1), self.bookmark(2)] }
        phone[json: "bookmarkedAyahsData"] = [bookmark(1)]
        phone.agreed = nil
        try await settle(phone, mac, store)
        XCTAssertEqual(Set(mac.notes().keys), [1, 2])
    }

    // MARK: The round itself

    func testBothSaveAtOnce() async throws {
        let (phone, mac, store) = try await pair { $0.defaults["tasbihLifetimeCount"] = 10 }
        phone.defaults["tasbihLifetimeCount"] = 15
        mac.defaults["tasbihLifetimeCount"] = 12
        store.beforeSave = { [self] in _ = try await sync(mac, store) }
        try await sync(phone, store)
        try await settle(phone, mac, store)
        XCTAssertEqual(phone.defaults["tasbihLifetimeCount"] as? Int, 17)
    }

    func testASaveThatFailsIsNotCountedTwice() async throws {
        let (phone, mac, store) = try await pair { $0.defaults["tasbihLifetimeCount"] = 10 }
        mac.defaults["tasbihLifetimeCount"] = 12
        try await sync(mac, store)
        phone.defaults["tasbihLifetimeCount"] = 15
        for _ in 0..<3 {
            store.failsNextSave = true
            do { try await sync(phone, store); XCTFail("the save should fail") } catch is URLError {}
            XCTAssertEqual(phone.defaults["tasbihLifetimeCount"] as? Int, 17)
        }
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.defaults["tasbihLifetimeCount"] as? Int, 17)
    }

    /// The upload arrived and its answer did not: what was counted before it and after it is counted once.
    func testAnUploadWhoseAnswerNeverCame() async throws {
        let (phone, mac, store) = try await pair { $0.defaults["tasbihLifetimeCount"] = 100 }
        phone.defaults["tasbihLifetimeCount"] = 133
        store.losesNextAnswer = true
        do { try await sync(phone, store); XCTFail("no answer came") } catch is URLError {}
        phone.defaults["tasbihLifetimeCount"] = 166
        // And the Mac has built on it since.
        try await sync(mac, store)
        mac.defaults["tasbihLifetimeCount"] = 143
        try await sync(mac, store)
        try await settle(phone, mac, store)
        XCTAssertEqual(phone.defaults["tasbihLifetimeCount"] as? Int, 176)
    }

    /// An upload without its answer matters until the two next agree, and not a day longer: kept, it would count
    /// again whatever has come in since.
    func testAnOldUnansweredUploadIsForgotten() async throws {
        let (phone, mac, store) = try await pair { $0.defaults["tasbihLifetimeCount"] = 100 }
        phone.defaults["tasbihLifetimeCount"] = 110
        store.losesNextAnswer = true
        do { try await sync(phone, store); XCTFail("no answer came") } catch is URLError {}
        // From here the phone only listens, and nothing of its own goes up.
        for round in 1...4 {
            try await sync(mac, store)
            mac.defaults["tasbihLifetimeCount"] = 110 + round * 10
            try await sync(mac, store)
            try await sync(phone, store)
            XCTAssertEqual(phone.defaults["tasbihLifetimeCount"] as? Int, 110 + round * 10)
        }
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.defaults["tasbihLifetimeCount"] as? Int, 150)
    }

    /// Given up on, sent again with more in it, and then the first one lands after all.
    func testAnUploadThatArrivesLate() async throws {
        let (phone, mac, store) = try await pair { $0.defaults["tasbihLifetimeCount"] = 100 }
        phone.defaults["tasbihLifetimeCount"] = 133
        store.delaysNextSave = true
        do { try await sync(phone, store); XCTFail("no answer came") } catch is URLError {}
        phone.defaults["tasbihLifetimeCount"] = 140
        try await sync(phone, store)
        try await settle(phone, mac, store)
        XCTAssertEqual(mac.defaults["tasbihLifetimeCount"] as? Int, 140)
    }

    func testATapWhileTheTwoAreCompared() async throws {
        let (phone, mac, store) = try await pair { $0.defaults["tasbihLifetimeCount"] = 10 }
        mac.defaults["tasbihLifetimeCount"] = 12
        try await sync(mac, store)
        var captures = 0
        phone.beforeCapture = { captures += 1; if captures == 2 { phone.defaults["tasbihLifetimeCount"] = 11 } }
        try await sync(phone, store)
        phone.beforeCapture = nil
        XCTAssertEqual(phone.defaults["tasbihLifetimeCount"] as? Int, 13)
        try await settle(phone, mac, store)
    }

    func testNothingChangesUnderSomeoneReading() async throws {
        let (phone, mac, store) = try await pair { $0.defaults["tasbihLifetimeCount"] = 10 }
        phone.defaults["tasbihLifetimeCount"] = 12
        try await sync(phone, store)
        mac.canChangeNow = false
        mac.defaults["tasbihLifetimeCount"] = 11
        let result = try await sync(mac, store)
        XCTAssertEqual(result, .waiting)
        XCTAssertEqual(mac.defaults["tasbihLifetimeCount"] as? Int, 11)
        mac.canChangeNow = true
        try await settle(mac, phone, store)
        XCTAssertEqual(mac.defaults["tasbihLifetimeCount"] as? Int, 13)
    }

    func testNothingNewCostsNoDownload() async throws {
        let (phone, mac, store) = try await pair { $0.defaults["tasbihLifetimeCount"] = 10 }
        try await settle(phone, mac, store)
        let downloads = store.downloads
        let result = try await sync(phone, store)
        XCTAssertEqual(result, .unchanged)
        XCTAssertEqual(store.downloads, downloads)
        // The clock alone is no reason to upload while the app is open.
        phone.files["usage-log.json"] = CloudJSON.data(["d": ["o": 1]])
        let held = try await CloudSyncRound.run(device: phone, store: store, holdsLogs: true)
        XCTAssertEqual(held, .unchanged)
        let sent = try await sync(phone, store)
        XCTAssertEqual(sent, .synced(changedHere: false, uploaded: true))
    }

    /// The same devices, changed at random a few hundred times, offline half the time: they always end up equal, and
    /// what was only ever added is all there.
    func testManyChangesOfflineAndOn() async throws {
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<12 {
            let phone = Device("phone"), mac = Device("mac"), store = Store()
            var added = Set<Int>(), dhikr = 0, next = 1, time = 1.0
            try await sync(phone, store); try await sync(mac, store)
            for _ in 0..<40 {
                let device = Bool.random(using: &generator) ? phone : mac
                time += 1
                switch Int.random(in: 0..<4, using: &generator) {
                case 0:
                    device[json: "savedSajdahAyahIDsData"] = (device[json: "savedSajdahAyahIDsData"] as? [Int] ?? []) + [next]
                    added.insert(next); next += 1
                case 1:
                    let more = Int.random(in: 1...33, using: &generator)
                    device.defaults["tasbihLifetimeCount"] = (device.defaults["tasbihLifetimeCount"] as? Int ?? 0) + more
                    dhikr += more
                case 2:
                    device.set("showTajweedColors", Bool.random(using: &generator), at: time)
                default:
                    let luck = Int.random(in: 0..<6, using: &generator)
                    (store.failsNextSave, store.losesNextAnswer, store.delaysNextSave) = (luck == 0, luck == 1, luck == 2)
                    _ = try? await sync(device, store)
                    (store.failsNextSave, store.losesNextAnswer, store.delaysNextSave) = (false, false, false)
                }
            }
            try await settle(phone, mac, store)
            XCTAssertEqual(mac.numbers("savedSajdahAyahIDsData"), added)
            XCTAssertEqual(phone.defaults["tasbihLifetimeCount"] as? Int ?? 0, dhikr)
        }
    }

    // MARK: What a device keeps

    /// A device that cannot put a copy of itself by first is left exactly as it was.
    func testNothingChangesWithoutACopy() async throws {
        let store = Store(), phone = Device("phone", kind: "iPhone"), mac = Device("mac", kind: "Mac")
        phone.defaults["tasbihLifetimeCount"] = 40
        _ = try await CloudSyncRound.run(device: phone, store: store)
        mac.defaults["tasbihLifetimeCount"] = 12
        mac.hasRoom = false
        do {
            _ = try await CloudSyncRound.run(device: mac, store: store)
            XCTFail("it changed the device without a copy")
        } catch is CloudSyncNoCopy {}
        XCTAssertEqual(mac.defaults["tasbihLifetimeCount"] as? Int, 12)
        XCTAssertNil(mac.agreed)

        mac.hasRoom = true
        _ = try await CloudSyncRound.run(device: mac, store: store)
        XCTAssertEqual(mac.defaults["tasbihLifetimeCount"] as? Int, 40)
        XCTAssertEqual(mac.copies.last?.defaults["tasbihLifetimeCount"] as? Int, 12)
    }

    func testWhatADeviceKeeps() async throws {
        let suite = "cloudsync.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite, isDirectory: true)
        let files = CloudSyncFiles(folder: folder, defaults: defaults)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: folder) }
        func state(_ count: Int) -> CloudSnapshot {
            var snapshot = CloudSnapshot()
            snapshot.deviceID = "me"
            snapshot.defaults["tasbihLifetimeCount"] = count
            snapshot.sync = .init()
            snapshot.sync?.devices["me"] = .init(kind: "Mac", savedAt: Date(timeIntervalSince1970: 5))
            return snapshot
        }
        func count(_ base: CloudSyncBase?) -> Int? { base?.snapshot.defaults["tasbihLifetimeCount"] as? Int }

        // Put by, and not counted on until agreed.
        let first = CloudSyncBase(tag: "t1", snapshot: state(1))
        await files.prepare(first, for: "P")
        var base = await files.base(for: "P")
        XCTAssertNil(base)
        files.agree(on: first, for: "P", damage: [])
        base = await files.base(for: "P")
        XCTAssertEqual([count(base) ?? 0, files.devices.count], [1, 1])
        XCTAssertEqual(files.devices["me"]?.kind, "Mac")
        let another = await files.base(for: "Q")
        XCTAssertNil(another, "another backup's base says nothing about this one")

        // An upload becomes the base once its answer is in, and the old one goes.
        await files.prepareUpload(state(7))
        await files.prepareUpload(state(2))
        var waiting = await files.unansweredUploads()
        XCTAssertEqual(waiting.map { $0.defaults["tasbihLifetimeCount"] as? Int }, [2, 7], "either may have arrived")
        files.landed(as: CloudSyncBase(tag: "t2", snapshot: state(2)), for: "P", damage: [])
        base = await files.base(for: "P")
        waiting = await files.unansweredUploads()
        XCTAssertEqual(count(base), 2)
        XCTAssertTrue(waiting.isEmpty)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 1)

        // One whose answer never came is over once the two agree on something else.
        await files.prepareUpload(state(8))
        let third = CloudSyncBase(tag: "t3", snapshot: state(3))
        await files.prepare(third, for: "P")
        files.agree(on: third, for: "P", damage: [])
        waiting = await files.unansweredUploads()
        XCTAssertTrue(waiting.isEmpty)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 1)

        // The defaults went back to before the last writes, or the file is gone: no base.
        defaults.set("P|t1", forKey: CloudSyncFiles.Key.agreed)
        base = await files.base(for: "P")
        XCTAssertNil(base)

        // A setting that changes twice is as late as its second change.
        let was = state(1)
        XCTAssertEqual(files.changeStamps(for: state(2), against: was, now: Date(timeIntervalSince1970: 10)), ["tasbihLifetimeCount": 10])
        XCTAssertEqual(files.changeStamps(for: state(2), against: was, now: Date(timeIntervalSince1970: 20)), ["tasbihLifetimeCount": 10])
        XCTAssertEqual(files.changeStamps(for: state(3), against: was, now: Date(timeIntervalSince1970: 30)), ["tasbihLifetimeCount": 30])
        XCTAssertEqual(files.changeStamps(for: state(1), against: was, now: Date(timeIntervalSince1970: 40)), [:])

        // One copy a day for a week, and the one from joining for good.
        let day = 86_400.0, start = 1_790_000_000.0
        await files.keepCopy(of: state(0), joining: true, now: Date(timeIntervalSince1970: start))
        for index in 1...10 {
            await files.keepCopy(of: state(index), joining: false, now: Date(timeIntervalSince1970: start + Double(index) * day))
            await files.keepCopy(of: state(99), joining: false, now: Date(timeIntervalSince1970: start + Double(index) * day + 60))
        }
        let copies = files.copies()
        XCTAssertEqual(copies.count, 8)
        XCTAssertEqual(copies.last?.isFromJoining, true)
        XCTAssertEqual(try CloudSnapshot.decode(Data(contentsOf: copies[0].url)).defaults["tasbihLifetimeCount"] as? Int, 10, "from before the day's first change")

        // Set aside since the last time, or before it.
        defaults.set(Data([1]), forKey: "bookmarkedAyahsData.corrupt")
        try Data([1]).write(to: folder.appendingPathComponent("journal.json.corrupt-20261229-101010"))
        XCTAssertEqual(files.newDamage(documents: folder), ["bookmarkedAyahsData", "journal.json"])
        files.agree(on: first, for: "P", damage: files.damage(documents: folder))
        XCTAssertEqual(files.newDamage(documents: folder), [])

        files.forgetBase()
        XCTAssertNil(files.agreedTag(for: "P"))
        XCTAssertEqual(files.copies().count, 8, "the copies stay when a device stops sharing")
        files.eraseEverything()
        XCTAssertTrue(files.copies().isEmpty)
    }

    // MARK: The backup as it travels

    func testTheSyncPartTravelsAndAnOldBackupHasNone() throws {
        var snapshot = CloudSnapshot()
        snapshot.defaults["showTajweedColors"] = true
        XCTAssertNil(try CloudSnapshot.decode(snapshot.encoded()).sync)
        let plain = snapshot.contentDigest
        snapshot.sync = .init()
        XCTAssertEqual(snapshot.contentDigest, plain)
        snapshot.sync?.knownKeys = ["a", "b"]
        snapshot.sync?.stamps = ["a": 4.5]
        snapshot.sync?.landed = ["x": "u1"]
        snapshot.sync?.devices["x"] = .init(kind: "Mac", savedAt: Date(timeIntervalSince1970: 9))
        snapshot.sync?.deviceSettings["x"] = ["fontArabicSize": 40.0]
        let back = try XCTUnwrap(CloudSnapshot.decode(snapshot.encoded()).sync)
        XCTAssertEqual(back.knownKeys, ["a", "b"])
        XCTAssertEqual(back.stamps, ["a": 4.5])
        XCTAssertEqual(back.landed, ["x": "u1"])
        XCTAssertEqual(back.devices["x"]?.kind, "Mac")
        XCTAssertEqual(back.deviceSettings["x"]?["fontArabicSize"] as? Double, 40)
    }

    /// Every setting named as a device's own is a real one: a typo would sync it.
    func testWhatStaysOnDeviceIsRealSettings() {
        let kept = CloudManifest.preferenceKeys.filter(CloudSyncMerge.staysOnDevice)
        XCTAssertGreaterThan(kept.count, 40)
        XCTAssertTrue(CloudManifest.contentKeys.filter(CloudSyncMerge.staysOnDevice).isEmpty, "content always travels")
        for key in ["fontArabicSize", "notificationsEnabled", "naggingMode", "adhanSoundFajr"] { XCTAssertTrue(kept.contains(key), key) }
        for key in ["quranPageMode", "showTajweedColors", "colorSchemeString", "displayQiraah"] { XCTAssertFalse(CloudSyncMerge.staysOnDevice(key), key) }
    }
}
#endif
