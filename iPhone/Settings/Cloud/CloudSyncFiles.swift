// iCloud Backup is Al-Islam's alone: this file compiles only where `HAS_ICLOUD_BACKUP` is defined
// (Al-Islam's project settings). The companion apps never receive it (sync-manifests).
#if HAS_ICLOUD_BACKUP
import Foundation

/// What a device keeps beside the app's own data so that it can share a backup: the state it and iCloud last agreed
/// on, the upload still waiting for its answer, when each key changed, and copies of itself from before each day's
/// changes came in. In Application Support, so a new iPhone set up from this one has them too.
///
/// The base is a file and a word in the defaults that names it. The defaults hold the content as well, and are saved
/// in order: a device that lost its last writes (a battery that died) lost that word with them, and a base without
/// its word is not used. Then the two are joined, and nothing is taken for a deletion.
struct CloudSyncFiles {
    let folder: URL
    let defaults: UserDefaults

    enum Key {
        static let agreed = "cloudBackup.agreedOn"
        static let devices = "cloudBackup.sharedBy"
        static let changes = "cloudBackup.changes"
        static let knownDamage = "cloudBackup.knownDamage"
        static let all = [agreed, devices, changes, knownDamage]
    }

    static let standard = CloudSyncFiles(
        folder: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CloudSync", isDirectory: true),
        defaults: .standard)

    // MARK: The base

    private func word(_ profileID: String, _ tag: String) -> String { "\(profileID)|\(tag)" }

    private func plain(_ word: String) -> String { word.filter { $0.isASCII && ($0.isLetter || $0.isNumber) } }
    private func baseURL(_ word: String) -> URL { folder.appendingPathComponent("base-" + plain(word) + ".aib") }

    /// An upload's file says what the two agreed on when it left: once they agree on something later it is over, landed
    /// or not (iCloud refuses a save over a state that is no longer the current one).
    private var uploadPrefix: String { "upload-" + plain(defaults.string(forKey: Key.agreed) ?? "none") + "-" }
    /// Newest last.
    private func uploads() -> [URL] {
        names(in: folder).filter { $0.hasPrefix(uploadPrefix) }.sorted().map { folder.appendingPathComponent($0) }
    }
    private static let uploadsKept = 3

    /// The tag this device last agreed on with that backup.
    func agreedTag(for profileID: String) -> String? {
        guard let word = defaults.string(forKey: Key.agreed), word.hasPrefix(profileID + "|") else { return nil }
        return String(word.dropFirst(profileID.count + 1))
    }

    func base(for profileID: String) async -> CloudSyncBase? {
        guard let tag = agreedTag(for: profileID) else { return nil }
        return await read(baseURL(word(profileID, tag))).map { CloudSyncBase(tag: tag, snapshot: $0) }
    }

    func prepare(_ base: CloudSyncBase, for profileID: String) async {
        await write(base.snapshot, to: baseURL(word(profileID, base.tag)))
    }

