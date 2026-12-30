#if os(iOS) && HAS_ICLOUD_BACKUP
import Foundation
import CloudKit
import Combine
#if canImport(UIKit)
import UIKit
#endif

/// The iCloud half of the backup (Docs/Engineering/iCloud Sync Guide.md, sections 4, 8 and 14): backups in the
/// user's private CloudKit database, one record each, and the one this device uses.
///
/// The rules that matter, from the guide:
/// - **Devices share a backup** (Abu, 2026-12-29: "I want my Mac to be synced with my phone"). Every pass brings
///   iCloud and this device to the same thing (`CloudSyncRound`), so two devices on one backup are in step, and a
///   device alone on its own is backed up by the same pass. Until then a device wrote one backup of its own and
///   stopped when another wrote to it.
/// - **A device never touches a backup it was not told to use.** A family on one Apple ID each has their own.
/// - **Failures are a status line.** No iCloud account, no network, no room: all end up in `status`, shown on the
///   page, never as a modal in the middle of reading.
/// - **Nothing is sent that did not change**, and nothing is brought down that did not either.
/// - **Everything is written down.** `history` keeps the last 30 events on the device, for the History page.
///
@MainActor
final class CloudBackupManager: ObservableObject {
    static let shared = CloudBackupManager()

    // MARK: Constants

    nonisolated static let maxProfiles = 6
    /// The longest profile name; the name field stops typing here.
    nonisolated static let nicknameLimit = 40
    nonisolated static let recordType = "Profile"
    nonisolated static let zoneName = "Profiles"
    /// A device alone on its backup saves on leaving the app when the last save is older than this, and on opening
    /// it when it is older than `staleInterval`. One that shares it passes every time it is opened or left, and every
    /// `openInterval` while it stays open.
    static let backgroundInterval: TimeInterval = 5 * 60
    static let staleInterval: TimeInterval = 6 * 60 * 60
    static let openInterval: TimeInterval = 3 * 60

    /// The columns of the `Profile` record type. Every key here is also in
    /// `Resources/CloudKit/Profile.ckdb`, the schema that has to be deployed to CloudKit's
    /// production environment before a TestFlight or App Store build can save (guide, section 2):
    /// production never creates a type or a field on the fly, so a NEW key needs the .ckdb
    /// updated, imported and deployed (`Scripts/cloudkit_schema.sh`) before it ships, or every
    /// save from a shipped build fails with code 12, "in production schema".
    enum Field {
        static let nickname = "nickname"
        static let deviceKind = "deviceKind"
        static let ownerDeviceID = "ownerDeviceID"
        static let updatedAt = "updatedAt"
        static let schemaVersion = "schemaVersion"
        static let appVersion = "appVersion"
        static let payload = "payload"
        static let payloadBytes = "payloadBytes"
        static let payloadDigest = "payloadDigest"
        static let summary = "summary"
        /// Everything but the payload: what a profile listing fetches.
        static let listed = [nickname, deviceKind, ownerDeviceID, updatedAt, schemaVersion, appVersion, payloadBytes, payloadDigest, summary]
    }

    // MARK: State this device keeps (device-only keys, `cloudBackup.` prefix)

    private enum Key {
        static let enabled = "cloudBackup.enabled"
        static let profileID = "cloudBackup.profileID"
        static let nickname = "cloudBackup.nickname"
        static let deviceID = "cloudBackup.deviceID"
        /// `identifierForVendor` as it was when this phone last looked: never sent anywhere.
        static let hardwareID = "cloudBackup.hardwareID"
        static let lastSavedAt = "cloudBackup.lastSavedAt"
        /// Before 2026-12-29: what this device last saved, on its own. The first pass since knows its backup by it
        /// (`CloudSyncHere.recognizes`).
        static let lastSavedDigest = CloudBackupManager.lastSavedDigestKey
        static let zoneReady = "cloudBackup.zoneReady"
        /// Before 2026-12-29: another device wrote to this device's backup, and this one stopped.
        static let takenOver = "cloudBackup.takenOver"
        static let lastSavedBytes = "cloudBackup.lastSavedBytes"
        static let lastSavedAutomatically = "cloudBackup.lastSavedAutomatically"
        static let history = "cloudBackup.history"
        static let hasUnsent = "cloudBackup.hasUnsent"
        /// Backups the person chose to keep apart from this device's.
        static let keptApart = "cloudBackup.keptApart"
    }

    nonisolated static let lastSavedDigestKey = "cloudBackup.lastSavedDigest"

    /// This install, for the backup's list of devices and its `ownerDeviceID` (whoever wrote it last). Made once; a
    /// reinstall is a new device, and so is one that was erased (`forgetEverything`).
    private(set) var deviceID: String

    @Published private(set) var isEnabled: Bool
    @Published private(set) var profileID: String?
    @Published private(set) var nickname: String
    @Published private(set) var lastSavedAt: Date?
    /// The last upload's compressed size, and whether an automatic pass made it.
    @Published private(set) var lastSavedBytes: Int
    @Published private(set) var lastSavedAutomatically: Bool
    @Published private(set) var status: Status = .idle
    @Published private(set) var isBusy = false
    /// The profiles in the account as last listed (never the payloads).
    @Published private(set) var profiles: [ProfileSummary] = []
    @Published private(set) var accountAvailable: Bool?
    /// What happened, newest first (`Event`), kept on the device.
    @Published private(set) var history: [Event] = []
    /// The devices on this backup, this one included, as it last said.
    @Published private(set) var devices: [String: CloudSnapshot.SyncPart.Device] = [:]
    /// Something from another device is in iCloud, waiting for the reader to finish.
    @Published private(set) var changesAreWaiting = false
    @Published private(set) var keptApart: Set<String> = []

    enum Status: Equatable {
        case idle
        case saving
        case saved
        case noAccount
        case offline
        case quotaExceeded
        case takenOver
        case failed(String)

        /// The line under the switch in Settings.
        var line: String {
            switch self {
            case .idle: return ""
            case .saving: return String(localized: "Syncing...")
            case .saved: return String(localized: "Backed up")
            case .noAccount: return String(localized: "Not backed up: sign in to iCloud in Settings")
            case .offline: return String(localized: "Not backed up yet: no connection")
            case .quotaExceeded: return String(localized: "Not backed up: iCloud storage is full")
            case .takenOver: return String(localized: "Another device took this backup over. Tap Sync Now to share it.")
            case .failed(let message): return String(localized: "Not backed up: \(message)")
            }
        }
    }

