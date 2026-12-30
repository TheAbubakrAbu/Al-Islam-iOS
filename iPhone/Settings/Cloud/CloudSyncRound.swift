// iCloud Backup is Al-Islam's alone: this file compiles only where `HAS_ICLOUD_BACKUP` is defined
// (Al-Islam's project settings). The companion apps never receive it (sync-manifests).
#if HAS_ICLOUD_BACKUP
import Foundation

/// What a round needs of the shared backup: CloudKit in the app (`CloudBackupManager`), a folder on the Mac for two
/// simulators, a variable in the unit tests. `tag` names one saved state; saving over a tag that is no longer the
/// current one is refused, which is what keeps two devices from writing over each other.
@MainActor
protocol CloudSyncStore {
    /// The current state's tag, without its contents; nil when there is no backup.
    func currentTag() async throws -> String?
    func fetch() async throws -> (snapshot: CloudSnapshot, tag: String)?
    /// Returns the new state's tag. `replacing` nil makes the backup. Throws `CloudSyncConflict` when another device
    /// has saved since.
    func save(_ snapshot: CloudSnapshot, replacing tag: String?) async throws -> String
}

struct CloudSyncConflict: Error {}

/// This device could not put a copy of itself by (no room left), so nothing on it was changed.
struct CloudSyncNoCopy: Error {}

/// The state a device and iCloud last agreed on, and which saved state it is.
struct CloudSyncBase {
    var tag: String
    var snapshot: CloudSnapshot
}

/// What a round needs of the device it runs on.
@MainActor
protocol CloudSyncDevice: AnyObject {
    func capture() -> CloudSnapshot

    /// What this device and the backup last agreed on; nil when there is none, or none it can trust.
    func base() async -> CloudSyncBase?
    /// Puts a base by, without counting on it yet: that is `agree`, or `write`, once the device holds what it says.
    func prepare(_ base: CloudSyncBase) async
    func agree(on base: CloudSyncBase)
    /// An upload on its way, kept until its answer is in: `landed(as:)`.
    func prepareUpload(_ snapshot: CloudSnapshot) async
    func landed(as base: CloudSyncBase)
    /// The uploads sent since the two last agreed whose answer never came: any of them may have arrived, or may yet.
    /// One from before that says nothing any more: read as the base, it would count again what has come in since.
    func unansweredUploads() async -> [CloudSnapshot]

    /// A backup from before devices could share one, exactly as this device last saved it: that is the state the two
    /// agreed on, though nothing was kept to say so.
    func recognizes(_ remote: CloudSnapshot) -> Bool
    /// When each key was first seen to differ from the base (`CloudSyncMerge.merge`).
    func changeStamps(for local: CloudSnapshot, against base: CloudSnapshot?) -> [String: Double]
    /// Keys and files set aside because they could not be read.
    var damaged: Set<String> { get }
    /// Whether this is a moment to change what is on screen: nobody is reading or typing.
    var canChangeNow: Bool { get }
    /// This device as it is, put by before it changes. False when it could not be, and then nothing may change.
    func keepCopy(of local: CloudSnapshot, joining: Bool) async -> Bool
    /// The changes and the base they came from, in one go.
    func write(_ outcome: CloudSyncMerge.Outcome, agreeingOn base: CloudSyncBase)
}

/// One pass: what iCloud holds and what this device holds become the same thing.
///
/// The order is what keeps it safe. The device is written FIRST, and the base moves with it to what iCloud held;
/// then the result goes up, and the base moves to that. Stopped anywhere in between, the next round finds this
/// device's own changes still counted as changes, and nothing is counted twice or taken for a deletion.
@MainActor
enum CloudSyncRound {
    enum Result: Equatable {
        /// Both already held the same.
        case unchanged
        case synced(changedHere: Bool, uploaded: Bool)
        /// Something is waiting in iCloud, and it is not the moment to change the screen.
        case waiting
    }