    func agree(on base: CloudSyncBase, for profileID: String, damage: Set<String>) {
        let word = word(profileID, base.tag)
        defaults.set(word, forKey: Key.agreed)
        defaults.set(damage.sorted(), forKey: Key.knownDamage)
        devices = base.snapshot.sync?.devices ?? [:]
        let current = baseURL(word).lastPathComponent
        for file in names(in: folder) where file.hasPrefix("base-") && file != current {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(file))
        }
        let pending = uploadPrefix
        for file in names(in: folder) where file.hasPrefix("upload") && !file.hasPrefix(pending) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(file))
        }
    }

    func prepareUpload(_ snapshot: CloudSnapshot) async {
        for old in uploads().dropLast(Self.uploadsKept - 1) { try? FileManager.default.removeItem(at: old) }
        let last = uploads().last.flatMap { Int($0.deletingPathExtension().lastPathComponent.dropFirst(uploadPrefix.count)) } ?? 0
        let stamp = max(Int(Date().timeIntervalSince1970 * 1000), last + 1)
        await write(snapshot, to: folder.appendingPathComponent(uploadPrefix + "\(stamp).aib"))
    }

    /// Newest first.
    func unansweredUploads() async -> [CloudSnapshot] {
        var found: [CloudSnapshot] = []
        for url in uploads().reversed() { if let snapshot = await read(url) { found.append(snapshot) } }
        return found
    }

    func landed(as base: CloudSyncBase, for profileID: String, damage: Set<String>) {
        let url = baseURL(word(profileID, base.tag))
        try? FileManager.default.removeItem(at: url)
        // Copied, not moved: stopped before the word below is written, the upload still says it left.
        if let sent = uploads().last { try? FileManager.default.copyItem(at: sent, to: url) }
        agree(on: base, for: profileID, damage: damage)
    }

    /// The devices that share the backup, as it last said.
    var devices: [String: CloudSnapshot.SyncPart.Device] {
        get {
            (defaults.dictionary(forKey: Key.devices) as? [String: [String: Any]] ?? [:]).mapValues {
                .init(kind: $0["kind"] as? String ?? "", savedAt: $0["savedAt"] as? Date ?? Date(timeIntervalSince1970: 0))
            }
        }
        nonmutating set { defaults.set(newValue.mapValues { ["kind": $0.kind, "savedAt": $0.savedAt] as [String: Any] }, forKey: Key.devices) }
    }

    /// No longer sharing: the next time starts by joining. The copies stay.
    func forgetBase() {
        for key in Key.all { defaults.removeObject(forKey: key) }
        for file in names(in: folder) where file.hasSuffix(".aib") {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(file))
        }
    }

    func eraseEverything() {
        forgetBase()
        try? FileManager.default.removeItem(at: folder)
    }

    // MARK: When each key changed

    /// When each key that differs from the base was first seen as it is now: asked on every pass, so a time is late
    /// by minutes at most.
    func changeStamps(for local: CloudSnapshot, against base: CloudSnapshot?, now: Date = Date()) -> [String: Double] {
        let known = defaults.dictionary(forKey: Key.changes) as? [String: [Any]] ?? [:]
        guard let base else { return known.compactMapValues { $0.first as? Double } }
        var changes: [String: [Any]] = [:]
        for key in CloudSyncMerge.changedKeys(from: base, to: local) {
            let digest = CloudSnapshot.digest(of: local.defaults[key] ?? local.appGroup[key] ?? local.files[key])
            if let before = known[key], before.last as? String == digest { changes[key] = before
            } else { changes[key] = [now.timeIntervalSince1970, digest] }
        }
        defaults.set(changes, forKey: Key.changes)
        return changes.compactMapValues { $0.first as? Double }
    }

    // MARK: What could not be read

    /// The keys and files set aside (`UserDataRescue`), known already or not.
    func damage(documents: URL?) -> Set<String> {
        let suffix = UserDataRescue.rescueSuffix
        let keys = defaults.dictionaryRepresentation().keys.filter { $0.hasSuffix(suffix) }.map { String($0.dropLast(suffix.count)) }
        let files = documents.map { names(in: $0) } ?? []
        return Set(keys).union(CloudManifest.files.filter { name in files.contains { $0.hasPrefix(name + suffix + "-") } })
    }

    /// Set aside since the two last agreed.
    func newDamage(documents: URL?) -> Set<String> {
        damage(documents: documents).subtracting(defaults.stringArray(forKey: Key.knownDamage) ?? [])
    }

    // MARK: Copies

    /// This device as it was, before another one's changes came in.
    struct Copy: Identifiable, Equatable {
        let url: URL
        let date: Date
        /// Made before it first shared a backup: kept for good.
        let isFromJoining: Bool
        let bytes: Int
        var id: String { url.lastPathComponent }
    }

    static let daysOfCopies = 7
    private var copiesFolder: URL { folder.appendingPathComponent("Copies", isDirectory: true) }

    /// Newest first.
    func copies() -> [Copy] {
        names(in: copiesFolder).compactMap { name in
            let parts = name.replacingOccurrences(of: ".aib", with: "").split(separator: "-")
            guard name.hasSuffix(".aib"), let stamp = parts.first.flatMap({ Double($0) }) else { return nil }
            let url = copiesFolder.appendingPathComponent(name)
            let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            return Copy(url: url, date: Date(timeIntervalSince1970: stamp), isFromJoining: parts.count > 1, bytes: bytes)
        }.sorted { $0.date > $1.date }
    }

    /// One a day, from before that day's first change, for a week. False when it could not be written.
    @discardableResult
    func keepCopy(of local: CloudSnapshot, joining: Bool, now: Date = Date()) async -> Bool {
        let kept = copies()
        guard joining || !kept.contains(where: { Calendar.current.isDate($0.date, inSameDayAs: now) }) else { return true }
        guard await write(local, to: copiesFolder.appendingPathComponent("\(Int(now.timeIntervalSince1970))\(joining ? "-joining" : "").aib")) else { return false }
        for copy in kept.filter({ !$0.isFromJoining }).dropFirst(Self.daysOfCopies - 1) { try? FileManager.default.removeItem(at: copy.url) }
        return true
    }

    func remove(_ copy: Copy) { try? FileManager.default.removeItem(at: copy.url) }

    // MARK: Files

    private func names(in folder: URL) -> [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] }

    @discardableResult
    private func write(_ snapshot: CloudSnapshot, to url: URL) async -> Bool {
        await Task.detached(priority: .userInitiated) {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            do {
                try snapshot.encoded().write(to: url, options: .atomic)
                return true
            } catch {
                NSLog("CLOUD SYNC could not write %@: %@", url.lastPathComponent, String(describing: error))
                return false
            }
        }.value
    }

    private func read(_ url: URL) async -> CloudSnapshot? {
        await Task.detached(priority: .userInitiated) {
            (try? Data(contentsOf: url)).flatMap { try? CloudSnapshot.decode($0) }
        }.value
    }
}
#endif