    struct ProfileSummary: Identifiable, Equatable {
        let id: String
        let nickname: String
        let deviceKind: String
        let ownerDeviceID: String
        let updatedAt: Date
        let schemaVersion: Int
        let appVersion: String
        let payloadBytes: Int
        let summary: String

        var isNewerThanThisApp: Bool { schemaVersion > CloudSnapshot.currentSchemaVersion }
    }

    /// One line of the History page.
    struct Event: Identifiable, Codable, Equatable {
        enum Kind: String, Codable {
            case backedUp, unchanged, restored, exported, started, switched, renamed, stopped, deleted, failed, takenOver, erased, received
        }

        let at: Date
        let kind: Kind
        /// The line itself: "Backed up automatically, 5.6 KB".
        let line: String
        var id: String { "\(at.timeIntervalSince1970)-\(kind.rawValue)" }

        var systemImage: String {
            switch kind {
            case .backedUp: return "checkmark.icloud.fill"
            case .unchanged: return "icloud"
            case .restored: return "arrow.down.circle.fill"
            case .received: return "arrow.clockwise.icloud.fill"
            case .exported: return "square.and.arrow.up"
            case .started, .switched: return "icloud.and.arrow.up"
            case .renamed: return "pencil"
            case .stopped, .erased: return "icloud.slash"
            case .deleted: return "trash"
            case .failed: return "exclamationmark.icloud"
            case .takenOver: return "arrow.triangle.swap"
            }
        }

        var isProblem: Bool { kind == .failed || kind == .takenOver }
    }

    static let historyLimit = 30

    enum Failure: LocalizedError {
        case noAccount
        case offline
        case quotaExceeded
        case takenOver
        case profileLimit
        case notEnabled
        case notFound
        /// Another device kept saving first.
        case busy
        /// No room left for the copy a device makes of itself before another one's changes come in.
        case noRoom
        /// The build talks to CloudKit's production environment and the `Profile` schema is not
        /// deployed there (a TestFlight or App Store build before the deploy, or a new field
        /// before its deploy). The string is the server's own line, kept for the History page.
        case schemaNotDeployed(String)
        case other(String)

        var errorDescription: String? {
            switch self {
            case .noAccount: return String(localized: "Sign in to iCloud in the Settings app to back up.")
            case .offline: return String(localized: "No connection. Try again when you are online.")
            case .quotaExceeded: return String(localized: "Your iCloud storage is full.")
            case .takenOver: return String(localized: "Another device took this backup over.")
            case .busy: return String(localized: "Another device is saving at the same moment. Try again.")
            case .noRoom: return String(localized: "There is no room left on this device to keep a copy first, so nothing was changed. Free some space and try again.")
            case .profileLimit: return String(localized: "You already have \(CloudBackupManager.maxProfiles) backups. Delete one to add another.")
            case .notEnabled: return String(localized: "iCloud is off on this device.")
            case .notFound: return String(localized: "That backup is no longer in iCloud.")
            case .schemaNotDeployed: return String(localized: "iCloud is not ready for this version of the app yet: its backup format has not been published. Nothing is lost, and everything stays on this device. Try again later.")
            case .other(let message): return message
            }
        }
    }

    // MARK: Setup

    private let defaults = UserDefaults.standard
    /// The registered container, named outright. `CKContainer.default()` derives its identifier
    /// from the bundle id (`iCloud.com.Quran.Elmallah.Islamic-Pillars`), which is not a container
    /// this app owns: the one in the entitlements and in every provisioning profile is
    /// `iCloud.Elmallah.IslamicPillars`. On a real phone the default container failed every call
    /// with "bad container" / "couldn't find container", which read as iCloud Backup not working.
    static let containerIdentifier = "iCloud.Elmallah.IslamicPillars"
    private let container = CKContainer(identifier: CloudBackupManager.containerIdentifier)
    private var database: CKDatabase { container.privateCloudDatabase }
    private var zoneID: CKRecordZone.ID { CKRecordZone.ID(zoneName: Self.zoneName, ownerName: CKCurrentUserDefaultName) }
    private var observers: [NSObjectProtocol] = []
    private let files = CloudSyncFiles.standard
    /// The last pass did not end well, or something was restored since. What is only changed since goes up when the
    /// app is left, so opening the app with nothing new in iCloud costs one small question and no work.
    private var hasUnsent: Bool {
        get { defaults.object(forKey: Key.hasUnsent) as? Bool ?? true }
        set { if newValue != hasUnsent { defaults.set(newValue, forKey: Key.hasUnsent) } }
    }
    private var lastPassAt: Date?
    private var lastUploadAt: Date?
    /// Passes while the app stays open, and the one waiting for the reader to finish.
    private var openLoop: Task<Void, Never>?
    private var quietWait: Task<Void, Never>?