    /// `joining`: how this device comes in when it has no base (`CloudSyncMerge.Joining`).
    /// `holdsLogs`: leave the reading and usage logs for later when nothing else changed (the pass while the app is
    /// open: its clock ticks every minute, and each tick would be an upload).
    static func run(device: CloudSyncDevice, store: CloudSyncStore, joining: CloudSyncMerge.Joining = .inUse,
                    holdsLogs: Bool = false) async throws -> Result {
        var changedHere = false
        for _ in 0..<6 {
            guard let tag = try await store.currentTag() else {
                // No backup yet, or it was deleted: everything this device has starts it.
                let seed = CloudSyncMerge.seed(device.capture())
                guard try await upload(seed, over: nil, from: device, to: store) else { continue }
                return .synced(changedHere: changedHere, uploaded: true)
            }

            let known = await device.base()
            let remote: CloudSyncBase
            if let known, known.tag == tag {
                // Nobody has saved since: what iCloud holds is the base, and nothing has to come down.
                remote = known
            } else if let fetched = try await store.fetch() {
                remote = CloudSyncBase(tag: fetched.tag, snapshot: fetched.snapshot)
            } else {
                continue
            }

            var base = known?.snapshot
            let unanswered = known?.tag == remote.tag ? [] : await device.unansweredUploads()
            if let upload = unanswered.first(where: { sent in
                sent.sync?.landed[sent.deviceID].map { $0 == remote.snapshot.sync?.landed[sent.deviceID] } ?? false
            }) {
                // It did arrive, whatever came back: that is what the two agreed on.
                base = upload
            } else if base == nil, device.recognizes(remote.snapshot) {
                base = remote.snapshot
            }

            let local = device.capture()
            let stamps = device.changeStamps(for: local, against: base)
            let damaged = device.damaged
            let agreed = base
            let outcome = await Task.detached(priority: .userInitiated) {
                CloudSyncMerge.merge(base: agreed, local: local, localStamps: stamps, remote: remote.snapshot,
                                     damaged: damaged, joining: joining)
            }.value

            if outcome.changesThisDevice {
                guard device.canChangeNow else { return .waiting }
                await device.prepare(remote)
                guard await device.keepCopy(of: local, joining: base == nil) else { throw CloudSyncNoCopy() }
                // Changed while the two were being compared (a tap, a page turned): compare again.
                guard CloudSyncMerge.sameContent(device.capture(), local) else { continue }
                device.write(outcome, agreeingOn: remote)
                changedHere = true
            } else if known?.tag != remote.tag {
                await device.prepare(remote)
                device.agree(on: remote)
            }

            guard outcome.needsUpload, !(holdsLogs && onlyLogsDiffer(outcome.snapshot, remote.snapshot)) else {
                return changedHere ? .synced(changedHere: true, uploaded: false) : .unchanged
            }
            var result = outcome.snapshot
            (result.deviceID, result.deviceKind) = (local.deviceID, local.deviceKind)
            (result.createdAt, result.appVersion) = (local.createdAt, local.appVersion)
            if try await upload(result, over: remote.tag, from: device, to: store) {
                return .synced(changedHere: changedHere, uploaded: true)
            }
        }
        throw CloudSyncConflict()
    }

    /// False when another device saved first.
    private static func upload(_ snapshot: CloudSnapshot, over tag: String?, from device: CloudSyncDevice, to store: CloudSyncStore) async throws -> Bool {
        var snapshot = snapshot
        snapshot.sync?.landed[snapshot.deviceID] = UUID().uuidString
        await device.prepareUpload(snapshot)
        do {
            let saved = try await store.save(snapshot, replacing: tag)
            device.landed(as: CloudSyncBase(tag: saved, snapshot: snapshot))
            return true
        } catch is CloudSyncConflict {
            return false
        }
    }

    private static let logs: Set<String> = ["usage-log.json", "activity-log.json", "activity-log-watch.json"]

    private static func onlyLogsDiffer(_ a: CloudSnapshot, _ b: CloudSnapshot) -> Bool {
        var a = a, b = b
        for name in logs { a.files[name] = nil; b.files[name] = nil }
        return CloudSyncMerge.sameContent(a, b)
    }
}
#endif
