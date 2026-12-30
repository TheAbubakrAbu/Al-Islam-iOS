#if os(iOS) && HAS_ICLOUD_BACKUP
import Foundation

/// A round's store that also says how much it sent, for the History page.
@MainActor
protocol CloudBackupStore: CloudSyncStore {
    var uploadedBytes: Int? { get }
}

#if DEBUG
/// "-cloudFolder <path>": a folder on the Mac in place of iCloud, for simulators, which have no iCloud account. Two
/// simulators given the same folder share backups through it, with the same refusals CloudKit gives: a save over a
/// state that is no longer the current one is a conflict. "-cloudFolderOffline" is a device with no connection.
@MainActor
final class CloudFolderStore: CloudBackupStore {
    static let root: URL? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-cloudFolder"), arguments.indices.contains(index + 1) else { return nil }
        let url = URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()
    private static let isOffline = ProcessInfo.processInfo.arguments.contains("-cloudFolderOffline")

    private struct Head: Codable {
        var version: Int
        var nickname, deviceKind, ownerDeviceID, appVersion, summary: String
        var updatedAt: Date
        var schemaVersion, bytes: Int
    }

    private let profileID: String
    private let nickname: String
    private(set) var uploadedBytes: Int?

    init(profileID: String, nickname: String) {
        self.profileID = profileID
        self.nickname = nickname
    }

    private var headURL: URL { Self.root!.appendingPathComponent(profileID + ".json") }
    private func payloadURL(_ version: Int) -> URL { Self.root!.appendingPathComponent("\(profileID)-\(version).aib") }

    private func head() -> Head? { (try? Data(contentsOf: headURL)).flatMap { try? JSONDecoder().decode(Head.self, from: $0) } }

    func currentTag() async throws -> String? {
        if Self.isOffline { throw CloudBackupManager.Failure.offline }
        return head().map { "\($0.version)" }
    }

    func fetch() async throws -> (snapshot: CloudSnapshot, tag: String)? {
        if Self.isOffline { throw CloudBackupManager.Failure.offline }
        guard let head = head() else { return nil }
        return (try CloudSnapshot.decode(Data(contentsOf: payloadURL(head.version))), "\(head.version)")
    }

    func save(_ snapshot: CloudSnapshot, replacing tag: String?) async throws -> String {
        if Self.isOffline { throw CloudBackupManager.Failure.offline }
        // One device at a time: making this file fails while another has it.
        let lock = Self.root!.appendingPathComponent(profileID + ".lock").path
        let descriptor = open(lock, O_CREAT | O_EXCL | O_WRONLY, 0o600)
        guard descriptor >= 0 else { throw CloudSyncConflict() }
        defer { close(descriptor); unlink(lock) }
        guard head().map({ "\($0.version)" }) == tag else { throw CloudSyncConflict() }
        let version = (tag.flatMap(Int.init) ?? 0) + 1
        let payload = try snapshot.encoded()
        try payload.write(to: payloadURL(version), options: .atomic)
        let head = Head(version: version, nickname: nickname, deviceKind: snapshot.deviceKind, ownerDeviceID: snapshot.deviceID,
                        appVersion: snapshot.appVersion, summary: snapshot.storedSummaryLine, updatedAt: snapshot.createdAt,
                        schemaVersion: snapshot.schemaVersion, bytes: payload.count)
        try JSONEncoder().encode(head).write(to: headURL, options: .atomic)
        uploadedBytes = payload.count
        return "\(version)"
    }

    func rename() throws {
        guard var head = head() else { throw CloudBackupManager.Failure.notFound }
        head.nickname = nickname
        try JSONEncoder().encode(head).write(to: headURL, options: .atomic)
    }

    func delete() { try? FileManager.default.removeItem(at: headURL) }

    static func profiles() -> [CloudBackupManager.ProfileSummary] {
        guard let root else { return [] }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
        return names.filter { $0.hasSuffix(".json") }.compactMap { name in
            let id = String(name.dropLast(5))
            guard let head = CloudFolderStore(profileID: id, nickname: "").head() else { return nil }
            return .init(id: id, nickname: head.nickname, deviceKind: head.deviceKind, ownerDeviceID: head.ownerDeviceID, updatedAt: head.updatedAt,
                         schemaVersion: head.schemaVersion, appVersion: head.appVersion, payloadBytes: head.bytes, summary: head.summary)
        }.sorted { $0.updatedAt > $1.updatedAt }
    }
}
#endif
#endif