    private init() {
        if let stored = defaults.string(forKey: Key.deviceID) {
            deviceID = stored
        } else {
            let fresh = UUID().uuidString
            defaults.set(fresh, forKey: Key.deviceID)
            deviceID = fresh
        }
        isEnabled = defaults.bool(forKey: Key.enabled)
        profileID = defaults.string(forKey: Key.profileID)
        #if canImport(UIKit)
        if let id = Self.deviceIDAfterTransfer(hardware: UIDevice.current.identifierForVendor?.uuidString, in: defaults) {
            deviceID = id
        }
        #endif
        nickname = defaults.string(forKey: Key.nickname) ?? ""
        let saved = defaults.double(forKey: Key.lastSavedAt)
        lastSavedAt = saved > 0 ? Date(timeIntervalSince1970: saved) : nil
        lastSavedBytes = defaults.integer(forKey: Key.lastSavedBytes)
        lastSavedAutomatically = defaults.bool(forKey: Key.lastSavedAutomatically)
        history = defaults.data(forKey: Key.history).flatMap { try? JSONDecoder().decode([Event].self, from: $0) } ?? []
        devices = files.devices
        keptApart = Set(defaults.stringArray(forKey: Key.keptApart) ?? [])
        if defaults.bool(forKey: Key.takenOver) { status = .takenOver } else if lastSavedAt != nil { status = .saved }
        #if DEBUG
        // "-cloudFakeEnabled": this device already backs up to the first fake profile (in memory
        // only; nothing is written to the defaults, so the next launch is clean).
        if Self.fakeProfileCount != nil, ProcessInfo.processInfo.arguments.contains("-cloudFakeEnabled") {
            isEnabled = true
            profileID = "fake-0"
            nickname = "Abu's iPhone"
            lastSavedAt = Date().addingTimeInterval(-3_600 * 2)
            lastSavedBytes = 5_608
            lastSavedAutomatically = true
            status = .saved
            if history.isEmpty {
                let now = Date()
                history = [
                    Event(at: now.addingTimeInterval(-3_600 * 2), kind: .backedUp, line: "Backed up automatically, 5.6 KB"),
                    Event(at: now.addingTimeInterval(-3_600 * 9), kind: .unchanged, line: "Checked, nothing new since the last backup"),
                    Event(at: now.addingTimeInterval(-86_400), kind: .failed, line: "Backup failed: no connection"),
                    Event(at: now.addingTimeInterval(-86_400 * 3), kind: .backedUp, line: "Backed up with Back Up Now, 5.4 KB"),
                    Event(at: now.addingTimeInterval(-86_400 * 12), kind: .restored, line: "Restored \u{201C}Old iPhone 13\u{201D} with Merge"),
                    Event(at: now.addingTimeInterval(-86_400 * 12 - 60), kind: .started, line: "Started backing up as \u{201C}Abu's iPhone\u{201D}"),
                ]
            }
        }
        #endif
        ObjectPublishCounter.attach(self, label: "CloudBackupManager")

        // (No "something changed" flag from the stores: one was armed only by the activity log and by restores, so
        // bookmarks, notes, the tracker, the journal and every setting never triggered the leaving-foreground
        // backup. A pass compares everything and uploads only what differs. Quality Guide C9.)
        // A full erase (posted on the main thread, delivered inside the post): the defaults domain
        // that held the claim is already gone; memory follows, before the erase's own reload lands.
        observers.append(NotificationCenter.default.addObserver(
            forName: Settings.contentErasedNotification, object: nil, queue: nil
        ) { [weak self] _ in MainActor.assumeIsolated { self?.forgetEverything() } })
    }

    /// A new iPhone set up from an old one gets the old one's defaults, this device's id among them: both phones then
    /// passed for one device. When the phone underneath has changed, this one takes a new id. Everything else it
    /// brought stands: it goes on from what the old phone and iCloud last agreed on, as a second device. Nil when it
    /// has not changed.
    static func deviceIDAfterTransfer(hardware: String?, in defaults: UserDefaults) -> String? {
        guard let hardware else { return nil }   // Not known until the phone's first unlock.
        let known = defaults.string(forKey: Key.hardwareID)
        if known != hardware { defaults.set(hardware, forKey: Key.hardwareID) }
        guard let known, known != hardware, defaults.string(forKey: Key.deviceID) != nil else { return nil }
        let fresh = UUID().uuidString
        defaults.set(fresh, forKey: Key.deviceID)
        return fresh
    }

    /// Erase Everything: this device forgets its claim and starts over with a new id, exactly as a
    /// reinstall would. The profile stays in iCloud (deleting it is the page's Delete, on purpose).
    private func forgetEverything() {
        let wasEnabled = isEnabled
        let name = nickname
        isEnabled = false
        profileID = nil
        nickname = ""
        lastSavedAt = nil
        lastSavedBytes = 0
        lastSavedAutomatically = false
        status = .idle
        profiles = []
        history = []
        devices = [:]
        keptApart = []
        changesAreWaiting = false
        files.eraseEverything()
        deviceID = UUID().uuidString
        defaults.set(deviceID, forKey: Key.deviceID)
        if wasEnabled {
            record(.erased, String(localized: "Erased everything on this \(CloudDevice.kind); it no longer syncs with \u{201C}\(name)\u{201D}. The backup stays in iCloud."))
        }
    }

    // MARK: History

    /// Writes one line of the History page and keeps the last `historyLimit`.
    private func record(_ kind: Event.Kind, _ line: String) {
        history.insert(Event(at: Date(), kind: kind, line: line), at: 0)
        if history.count > Self.historyLimit { history.removeLast(history.count - Self.historyLimit) }
        if let data = try? JSONEncoder().encode(history) { defaults.set(data, forKey: Key.history) }
    }

    /// The History page's newest line, for the row that opens it.
    var latestEventLine: String? { history.first?.line }

    /// Whether the account can hold a backup right now. Cached on the object for the screens.
    @discardableResult
    func refreshAccountStatus() async -> Bool {
        #if DEBUG
        if Self.fakeProfileCount != nil || CloudFolderStore.root != nil {
            accountAvailable = true
            return true
        }
        #endif
        let available: Bool
        do {
            available = try await container.accountStatus() == .available
        } catch {
            available = false
        }
        accountAvailable = available
        if !available, isEnabled { status = .noAccount }
        return available
    }

