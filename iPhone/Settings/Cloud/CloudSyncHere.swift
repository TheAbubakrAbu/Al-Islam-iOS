#if os(iOS) && HAS_ICLOUD_BACKUP
import Foundation
import UIKit

/// This iPhone, iPad or Mac, as a round sees it (`CloudSyncRound`): the app's own data, and what `CloudSyncFiles`
/// keeps beside it.
@MainActor
final class CloudSyncHere: CloudSyncDevice {
    let deviceID: String
    let profileID: String
    let files: CloudSyncFiles
    let isNew: Bool
    /// True for a pass nobody can be disturbed by: the app was left, or the person asked for it.
    let mayAlwaysChange: Bool

    init(deviceID: String, profileID: String, files: CloudSyncFiles = .standard, isNew: Bool = false, mayAlwaysChange: Bool) {
        self.deviceID = deviceID
        self.profileID = profileID
        self.files = files
        self.isNew = isNew
        self.mayAlwaysChange = mayAlwaysChange
    }

    /// Nobody is in the middle of anything: no sheet, no keyboard, no surah open, no recitation.
    static var nobodyIsBusy: Bool {
        WhatsNewCenter.shared.screenIsFree && QuranTestMode.shared.openReaders == 0 && !QuranPlayer.shared.isPlaying
    }

    private static let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first

    func capture() -> CloudSnapshot { CloudSnapshot.capture(deviceID: deviceID) }

    func base() async -> CloudSyncBase? { await files.base(for: profileID) }
    func prepare(_ base: CloudSyncBase) async { await files.prepare(base, for: profileID) }
    func agree(on base: CloudSyncBase) { files.agree(on: base, for: profileID, damage: files.damage(documents: Self.documents)) }
    func prepareUpload(_ snapshot: CloudSnapshot) async { await files.prepareUpload(snapshot) }
    func unansweredUploads() async -> [CloudSnapshot] { await files.unansweredUploads() }
    func landed(as base: CloudSyncBase) { files.landed(as: base, for: profileID, damage: files.damage(documents: Self.documents)) }

    func recognizes(_ remote: CloudSnapshot) -> Bool {
        guard remote.sync == nil, let digest = UserDefaults.standard.string(forKey: CloudBackupManager.lastSavedDigestKey) else { return false }
        return remote.contentDigest == digest
    }

    func changeStamps(for local: CloudSnapshot, against base: CloudSnapshot?) -> [String: Double] { files.changeStamps(for: local, against: base) }
    var damaged: Set<String> { files.newDamage(documents: Self.documents) }
    var canChangeNow: Bool { mayAlwaysChange || Self.nobodyIsBusy }

    func keepCopy(of local: CloudSnapshot, joining: Bool) async -> Bool {
        guard !isNew else { return true }
        return await files.keepCopy(of: local, joining: joining)
    }

    /// The changes underneath the running app, the way a restore writes them (`CloudSnapshot.apply`), and with them
    /// the word that says which state they came from.
    func write(_ outcome: CloudSyncMerge.Outcome, agreeingOn base: CloudSyncBase) {
        for (name, data) in outcome.files {
            guard let url = CloudSnapshot.documentURL(name) else { continue }
            try? data.write(to: url, options: .atomic)
        }
        let store = UserDefaults.standard
        for (key, value) in outcome.defaults {
            if let value { store.set(value, forKey: key) } else { store.removeObject(forKey: key) }
        }
        if let group = Settings.shared.appGroupUserDefaults {
            for (key, value) in outcome.appGroup {
                if let value { group.set(value, forKey: key) } else { group.removeObject(forKey: key) }
            }
        }
        agree(on: base)
        Settings.shared.storedContentWasReplaced(includingPreferences: outcome.changesSettings,
                                                 includingPrayers: outcome.changesSettings || outcome.changesPrayers)
        Settings.shared.noteSyncedAppGroupKeys(outcome.appGroup)
    }
}
#endif