    #if DEBUG
    /// "-cloudFakeAccount <n>": the simulator has no iCloud account, so the signed-in screens (the
    /// naming card, the profile picker, the Settings page's list) could never be seen headlessly.
    /// Pretends the account is there and lists n synthetic profiles (the first is "this device's"
    /// when "-cloudFakeEnabled" is also passed). A real save still goes to CloudKit and fails with
    /// the not-signed-in status line, which is itself worth a look.
    static let fakeProfileCount: Int? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-cloudFakeAccount"), arguments.indices.contains(index + 1) else { return nil }
        return Int(arguments[index + 1])
    }()

    private func fakeProfiles(_ count: Int) -> [ProfileSummary] {
        let seeds: [(String, String, Int, String)] = [
            ("Abu's iPhone", "iPhone", 3_600 * 2, "212 bookmarks, 431 prayer days, 14 journal entries, 9,120 dhikr"),
            ("Mama's iPad", "iPad", 86_400 * 3, "38 bookmarks, 802 prayer days"),
            ("Yusuf", "iPhone", 86_400 * 12, "5 bookmarks, 61 prayer days, 2 journal entries"),
            ("Old iPhone 13", "iPhone", 86_400 * 200, "97 bookmarks, 1,850 prayer days, 6,236 khatm ayahs"),
            ("Study iPad", "iPad", 86_400 * 40, "Settings only"),
            ("Mac", "Mac", 86_400 * 9, "12 bookmarks"),
        ]
        return seeds.prefix(max(0, min(count, seeds.count))).enumerated().map { index, seed in
            ProfileSummary(id: "fake-\(index)", nickname: seed.0, deviceKind: seed.1,
                           ownerDeviceID: index == 0 && ProcessInfo.processInfo.arguments.contains("-cloudFakeEnabled") ? deviceID : "other-\(index)",
                           updatedAt: Date().addingTimeInterval(-Double(seed.2)),
                           schemaVersion: index == 3 ? CloudSnapshot.currentSchemaVersion + 1 : CloudSnapshot.currentSchemaVersion,
                           appVersion: "4.6.5", payloadBytes: 5_608 + index * 40_000, summary: seed.3)
        }
    }
    #endif

    // MARK: Turning on: a new profile, or an existing one

    /// Starts a new backup with this device's content, and uses it.
    func createProfile(nickname rawNickname: String) async throws {
        guard await refreshAccountStatus() else { throw Failure.noAccount }
        let existing = try await listProfiles()
        guard existing.count < Self.maxProfiles else { throw Failure.profileLimit }
        let name = Self.cleanNickname(rawNickname)
        setClaim(profileID: UUID().uuidString, nickname: name)
        do {
            try await pass(.asked)
        } catch {
            clearClaim()
            throw error
        }
        record(.started, String(localized: "Started backing up as \u{201C}\(name)\u{201D}"))
        followWhileOpen()
    }

    /// Uses a backup another device made: the two share it from now on. Everything on this device joins what it
    /// holds, and nothing is deleted on either (`CloudSyncMerge.Joining`). This device's old backup, if it had one,
    /// stays in iCloud until someone deletes it.
    func join(_ profile: ProfileSummary, isNew: Bool = false) async throws {
        guard !profile.isNewerThanThisApp else { throw CloudSnapshot.Failure.newerSchema(profile.schemaVersion) }
        while isBusy { try await Task.sleep(nanoseconds: 100_000_000) }
        let before = (isEnabled: isEnabled, id: profileID, name: nickname, agreed: defaults.string(forKey: CloudSyncFiles.Key.agreed))
        setClaim(profileID: profile.id, nickname: profile.nickname)
        do {
            try await pass(.asked, joining: isNew ? .isNew : .inUse)
        } catch {
            // Nothing was joined yet: back to the backup it had, or to none. Once it has been, only the upload is
            // missing, and the next pass sends it.
            if files.agreedTag(for: profile.id) == nil {
                if before.isEnabled, let id = before.id {
                    setClaim(profileID: id, nickname: before.name)
                    if let agreed = before.agreed { defaults.set(agreed, forKey: CloudSyncFiles.Key.agreed) }
                } else {
                    clearClaim()
                }
                throw error
            }
        }
        record(.switched, String(localized: "Started sharing \u{201C}\(nickname)\u{201D}"))
        followWhileOpen()
    }

    /// Another device's backup this one could share: the newest that is neither its own, nor left behind by a device
    /// already on it, nor one the person chose to keep apart. An iPhone's first.
    var offeredProfile: ProfileSummary? {
        guard !isEnabled || devices.count <= 1 else { return nil }
        let others = profiles.filter {
            !isOwn($0) && !keptApart.contains($0.id) && !$0.isNewerThanThisApp && $0.ownerDeviceID != deviceID && devices[$0.ownerDeviceID] == nil
        }
        return others.first { $0.deviceKind == "iPhone" } ?? others.first
    }

    func keepApart(_ profile: ProfileSummary) {
        keptApart.insert(profile.id)
        defaults.set(keptApart.sorted(), forKey: Key.keptApart)
    }

    /// The kinds of the other devices on this backup, each once, for a sentence: ["iPhone"], ["iPhone", "iPad"].
    var otherDeviceKinds: [String] {
        let others = devices.filter { $0.key != deviceID }.values.map(\.kind).filter { !$0.isEmpty }
        return ["iPhone", "iPad", "Mac"].filter(others.contains)
    }

    var isShared: Bool { devices.keys.contains { $0 != deviceID } }

    /// One or two words, for the tile on the Settings tab.
    var shortLine: String {
        guard isEnabled else { return String(localized: "Off") }
        switch status {
        case .idle, .saving, .saved: return isShared ? String(localized: "In sync") : String(localized: "On")
        default: return isShared ? String(localized: "Not in sync") : String(localized: "Not backed up")
        }
    }

    /// The backup behind a profile, downloaded and decoded but not applied: the restore sheet shows
    /// it against this device first (`ContentInventory`), then asks how.
    func download(_ profile: ProfileSummary) async throws -> CloudSnapshot {
        guard !profile.isNewerThanThisApp else { throw CloudSnapshot.Failure.newerSchema(profile.schemaVersion) }
        #if DEBUG
        if Self.fakeProfileCount != nil { return fakeSnapshot(for: profile) }
        #endif
        return try await downloadSnapshot(profileID: profile.id)
    }

    #if DEBUG
    /// A fake profile's "download": this device's own snapshot with the first profile's summary
    /// numbers planted in it (212 bookmarks, 14 journal entries, 9,120 dhikr), so the restore
    /// preview has two different columns to show. Never applied by the fake flows' screenshots.
    private func fakeSnapshot(for profile: ProfileSummary) -> CloudSnapshot {
        var snapshot = CloudSnapshot.capture(deviceID: profile.ownerDeviceID)
        snapshot.createdAt = profile.updatedAt
        snapshot.deviceKind = profile.deviceKind
        let bookmarks = (0..<212).map { ["surah": 2 + $0 % 100, "ayah": 1 + $0 % 40, "createdAt": 1_700_000_000 + $0] as [String: Any] }
        snapshot.defaults["bookmarkedAyahsData"] = CloudJSON.data(bookmarks)
        snapshot.defaults["tasbihLifetimeCount"] = 9_120
        let journal = (0..<14).map { ["id": "fake-\($0)", "title": "Entry \($0)", "updatedAt": 1_700_000_000 + $0] as [String: Any] }
        snapshot.files["journal.json"] = CloudJSON.data(journal)
        return snapshot
    }
    #endif

    /// Brings a backup's things onto this device, which goes on using its own.
    func restore(_ snapshot: CloudSnapshot, from profile: ProfileSummary, mode: CloudSnapshot.RestoreMode) {
        snapshot.apply(mode)
        hasUnsent = true
        let how = mode == .replace ? String(localized: "Replace") : String(localized: "backup.merge", defaultValue: "Merge")
        record(.restored, String(localized: "Restored \u{201C}\(profile.nickname)\u{201D} with \(how)"))
    }

    /// Restores a backup file (`importFile`) onto this device. Never claims anything: a file has no
    /// profile behind it.
    func restore(file snapshot: CloudSnapshot, named name: String, mode: CloudSnapshot.RestoreMode) {
        snapshot.apply(mode)
        hasUnsent = true
        record(.restored, String(localized: "Restored the file \u{201C}\(name)\u{201D} with \(mode == .replace ? String(localized: "Replace") : String(localized: "backup.merge", defaultValue: "Merge"))"))
    }

    /// This device stops using iCloud. The backup stays there, and the devices that share it go on.
    func disable() {
        let name = nickname
        clearClaim()
        status = .idle
        record(.stopped, String(localized: "Stopped syncing \u{201C}\(name)\u{201D} on this \(CloudDevice.kind)"))
    }

    /// This device as it was before other devices' changes came in, newest first.
    func earlierCopies() -> [CloudSyncFiles.Copy] { files.copies() }
    func remove(_ copy: CloudSyncFiles.Copy) { files.remove(copy) }

    func rename(_ rawNickname: String) async throws {
        let name = Self.cleanNickname(rawNickname)
        let previous = nickname
        nickname = name
        defaults.set(name, forKey: Key.nickname)
        guard let profileID else { return }
        let record: CKRecord
        do {
            // A pass in flight carries the old name and would write it back over this one.
            while isBusy { try await Task.sleep(nanoseconds: 100_000_000) }
            isBusy = true
            defer { isBusy = false }
            #if DEBUG
            if CloudFolderStore.root != nil { return try CloudFolderStore(profileID: profileID, nickname: name).rename() }
            #endif
            record = try await fetchRecord(profileID: profileID, keys: Field.listed)
            record[Field.nickname] = name as NSString
            _ = try await modify(record, policy: .changedKeys)
        } catch {
            // Not renamed in iCloud: the old name stays here too, or a second try found the name
            // "unchanged" and closed (2026-12-26).
            if nickname == name {
                nickname = previous
                defaults.set(previous, forKey: Key.nickname)
            }
            throw error
        }
        if let index = profiles.firstIndex(where: { $0.id == profileID }) {
            profiles[index] = summary(of: record) ?? profiles[index]
        }
        self.record(.renamed, String(localized: "Renamed \u{201C}\(previous)\u{201D} to \u{201C}\(name)\u{201D}"))
    }

    /// Deletes a profile from iCloud, for good. Deleting this device's own profile also turns the
    /// backup off here.
    func delete(_ profile: ProfileSummary) async throws {
        // This device's own profile: a save in flight ends first, and none starts until the profile is
        // gone and the claim with it (2026-12-25). Leaving the app while the delete was on its way ran
        // the automatic save, which found no record under this id and made it again ("deleted from
        // another device, or never made it"): the profile came back in iCloud with nobody backing up to it.
        let holdsSaves = profile.id == profileID
        if holdsSaves {
            while isBusy { try await Task.sleep(nanoseconds: 100_000_000) }
            isBusy = true
        }
        defer { if holdsSaves { isBusy = false } }
        do {
            #if DEBUG
            if CloudFolderStore.root != nil { CloudFolderStore(profileID: profile.id, nickname: "").delete() } else {
                _ = try await database.deleteRecord(withID: CKRecord.ID(recordName: profile.id, zoneID: zoneID))
            }
            #else
            _ = try await database.deleteRecord(withID: CKRecord.ID(recordName: profile.id, zoneID: zoneID))
            #endif
        } catch {
            throw Self.failure(from: error)
        }
        profiles.removeAll { $0.id == profile.id }
        let own = profile.id == profileID
        if own {
            clearClaim()
            status = .idle
        }
        record(.deleted, own ? String(localized: "Deleted \u{201C}\(profile.nickname)\u{201D} from iCloud; this \(CloudDevice.kind) stopped syncing") : String(localized: "Deleted \u{201C}\(profile.nickname)\u{201D} from iCloud"))
    }

    // MARK: The backup file

    /// This device's snapshot as a file in the temporary directory, for the share sheet.
    func exportFile() throws -> URL {
        let snapshot = CloudSnapshot.capture(deviceID: deviceID)
        let data = try snapshot.encoded()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(CloudSnapshot.fileName(), isDirectory: false)
        try data.write(to: url, options: .atomic)
        record(.exported, String(localized: "Exported a backup file, \(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file))"))
        return url
    }

    /// A picked file that was not a backup: one history line, so "I tried to restore and nothing
    /// happened" has an answer.
    func noteRefusedFile(_ name: String, reason: String) {
        record(.failed, String(localized: "Could not restore \u{201C}\(name)\u{201D}: \(reason)"))
    }

    /// Reads a backup file the user picked. Security-scoped: the Files picker hands out URLs the
    /// app may read only between these two calls.
    nonisolated static func importFile(_ url: URL) throws -> (snapshot: CloudSnapshot, bytes: Int) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        // A backup is kilobytes. A large file picked by mistake (a video) is refused before it is read
        // whole into memory, where it could pass the app's memory limit and end it.
        if let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, size > 100_000_000 {
            throw CloudSnapshot.Failure.unreadable
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw Failure.other(String(localized: "The file could not be opened."))
        }
        return (try CloudSnapshot.decode(data), data.count)
    }

    // MARK: Saving

    /// Sync Now, on the page.
    func syncNow() async throws {
        if status == .takenOver, let profileID {
            // Asked for: this device joins the backup again, as any other would.
            defaults.set(false, forKey: Key.takenOver)
            files.forgetBase()
            setClaim(profileID: profileID, nickname: nickname)
        }
        try await pass(.asked)
    }

    #if DEBUG
    /// True while a stress walk (StressWalker.swift) is scrambling settings at random: no automatic
    /// save may carry that state to iCloud. Back Up Now is untouched (the walk never presses it).
    nonisolated(unsafe) static var automaticSavesSuspended = false
    #endif

    /// The app was opened, left, or hidden behind another on the Mac (`AppLifecycle`). Silent.
    func appMoved(_ move: Move) {
        switch move {
        case .opened:
            followWhileOpen()
        case .left:
            openLoop?.cancel()
            quietWait?.cancel()
            (openLoop, quietWait) = (nil, nil)
            automaticPass(.leaving)
        }
    }

    enum Move { case opened, left }

    private func automaticPass(_ why: Why) {
        #if DEBUG
        if Self.automaticSavesSuspended { return }
        #endif
        guard isEnabled, profileID != nil, !isBusy else { return }
        let age = lastSavedAt.map { Date().timeIntervalSince($0) } ?? .greatestFiniteMagnitude
        let sincePass = lastPassAt.map { Date().timeIntervalSince($0) } ?? .greatestFiniteMagnitude
        switch why {
        case .asked: return
        case .leaving: guard isShared || age > Self.backgroundInterval || hasUnsent else { return }
        case .opening: guard isShared ? sincePass > 20 : age > Self.staleInterval else { return }
        case .open: guard isShared else { return }
        }
        // Leaving the foreground: without a background task the upload was suspended mid-flight with `isBusy`
        // still set, and the next foreground's passes and Back Up Now returned silently (Quality Guide C11).
        let finish = BackgroundTaskEnd()
        if why == .leaving {
            finish.id = UIApplication.shared.beginBackgroundTask(withName: "iCloud sync") { finish.end() }
        }
        Task {
            try? await pass(why)
            finish.end()
        }
    }

    /// A look when the app opens, once its first screen is up and still, and one every few minutes after.
    private func followWhileOpen() {
        openLoop?.cancel()
        guard isEnabled else { return }
        openLoop = Task { [weak self] in
            await AppReveal.waitUntilRevealed()
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            self?.automaticPass(.opening)
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(Self.openInterval * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.automaticPass(.open)
            }
        }
    }

    /// Changes are in iCloud and the reader is in the middle of something: they come in once the surah, the sheet or
    /// the recitation is over, or when the app is left.
    private func waitForQuiet() {
        guard quietWait == nil else { return }
        quietWait = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard !Task.isCancelled, let self else { return }
                if CloudSyncHere.nobodyIsBusy {
                    self.quietWait = nil
                    try? await self.pass(.open)
                    return
                }
            }
        }
    }

    #if canImport(UIKit)
    /// Ends a background task exactly once, from the expiration handler or the save's end.
    private final class BackgroundTaskEnd {
        var id: UIBackgroundTaskIdentifier = .invalid
        @MainActor func end() {
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
    }
    #endif

    private enum Why {
        /// Sync Now, turning it on, joining.
        case asked
        case leaving, opening
        /// Every few minutes while the app stays open.
        case open
    }

    /// One pass (`CloudSyncRound`), and what the page says about it.
    private func pass(_ why: Why, joining: CloudSyncMerge.Joining = .inUse) async throws {
        if isBusy {
            // An automatic pass yields; one that was asked for waits for the one in flight and then runs. Returning
            // silently let a restore log "switched" while the old save was still writing (Quality Guide C10).
            guard why == .asked else { return }
            while isBusy { try await Task.sleep(nanoseconds: 100_000_000) }
        }
        guard isEnabled, let profileID else { throw Failure.notEnabled }
        isBusy = true
        status = .saving
        defer { isBusy = false }
        lastPassAt = Date()

        do {
            guard await refreshAccountStatus() else { throw Failure.noAccount }
            let store = try await store(for: profileID)
            if defaults.bool(forKey: Key.takenOver) {
                // Stopped by an older version, when another device wrote to this backup. If that device meant to
                // share it, this one is on its list; if it was a new phone taking over, this one is asked first.
                guard try await store.fetch()?.snapshot.sync?.devices[deviceID] != nil else { throw Failure.takenOver }
                defaults.set(false, forKey: Key.takenOver)
            }
            if why == .opening, !hasUnsent, !changesAreWaiting, let agreed = files.agreedTag(for: profileID),
               try await store.currentTag() == agreed {
                finished()
                return
            }
            let here = CloudSyncHere(deviceID: deviceID, profileID: profileID, files: files, isNew: joining == .isNew,
                                     mayAlwaysChange: why == .asked || why == .leaving)
            let isSoon = lastUploadAt.map { Date().timeIntervalSince($0) < Self.backgroundInterval } ?? false
            let result = try await CloudSyncRound.run(device: here, store: store, joining: joining,
                                                      holdsLogs: why == .open || (why == .leaving && isSoon))
            defaults.removeObject(forKey: Key.lastSavedDigest)
            devices = files.devices
            if result == .waiting {
                changesAreWaiting = true
                status = .saved
                waitForQuiet()
                return
            }
            finished()
            describe(result, why: why, bytes: store.uploadedBytes)
        } catch {
            hasUnsent = true
            let failure = Self.failure(from: error)
            status = Self.status(for: failure)
            if case .takenOver = failure { throw failure }
            let line = String(localized: "Sync failed: \(Self.shortReason(failure))")
            // The same trouble on every pass is one line.
            if history.first?.line != line { record(.failed, line) }
            throw failure
        }
    }

    private func finished() {
        let now = Date()
        lastSavedAt = now
        defaults.set(now.timeIntervalSince1970, forKey: Key.lastSavedAt)
        (hasUnsent, changesAreWaiting) = (false, false)
        status = .saved
    }

    private func describe(_ result: CloudSyncRound.Result, why: Why, bytes: Int?) {
        guard case .synced(let changedHere, let uploaded) = result else {
            if why == .asked { record(.unchanged, String(localized: "Checked, nothing new")) }
            return
        }
        if changedHere {
            let others = otherDeviceKinds
            record(.received, others.count == 1 ? String(localized: "Took in changes from your \(others[0])") : String(localized: "Took in changes from your other devices"))
        }
        guard uploaded, let bytes else { return }
        lastUploadAt = Date()
        lastSavedBytes = bytes
        lastSavedAutomatically = why != .asked
        defaults.set(bytes, forKey: Key.lastSavedBytes)
        defaults.set(lastSavedAutomatically, forKey: Key.lastSavedAutomatically)
        let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
        record(.backedUp, why == .asked ? String(localized: "Saved to iCloud with Sync Now, \(size)") : String(localized: "Saved to iCloud, \(size)"))
    }

    // MARK: The store a pass works on

    private func store(for profileID: String) async throws -> CloudBackupStore {
        #if DEBUG
        if CloudFolderStore.root != nil { return CloudFolderStore(profileID: profileID, nickname: nickname) }
        #endif
        try await ensureZone()
        return RecordStore(manager: self, profileID: profileID)
    }

    /// The backup's record in CloudKit.
    private final class RecordStore: CloudBackupStore {
        private let manager: CloudBackupManager
        private let profileID: String
        /// Everything but the payload, as last read: its change tag is what a save goes against.
        private var head: CKRecord?
        private(set) var uploadedBytes: Int?

        init(manager: CloudBackupManager, profileID: String) {
            self.manager = manager
            self.profileID = profileID
        }

        func currentTag() async throws -> String? {
            do {
                head = try await manager.fetchRecord(profileID: profileID, keys: Field.listed)
            } catch Failure.notFound {
                head = nil
            }
            if let head { manager.took(head) }
            return head?.recordChangeTag
        }

        func fetch() async throws -> (snapshot: CloudSnapshot, tag: String)? {
            let record: CKRecord
            do { record = try await manager.fetchRecord(profileID: profileID, keys: nil) } catch Failure.notFound { return nil }
            guard let tag = record.recordChangeTag, let url = (record[Field.payload] as? CKAsset)?.fileURL else { throw Failure.notFound }
            head = record
            let snapshot = try await Task.detached(priority: .userInitiated) { try CloudSnapshot.decode(Data(contentsOf: url)) }.value
            return (snapshot, tag)
        }

        func save(_ snapshot: CloudSnapshot, replacing tag: String?) async throws -> String {
            let record: CKRecord
            if let tag {
                guard let head, head.recordChangeTag == tag else { throw CloudSyncConflict() }
                record = head
            } else {
                record = CKRecord(recordType: CloudBackupManager.recordType, recordID: CKRecord.ID(recordName: profileID, zoneID: manager.zoneID))
            }
            let (payload, digest) = try await Task.detached(priority: .userInitiated) { (try snapshot.encoded(), snapshot.contentDigest) }.value
            let file = try manager.fill(record, nickname: manager.nickname, snapshot: snapshot, payload: payload, digest: digest)
            // The payload's temp copy goes once the upload is done, landed or not.
            defer { try? FileManager.default.removeItem(at: file) }
            do {
                let result = try await manager.database.modifyRecords(saving: [record], deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: true)
                guard let saved = try result.saveResults[record.recordID]?.get(), let tag = saved.recordChangeTag else {
                    throw Failure.other(String(localized: "iCloud returned no record."))
                }
                uploadedBytes = payload.count
                manager.took(saved)
                return tag
            } catch let error as CKError where [.serverRecordChanged, .unknownItem].contains(CloudBackupManager.recordError(in: error).code) {
                // Another device saved first, or deleted it.
                throw CloudSyncConflict()
            } catch {
                throw CloudBackupManager.failure(from: error)
            }
        }
    }

    /// The error about the record itself, which a save in one piece wraps in a partial failure.
    private static func recordError(in error: CKError) -> CKError {
        error.partialErrorsByItemID?.values.lazy.compactMap { $0 as? CKError }.first { $0.code != .batchRequestFailed } ?? error
    }

    /// What the record says of itself: its name, which another device may have changed, and its line in the list.
    private func took(_ record: CKRecord) {
        guard let summary = summary(of: record) else { return }
        if record.recordID.recordName == profileID, let name = record[Field.nickname] as? String, name != nickname {
            nickname = name
            defaults.set(name, forKey: Key.nickname)
        }
        if let index = profiles.firstIndex(where: { $0.id == summary.id }) { profiles[index] = summary } else { profiles.append(summary) }
    }

    /// A failure as a few words for a history line ("no connection", "iCloud storage is full").
    private static func shortReason(_ failure: Failure) -> String {
        switch failure {
        case .noAccount: return String(localized: "not signed in to iCloud")
        case .offline: return String(localized: "no connection")
        case .quotaExceeded: return String(localized: "iCloud storage is full")
        case .takenOver: return String(localized: "another device took the backup over")
        case .busy: return String(localized: "another device was saving at the same moment")
        case .noRoom: return String(localized: "no room left on this device")
        case .profileLimit: return String(localized: "too many backups")
        case .notEnabled: return String(localized: "iCloud is off")
        case .notFound: return String(localized: "the backup is no longer in iCloud")
        case .schemaNotDeployed(let serverLine): return String(localized: "iCloud is not ready for this version yet, its backup format is not published (\(serverLine))")
        case .other(let message): return message
        }
    }

    // MARK: Listing and fetching

    /// Every profile in the account, newest first, without payloads. Also refreshes `profiles`.
    @discardableResult
    func listProfiles() async throws -> [ProfileSummary] {
        guard await refreshAccountStatus() else { throw Failure.noAccount }
        #if DEBUG
        if let count = Self.fakeProfileCount {
            profiles = fakeProfiles(count)
            return profiles
        }
        if CloudFolderStore.root != nil {
            profiles = CloudFolderStore.profiles()
            return profiles
        }
        #endif
        try await ensureZone()
        var found: [ProfileSummary] = []
        var token: CKServerChangeToken?
        do {
            repeat {
                let page = try await database.recordZoneChanges(inZoneWith: zoneID, since: token, desiredKeys: Field.listed)
                for (_, result) in page.modificationResultsByID {
                    if case .success(let modification) = result, let summary = summary(of: modification.record) {
                        found.append(summary)
                    }
                }
                token = page.changeToken
                if !page.moreComing { break }
            } while true
        } catch {
            throw Self.failure(from: error)
        }
        found.sort { $0.updatedAt > $1.updatedAt }
        profiles = found
        return found
    }

    private func downloadSnapshot(profileID: String) async throws -> CloudSnapshot {
        #if DEBUG
        if CloudFolderStore.root != nil {
            guard let found = try await CloudFolderStore(profileID: profileID, nickname: "").fetch() else { throw Failure.notFound }
            return found.snapshot
        }
        #endif
        let record = try await fetchRecord(profileID: profileID, keys: nil)
        guard let asset = record[Field.payload] as? CKAsset, let url = asset.fileURL,
              let data = try? Data(contentsOf: url) else { throw Failure.notFound }
        return try CloudSnapshot.decode(data)
    }

    private func fetchRecord(profileID: String, keys: [CKRecord.FieldKey]?) async throws -> CKRecord {
        let recordID = CKRecord.ID(recordName: profileID, zoneID: zoneID)
        do {
            if let keys {
                let results = try await database.records(for: [recordID], desiredKeys: keys)
                guard let result = results[recordID] else { throw Failure.notFound }
                return try result.get()
            }
            return try await database.record(for: recordID)
        } catch let error as CKError where error.code == .unknownItem {
            throw Failure.notFound
        } catch {
            throw Self.failure(from: error)
        }
    }

    private func modify(_ record: CKRecord, policy: CKModifyRecordsOperation.RecordSavePolicy) async throws -> CKRecord {
        do {
            let result = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: policy, atomically: true)
            guard let saved = result.saveResults[record.recordID] else { throw Failure.other(String(localized: "iCloud returned no record.")) }
            return try saved.get()
        } catch {
            throw Self.failure(from: error)
        }
    }

    /// The custom zone, made once per account. Remembered locally; an account switch (the zone
    /// gone) surfaces as `.zoneNotFound` on the next call and the flag is cleared.
    private func ensureZone() async throws {
        if defaults.bool(forKey: Key.zoneReady) { return }
        do {
            _ = try await database.save(CKRecordZone(zoneID: zoneID))
            defaults.set(true, forKey: Key.zoneReady)
        } catch {
            throw Self.failure(from: error)
        }
    }

    // MARK: Pieces

    /// Returns the payload's temp file, which the caller removes once the upload is done.
    private func fill(_ record: CKRecord, nickname: String, snapshot: CloudSnapshot, payload: Data, digest: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("profile-\(UUID().uuidString).aib")
        try payload.write(to: url, options: .atomic)
        record[Field.nickname] = nickname as NSString
        record[Field.deviceKind] = snapshot.deviceKind as NSString
        record[Field.ownerDeviceID] = deviceID as NSString
        record[Field.updatedAt] = snapshot.createdAt as NSDate
        record[Field.schemaVersion] = NSNumber(value: snapshot.schemaVersion)
        record[Field.appVersion] = snapshot.appVersion as NSString
        record[Field.payload] = CKAsset(fileURL: url)
        record[Field.payloadBytes] = NSNumber(value: payload.count)
        record[Field.payloadDigest] = digest as NSString
        // English on the record: other devices (and older versions) show it as stored.
        record[Field.summary] = snapshot.storedSummaryLine as NSString
        return url
    }

    private func summary(of record: CKRecord) -> ProfileSummary? {
        guard record.recordType == Self.recordType else { return nil }
        return ProfileSummary(
            id: record.recordID.recordName,
            nickname: record[Field.nickname] as? String ?? String(localized: "Profile"),
            deviceKind: record[Field.deviceKind] as? String ?? "",
            ownerDeviceID: record[Field.ownerDeviceID] as? String ?? "",
            updatedAt: record[Field.updatedAt] as? Date ?? record.modificationDate ?? Date(timeIntervalSince1970: 0),
            schemaVersion: (record[Field.schemaVersion] as? NSNumber)?.intValue ?? 1,
            appVersion: record[Field.appVersion] as? String ?? "",
            payloadBytes: (record[Field.payloadBytes] as? NSNumber)?.intValue ?? 0,
            summary: record[Field.summary] as? String ?? ""
        )
    }

    private func setClaim(profileID id: String, nickname name: String) {
        isEnabled = true
        profileID = id
        nickname = name
        defaults.set(true, forKey: Key.enabled)
        defaults.set(id, forKey: Key.profileID)
        defaults.set(name, forKey: Key.nickname)
        defaults.set(false, forKey: Key.takenOver)
        defaults.removeObject(forKey: CloudSyncFiles.Key.agreed)
        devices = [:]
        hasUnsent = true
    }

    private func clearClaim() {
        isEnabled = false
        profileID = nil
        lastSavedAt = nil
        lastSavedBytes = 0
        lastSavedAutomatically = false
        for key in [Key.enabled, Key.profileID, Key.lastSavedAt, Key.lastSavedDigest, Key.takenOver, Key.lastSavedBytes,
                    Key.lastSavedAutomatically] {
            defaults.removeObject(forKey: key)
        }
        files.forgetBase()
        devices = [:]
        changesAreWaiting = false
        openLoop?.cancel()
        quietWait?.cancel()
        (openLoop, quietWait) = (nil, nil)
    }

    static func cleanNickname(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? CloudDevice.suggestedNickname : trimmed
        return String(name.prefix(nicknameLimit))
    }

    /// The backup this device uses.
    func isOwn(_ profile: ProfileSummary) -> Bool { profile.id == profileID }

    private static func failure(from error: Error) -> Failure {
        if let failure = error as? Failure { return failure }
        if error is CloudSyncConflict { return .busy }
        if error is CloudSyncNoCopy { return .noRoom }
        if let failure = error as? CloudSnapshot.Failure { return .other(failure.localizedDescription) }
        guard let ck = error as? CKError else { return .other(error.localizedDescription) }
        if let serverLine = undeployedSchemaLine(in: ck) { return .schemaNotDeployed(serverLine) }
        switch ck.code {
        case .notAuthenticated, .accountTemporarilyUnavailable: return .noAccount
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy: return .offline
        case .quotaExceeded: return .quotaExceeded
        case .unknownItem: return .notFound
        case .badContainer, .missingEntitlement:
            return .other(String(localized: "This copy of the app cannot reach its iCloud container (\(containerIdentifier)). Update the app and try again."))
        case .zoneNotFound, .userDeletedZone:
            UserDefaults.standard.set(false, forKey: Key.zoneReady)
            return .offline
        default: return .other(ck.localizedDescription)
        }
    }

    /// A TestFlight or App Store build talks to CloudKit's production environment, which never
    /// creates a record type or a field on the fly: they exist there only once the development
    /// schema is deployed (`Resources/CloudKit/Profile.ckdb`, `Scripts/cloudkit_schema.sh`, guide
    /// section 2). Until then every save fails with code 12 (invalid arguments) and a server line
    /// ending "in production schema", also seen inside the items of a partial failure. Matched on
    /// the line rather than the code, which is shared with other argument errors. Returns the
    /// server's sentence without the record id in front of it.
    private static func undeployedSchemaLine(in error: CKError) -> String? {
        var candidates = [error]
        if let partial = error.partialErrorsByItemID {
            candidates += partial.values.compactMap { $0 as? CKError }
        }
        for candidate in candidates {
            let server = candidate.errorUserInfo["ServerErrorDescription"] as? String
            let lines = [server, candidate.localizedDescription].compactMap { $0 }
            guard let line = lines.first(where: { $0.localizedCaseInsensitiveContains("in production schema") }) else { continue }
            // "Error saving record <CKRecordID: ...> to server: Cannot create new type Profile in
            // production schema": keep the sentence, drop the record id.
            if let range = line.range(of: "to server: ") { return String(line[range.upperBound...]) }
            return line
        }
        return nil
    }

    private static func status(for failure: Failure) -> Status {
        switch failure {
        case .noAccount: return .noAccount
        case .offline: return .offline
        case .quotaExceeded: return .quotaExceeded
        case .takenOver: return .takenOver
        case .profileLimit, .notEnabled, .notFound, .busy, .noRoom, .schemaNotDeployed, .other: return .failed(failure.localizedDescription)
        }
    }
}
#endif
