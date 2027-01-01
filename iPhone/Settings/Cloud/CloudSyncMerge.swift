// iCloud Backup is Al-Islam's alone: this file compiles only where `HAS_ICLOUD_BACKUP` is defined
// (Al-Islam's project settings). The companion apps never receive it (sync-manifests).
#if HAS_ICLOUD_BACKUP
import Foundation

/// How two devices that share one backup come to say the same thing (Docs/Engineering/iCloud Sync Guide.md,
/// section 14; Abu, 2026-12-29: "I want my Mac to be synced with my phone").
///
/// A two-sided merge (`CloudMergeRules`) can only add: it cannot tell "deleted here" from "never had it". So
/// each device keeps the state the two last agreed on, the BASE, and every change is read against it:
///
/// - changed on one side only (added, edited, deleted): that side's change stands;
/// - changed on both: the two are combined thing by thing. A set takes both sides' additions and both sides'
///   deletions, a count adds up what each side counted, writing edited on both sides is kept from both, and one
///   value set two ways (a setting) goes to the later change;
/// - deleted on one side and changed on the other: the change stands.
///
/// With no base (the first time a device joins) nothing is deleted: the content is the old Merge's union, and the
/// settings are one side's (`Joining`).
///
/// Pure: dictionaries in, dictionaries out. `CloudBackupManager` does the reading, the writing and the network.
enum CloudSyncMerge {
    /// One side of the merge: a device as it is now, or the backup as iCloud has it.
    struct Outcome: @unchecked Sendable {
        /// What the shared backup should hold now, and this device with it (`deviceValues` keeps the rest).
        var snapshot: CloudSnapshot
        /// The keys this device has to write, with nil for one to remove. Standard defaults.
        var defaults: [String: Any?] = [:]
        /// The same for the preferences that live in the app group.
        var appGroup: [String: Any?] = [:]
        /// The Documents files this device has to write.
        var files: [String: Data] = [:]
        /// The backup differs from what iCloud holds: it goes up.
        var needsUpload = false

        var changesThisDevice: Bool { !defaults.isEmpty || !appGroup.isEmpty || !files.isEmpty }
        var changesSettings: Bool {
            !appGroup.isEmpty || defaults.keys.contains { !CloudSyncMerge.contentKeySet.contains($0) }
        }
        /// What the reminders and the prayer widgets are made from.
        var changesPrayers: Bool {
            defaults.keys.contains { $0.hasPrefix("prayerTracker") || $0.hasPrefix("menses") || $0.hasPrefix("qada") || $0 == "fastingLogData" || $0 == "fastingOwedData" || $0 == "customReminders" }
        }
    }

    static let contentKeySet = Set(CloudManifest.contentKeys)

    /// How a device that has no base with the backup comes in. Its content always joins the backup's.
    enum Joining {
        /// A device already in use takes the shared settings from the backup and keeps its own kind
        /// (`staysOnDevice`). Except the first iPhone to join: whichever of the two was tapped, it is the iPhone's
        /// settings that a Mac or an iPad takes.
        case inUse
        /// A new device: everything from the backup, and the rest from the last device of its kind.
        case isNew
    }

    /// Devices the backup remembers. Each reinstall is another one.
    private static let deviceLimit = 12

    // MARK: What stays with each device

    /// Settings that fit one device rather than one person: text sizes and what depends on the screen, every
    /// notification choice, and how a screen was last left. Each device keeps its own; the backup holds a copy
    /// per device (`CloudSnapshot.SyncPart.deviceSettings`), so a new iPhone still starts from the old one's.
    static func staysOnDevice(_ key: String) -> Bool {
        deviceKeys.contains(key) || devicePrefixes.contains { key.hasPrefix($0) }
    }

    private static let deviceKeys: Set<String> = [
        // Text sizes, and what depends on the screen or the device's speed.
        "fontArabicSize", "englishFontSize", "transliterationSizeStep", "saheehSizeStep", "clearQuranSizeStep", "hadithArabicFontSize", "hadithEnglishFontSize", "islamArabicSizeIndex",
        "arabicLetterSizeIndex", "qiraatExplorerFontSize", "ayahPreviewCardScale", "mushafFitPage", "mushafTwoPageSpread",
        "classicLook", "classicLookInLowPower", "keepScreenOn", "ayahSheetKeepsScreenOn", "hapticOn",
        // Notifications and what sounds with them.
        "adhanAutoPlayInApp", "adhanNotificationSound", "adhanOverridesSilentMode", "alertToneSound",
        "dateNotifications", "dateNotificationsDayBefore", "extraReminders", "sunnahReminders",
        // How a screen was left.
        "nowPlayingExpanded", "readerLegendPage", "wordStudyLastTab", "youInNumbersRange", "prayerTrackerInsightsRange",
        "tabSectionsCollapsed", "qiraatExplorerPlace",
        // Following the flight and the trip this device is on.
        "flightAutomatic", "travelAutomatic",
    ]
    private static let devicePrefixes = ["notification", "preNotification", "prayerNotification", "nagging", "shortAdhan", "adhanSound", "quranPlannerReminder", "fastingRemind", "iqamahNotification"]

    /// The calculation method, while the app picks it by where the device is: each device picks its own.
    private static let calculationKey = "prayerCalculation"
    private static let calculationAutomaticKey = "calculationAutomatic"

    // MARK: Counting

    /// Counts that go up by one each time: what two devices counted is added together.
    private static let additive: Set<String> = [
        "tasbihFreeCount", "tasbihLifetimeCount", "tasbihPresetCounts", "tasbihCountsByDay",
        "surahOpenCountsData", "surahPlayCountsData", "letterQuizTallyData",
        "activity-log.json", "usage-log.json",
    ]
    /// The usage log's one number that is a record and not a count: the longest sitting of a day (`UsageCounter`).
    private static let longest = "x"

    // MARK: The merge

    /// - `base`: what this device and iCloud last agreed on; nil when it is joining, or when it can no longer be
    ///   trusted (`CloudSyncBase`).
    /// - `local`: this device now. `localStamps`: when it was first seen to differ from the base, by key.
    /// - `remote`: the shared backup.
    /// - `damaged`: keys and files this device could not read and set aside. Their absence is not a deletion.
    /// - `joining`: how a device with no base comes in.
    static func merge(base: CloudSnapshot?, local: CloudSnapshot, localStamps: [String: Double] = [:],
                      remote: CloudSnapshot, damaged: Set<String> = [], joining: Joining = .inUse) -> Outcome {
        var base = base, local = local, remote = remote
        settleBookmarks(&local); settleBookmarks(&remote)
        if var settled = base { settleBookmarks(&settled); base = settled }
        let device = local
        // The backup is this device's own, and only the record of what the two last agreed on is missing: what
        // differs was changed here since.
        let isOwnBackup = !local.deviceID.isEmpty && remote.deviceID == local.deviceID
        let sharedBy = Set(remote.sync?.devices.values.map(\.kind) ?? [remote.deviceKind])
        let keepsSettings = isOwnBackup || (joining == .inUse && local.deviceKind == "iPhone" && !sharedBy.contains("iPhone"))

        let remoteStamps = remote.sync?.stamps ?? [:]
        let remoteKnown = remote.sync.map { Set($0.knownKeys) }

        // The settings first: the riwayah they agree on is the count every reading place is then said in.
        let preferenceKeys = CloudManifest.preferenceKeys
        var merged: [String: Any] = [:]
        var stamps: [String: Double] = [:]
        func settle(_ key: String, _ rule: CloudMergeRules.Rule?, ours: Any?, theirs: Any?, was: Any?) -> Any? {
            if base == nil, keepsSettings {
                stamps[key] = localStamps[key] ?? remoteStamps[key]
                return ours
            }
            let side = decide(key, rule, base: base == nil ? nil : .some(was), ours: ours, theirs: theirs,
                              oursAt: localStamps[key], theirsAt: remoteStamps[key] ?? remote.createdAt.timeIntervalSince1970,
                              remoteKnown: remoteKnown, damaged: damaged)
            switch side.from {
            case .ours: stamps[key] = localStamps[key] ?? remoteStamps[key]
            case .theirs: stamps[key] = remoteStamps[key]
            case .both: stamps[key] = [localStamps[key], remoteStamps[key]].compactMap { $0 }.max()
            }
            return side.value
        }
        for key in preferenceKeys {
            merged[key] = staysOnDevice(key)
                ? (remote.defaults[key] ?? local.defaults[key])
                : settle(key, nil, ours: local.defaults[key], theirs: remote.defaults[key], was: base?.defaults[key])
        }

        #if HAS_QURAN
        let tag = Settings.numberingTag(for: merged["displayQiraah"] as? String ?? "")
        func renumber(_ snapshot: inout CloudSnapshot) {
            let own = Settings.numberingTag(for: snapshot.defaults["displayQiraah"] as? String ?? "")
            snapshot.defaults = CloudSnapshot.readingPlacesRenumbered(snapshot.defaults, from: own, to: tag)
        }
        renumber(&local); renumber(&remote)
        if var placed = base { renumber(&placed); base = placed }
        #endif

        if let base {
            for key in CloudManifest.contentKeys {
                merged[key] = settle(key, CloudMergeRules.rules[key], ours: local.defaults[key], theirs: remote.defaults[key], was: base.defaults[key])
            }
            settleGroups(&merged, base: base.defaults, ours: local.defaults, theirs: remote.defaults)
        } else {
            // Joining: the union the Merge restore has always made. Where only one of two can stay (a reading plan,
            // a figure typed in a calculator) it is the one from the side whose settings stand.
            let (first, second) = keepsSettings ? (local, remote) : (remote, local)
            let joined = CloudMergeRules.merged(local: first.defaults, incoming: second.defaults)
            for key in CloudManifest.contentKeys {
                merged[key] = joined[key] ?? first.defaults[key] ?? second.defaults[key]
                if !isOwnBackup, writtenFields[key] != nil, let rule = CloudMergeRules.rules[key],
                   let both = combine(key, rule, base: nil, ours: first.defaults[key], theirs: second.defaults[key], oursIsLater: true) {
                    merged[key] = both
                }
                stamps[key] = [localStamps[key], remoteStamps[key]].compactMap { $0 }.max()
            }
        }

        // What another version of the app keeps and this one has never heard of travels on untouched.
        let known = Set(preferenceKeys + CloudManifest.contentKeys)
        for (key, value) in remote.defaults where !known.contains(key) { merged[key] = value }

        var group: [String: Any] = [:]
        let calculationIsOurs = (merged[calculationAutomaticKey] as? Bool) ?? true
        for key in CloudManifest.appGroupPreferenceKeys {
            group[key] = key == calculationKey && calculationIsOurs
                ? (remote.appGroup[key] ?? local.appGroup[key])
                : settle(key, nil, ours: local.appGroup[key], theirs: remote.appGroup[key], was: base?.appGroup[key])
        }
        for (key, value) in remote.appGroup where group[key] == nil && !CloudManifest.appGroupPreferenceKeys.contains(key) { group[key] = value }

        var files: [String: Data] = remote.files.filter { !CloudManifest.files.contains($0.key) }
        for name in CloudManifest.files {
            files[name] = mergedFile(name, base: base, ours: local.files[name], theirs: remote.files[name], isOwnBackup: isOwnBackup,
                                     oursAt: localStamps[name], theirsAt: remoteStamps[name], isDamaged: damaged.contains(name))
        }

        var snapshot = remote
        snapshot.defaults = merged
        snapshot.appGroup = group
        snapshot.files = files
        // An older version of the app writes a backup without this part: what the two knew of it stands.
        var sync = remote.sync ?? base?.sync ?? CloudSnapshot.SyncPart()
        if remote.sync == nil, !remote.deviceID.isEmpty, !isOwnBackup, sync.deviceSettings[remote.deviceID] == nil {
            sync.deviceSettings[remote.deviceID] = ownSettings(of: remote)
            sync.devices[remote.deviceID] = .init(kind: remote.deviceKind, savedAt: remote.createdAt)
        }
        // A new device starts with what the last one of its kind kept to itself: an iPhone from the iPhone.
        var starting: [String: Any] = [:]
        if base == nil, joining == .isNew {
            let alike = sync.devices.filter { $0.key != local.deviceID && $0.value.kind == local.deviceKind }.max { $0.value.savedAt < $1.value.savedAt }
            starting = alike.flatMap { sync.deviceSettings[$0.key] } ?? [:]
        }
        sync.knownKeys = Array(known.union(CloudManifest.appGroupPreferenceKeys).union(sync.knownKeys)).sorted()
        sync.stamps = stamps
        // This device's own settings, for the device that takes its place one day.
        if !local.deviceID.isEmpty {
            var own = ownSettings(of: local).merging(starting) { $1 }
            // The method this device leaves the round with, not the one it came with.
            if !calculationIsOurs { own[calculationKey] = group[calculationKey] }
            sync.deviceSettings[local.deviceID] = own
            sync.devices[local.deviceID] = .init(kind: local.deviceKind, savedAt: local.createdAt)
        }
        for (id, _) in sync.devices.sorted(by: { $0.value.savedAt > $1.value.savedAt }).dropFirst(deviceLimit) where id != local.deviceID {
            sync.devices[id] = nil
            sync.deviceSettings[id] = nil
        }
        snapshot.sync = sync

        var outcome = Outcome(snapshot: snapshot)
        for key in preferenceKeys + CloudManifest.contentKeys where !staysOnDevice(key) {
            if case .keepLocal? = CloudMergeRules.rules[key] { continue }
            if !same(merged[key], device.defaults[key]) { outcome.defaults[key] = .some(merged[key]) }
        }
        for (key, value) in starting where staysOnDevice(key) && known.contains(key) && !same(value, device.defaults[key]) {
            outcome.defaults[key] = .some(value)
        }
        for key in CloudManifest.appGroupPreferenceKeys where !(key == calculationKey && calculationIsOurs) {
            if !same(group[key], device.appGroup[key]) { outcome.appGroup[key] = .some(group[key]) }
        }
        for name in CloudManifest.files {
            if let data = files[name], !same(data, device.files[name]) { outcome.files[name] = data }
        }
        outcome.needsUpload = !sameContent(snapshot, remote)
        return outcome
    }

    /// A device's first backup: everything it has, ready to be shared.
    static func seed(_ local: CloudSnapshot) -> CloudSnapshot {
        var snapshot = local
        var sync = CloudSnapshot.SyncPart()
        sync.knownKeys = Set(CloudManifest.preferenceKeys + CloudManifest.contentKeys + CloudManifest.appGroupPreferenceKeys).sorted()
        sync.devices[local.deviceID] = .init(kind: local.deviceKind, savedAt: local.createdAt)
        sync.deviceSettings[local.deviceID] = ownSettings(of: local)
        snapshot.sync = sync
        return snapshot
    }

    /// What a device keeps to itself, as the backup holds it for the device that takes its place.
    private static func ownSettings(of snapshot: CloudSnapshot) -> [String: Any] {
        var own = snapshot.defaults.filter { staysOnDevice($0.key) }
        own[calculationKey] = snapshot.appGroup[calculationKey]
        return own
    }

    /// The two hold the same things, whatever order their JSON was written in.
    static func sameContent(_ a: CloudSnapshot, _ b: CloudSnapshot) -> Bool {
        func equal(_ x: [String: Any], _ y: [String: Any]) -> Bool {
            Set(x.keys).union(y.keys).allSatisfy { same(x[$0], y[$0]) }
        }
        return equal(a.defaults, b.defaults) && equal(a.appGroup, b.appGroup) && equal(a.files, b.files)
            && equal(a.sync?.deviceSettings ?? [:], b.sync?.deviceSettings ?? [:])
    }

    /// The keys on which this device differs from the base: what `localStamps` times.
    static func changedKeys(from base: CloudSnapshot, to local: CloudSnapshot) -> [String] {
        let pairs: [([String: Any], [String: Any])] = [(base.defaults, local.defaults), (base.appGroup, local.appGroup), (base.files, local.files)]
        return pairs.flatMap { was, now in Set(was.keys).union(now.keys).filter { !same(was[$0], now[$0]) } }
    }

    // MARK: One key

    private enum Origin { case ours, theirs, both }

    /// `base` is nil when there is none; `.some(nil)` says the key was not set when the two last agreed.
    private static func decide(_ key: String, _ rule: CloudMergeRules.Rule?, base: Any??, ours: Any?, theirs: Any?,
                               oursAt: Double?, theirsAt: Double?, remoteKnown: Set<String>?,
                               damaged: Set<String>) -> (value: Any?, from: Origin) {
        if case .keepLocal? = rule { return (theirs ?? ours, theirs == nil ? .ours : .theirs) }
        // Joining: the shared backup's settings, its defaults included (a key it does not carry is one).
        guard var was = base else { return (theirs, .theirs) }
        var theirs = theirs
        // An absent key is a deletion only from a side that knows the key and could read it. An older version of the
        // app leaves out what it has never heard of.
        if theirs == nil, was != nil, !(remoteKnown?.contains(key) ?? false) { theirs = was }
        // What this device could not read was set aside, and it started again from nothing: what it holds now is
        // all new, and what it lacks was not deleted.
        if damaged.contains(key) { was = nil }

        if same(ours, was) { return (theirs, .theirs) }
        // The same on both is nothing to settle, except a count: 33 here and 33 there are 66.
        if same(ours, theirs), !additive.contains(key) { return (theirs, .theirs) }
        if same(theirs, was) { return (ours, .ours) }

        let oursIsLater = (oursAt ?? .greatestFiniteMagnitude) >= (theirsAt ?? 0)
        guard let rule else { return oursIsLater ? (ours, .ours) : (theirs, .theirs) }
        guard let value = combine(key, rule, base: was, ours: ours, theirs: theirs, oursIsLater: oursIsLater) else {
            // The rule does not say (a shape it does not read): the later change, and never a removal over a change.
            if ours == nil { return (theirs, .theirs) }
            if theirs == nil { return (ours, .ours) }
            return oursIsLater ? (ours, .ours) : (theirs, .theirs)
        }
        return (value, .both)
    }

    private static func mergedFile(_ name: String, base: CloudSnapshot?, ours: Data?, theirs: Data?, isOwnBackup: Bool,
                                   oursAt: Double?, theirsAt: Double?, isDamaged: Bool) -> Data? {
        // A file is never deleted, only emptied: a missing one was not read, or never written.
        guard let ours, !ours.isEmpty else { return theirs ?? base?.files[name] }
        guard let theirs, !theirs.isEmpty else { return ours }
        let rule = CloudMergeRules.fileRules[name]
        guard let base else {
            if !isOwnBackup, writtenFields[name] != nil, let rule,
               let both = combine(name, rule, base: nil, ours: ours, theirs: theirs, oursIsLater: true) as? Data { return both }
            return CloudMergeRules.mergedFile(name, local: ours, incoming: theirs) ?? ours
        }
        return decide(name, rule, base: .some(base.files[name]), ours: ours, theirs: theirs, oursAt: oursAt, theirsAt: theirsAt,
                      remoteKnown: nil, damaged: isDamaged ? [name] : []).value as? Data
    }

    // MARK: Both sides changed

    /// The two changes combined, in the container the value is stored in, or nil when the rule has nothing to say.
    private static func combine(_ key: String, _ rule: CloudMergeRules.Rule, base: Any?, ours: Any?, theirs: Any?, oursIsLater: Bool) -> Any? {
        let isJSON = (ours ?? theirs) is Data
        func parsed(_ value: Any?) -> Any? { value is Data ? CloudJSON.object(value) : value }
        // Bytes that are there and do not parse are not an empty list.
        for side in [ours, theirs] {
            if let data = side as? Data, !data.isEmpty, CloudJSON.object(data) == nil { return nil }
        }
        guard let merged = combined(key, rule, parsed(base), parsed(ours), parsed(theirs), oursIsLater: oursIsLater) else { return nil }
        if isJSON { return CloudJSON.data(merged) }
        return merged
    }

    private static func combined(_ key: String, _ rule: CloudMergeRules.Rule, _ base: Any?, _ ours: Any?, _ theirs: Any?, oursIsLater: Bool) -> Any? {
        switch rule {
        case .keepLocal, .fillIfMissing, .eitherTrue:
            return nil

        case .unionScalars(let cap):
            let list = scalars(base as? [Any] ?? [], ours as? [Any] ?? [], theirs as? [Any] ?? [])
            return cap.map { Array(list.prefix($0)) } ?? list

        case .unionCSV:
            func items(_ value: Any?) -> [Any] {
                (value as? String ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            }
            return scalars(items(base), items(ours), items(theirs)).compactMap { $0 as? String }.joined(separator: ",")

        case .unionScalarsPerKey:
            return perKey(base, ours, theirs) { was, mine, other in
                scalars(was as? [Any] ?? [], mine as? [Any] ?? [], other as? [Any] ?? [])
            }

        case .unionObjects(let identity, let stamp, let newestFirst, let cap):
            var list = objects(key, base as? [[String: Any]] ?? [], ours as? [[String: Any]] ?? [], theirs as? [[String: Any]] ?? [],
                               identity: identity, stamp: stamp, oursIsLater: oursIsLater)
            if newestFirst, let stamp { list = sorted(list, by: stamp) }
            return cap.map { Array(list.prefix($0)) } ?? list

        case .maxNumber:
            let (was, mine, other) = (number(base) ?? 0, number(ours) ?? 0, number(theirs) ?? 0)
            return additive.contains(key) ? total(was, mine, other) : NSNumber(value: max(mine, other)).integral

        case .maxPerKey:
            if additive.contains(key) { return totals(base, ours, theirs) }
            // The watch's own days come whole each time it sends them, to either device: the fuller of the two.
            if key == "activity-log-watch.json" {
                return perKey(base, ours, theirs) { was, mine, other in
                    perKey(was, mine, other) { _, mine, other in (number(mine) ?? 0) >= (number(other) ?? 0) ? mine : other }
                }
            }
            return perKey(base, ours, theirs) { _, mine, other in oursIsLater ? mine : other }

        case .earliestKnownPerKey:
            // A badge, once earned, is never taken back.
            var out = ours as? [String: Any] ?? [:]
            for (badge, date) in theirs as? [String: Any] ?? [:] {
                let (mine, other) = (number(out[badge]) ?? 0, number(date) ?? 0)
                if out[badge] == nil || (other > 0 && (mine <= 0 || other < mine)) { out[badge] = date }
            }
            return out

        case .prayerMarks:
            func days(_ value: Any?) -> [String: Any] {
                (value as? [String: Any] ?? [:]).mapValues { CloudMergeRules.prayerDay($0) }
            }
            return perKey(days(base), days(ours), days(theirs)) { was, mine, other in
                perKey(was, mine, other) { _, mine, other in
                    CloudMergeRules.prayerRank(mine as? String ?? "") >= CloudMergeRules.prayerRank(other as? String ?? "") ? mine : other
                }
            }

        case .newerObject(let stamp):
            guard let mine = ours as? [String: Any] else { return theirs }
            guard let other = theirs as? [String: Any] else { return ours }
            return (number(other[stamp]) ?? 0) > (number(mine[stamp]) ?? 0) ? other : mine

        case .newerPerKey(let stamp):
            return perKey(base, ours, theirs) { _, mine, other in
                let (a, b) = (number((mine as? [String: Any])?[stamp]) ?? 0, number((other as? [String: Any])?[stamp]) ?? 0)
                return b > a ? other : mine
            }

        case .readingLadder:
            return perKey(base, ours, theirs) { was, mine, other in
                guard var tier = mine as? [String: Any], let other = other as? [String: Any] else { return oursIsLater ? mine : other }
                for field in ["best", "lastPlayed"] where (number(other[field]) ?? 0) > (number(tier[field]) ?? 0) { tier[field] = other[field] }
                tier["attempts"] = total(number((was as? [String: Any])?["attempts"]) ?? 0, number(tier["attempts"]) ?? 0, number(other["attempts"]) ?? 0)
                if (other["mastered"] as? Bool) == true { tier["mastered"] = true }
                if let skills = other["skillBest"] as? [String: Any] {
                    tier["skillBest"] = (tier["skillBest"] as? [String: Any] ?? [:]).merging(skills) { (number($0) ?? 0) >= (number($1) ?? 0) ? $0 : $1 }
                }
                return tier
            }
        }
    }

    // MARK: Sets, objects, counts

    /// A set three ways: ours in its own order, without what they removed, then what they added.
    private static func scalars(_ base: [Any], _ ours: [Any], _ theirs: [Any]) -> [Any] {
        let was = Set(base.compactMap { $0 as? AnyHashable })
        let mine = Set(ours.compactMap { $0 as? AnyHashable })
        let other = Set(theirs.compactMap { $0 as? AnyHashable })
        let kept = ours.filter { value in
            guard let value = value as? AnyHashable else { return true }
            return other.contains(value) || !was.contains(value)
        }
        let added = theirs.filter { value in
            guard let value = value as? AnyHashable else { return false }
            return !mine.contains(value) && !was.contains(value)
        }
        return kept + added
    }

    /// A dictionary three ways: a key changed on one side takes that side, its removal included; changed on both,
    /// `both` decides; removed on one and changed on the other, the change stands.
    private static func perKey(_ base: Any?, _ ours: Any?, _ theirs: Any?, both: (Any?, Any, Any) -> Any?) -> [String: Any] {
        let was = base as? [String: Any] ?? [:], mine = ours as? [String: Any] ?? [:], other = theirs as? [String: Any] ?? [:]
        var out: [String: Any] = [:]
        for key in Set(mine.keys).union(other.keys) {
            if same(mine[key], other[key]) { out[key] = mine[key]
            } else if same(mine[key], was[key]) { out[key] = other[key]
            } else if same(other[key], was[key]) { out[key] = mine[key]
            } else if let a = mine[key], let b = other[key] { out[key] = both(was[key], a, b)
            } else { out[key] = mine[key] ?? other[key] }
        }
        return out
    }

    /// The person's own writing, and how two versions of it are both kept.
    private static let writtenFields: [String: String] = [
        "bookmarkedAyahsData": "note", "hadithBookmarks": "note", "journal.json": "text",
    ]

    private static func objects(_ key: String, _ base: [[String: Any]], _ ours: [[String: Any]], _ theirs: [[String: Any]],
                                identity: [String], stamp: String?, oursIsLater: Bool) -> [[String: Any]] {
        func index(_ list: [[String: Any]]) -> [String: [String: Any]] {
            list.reduce(into: [:]) { $0[CloudMergeRules.id(of: $1, identity)] = $1 }
        }
        let was = index(base), other = index(theirs)
        var out: [[String: Any]] = [], seen = Set<String>(), copies: [[String: Any]] = []
        for mine in ours {
            let id = CloudMergeRules.id(of: mine, identity)
            guard seen.insert(id).inserted else { continue }
            guard let their = other[id] else {
                // Gone from the backup: removed there, unless it was changed (or made) here since.
                if let before = was[id], same(before, mine) { continue }
                out.append(mine)
                continue
            }
            if same(mine, their) || same(mine, was[id]) { out.append(their); continue }
            if same(their, was[id]) { out.append(mine); continue }
            let later = stamp.map { (number(mine[$0]) ?? 0) >= (number(their[$0]) ?? 0) } ?? oursIsLater
            let field = writtenFields[key]
            var fields = perKey(was[id], mine, their) { _, a, b in later ? a : b }
            if let field, let a = mine[field] as? String, let b = their[field] as? String, a != b,
               !same(a, was[id]?[field]), !same(b, was[id]?[field]) {
                let (winning, losing) = later ? (a, b) : (b, a)
                if key == "journal.json" {
                    // A page written on both: the later stays as it is and the earlier becomes a page of its own.
                    if !losing.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !winning.contains(losing) {
                        var copy = later ? their : mine
                        copy["id"] = "\(id)-\(Self.digest(losing))"
                        copies.append(copy)
                    }
                } else {
                    fields[field] = bothNotes(winning, losing)
                }
            }
            out.append(fields)
        }
        for their in theirs {
            let id = CloudMergeRules.id(of: their, identity)
            guard seen.insert(id).inserted else { continue }
            // Not here: removed here, unless it was changed (or made) there since.
            if let before = was[id], same(before, their) { continue }
            out.append(their)
        }
        return out + copies.filter { seen.insert(CloudMergeRules.id(of: $0, identity)).inserted }
    }

    private static func bothNotes(_ a: String, _ b: String) -> String {
        let (first, second) = (a.trimmingCharacters(in: .whitespacesAndNewlines), b.trimmingCharacters(in: .whitespacesAndNewlines))
        if second.isEmpty || first.contains(second) { return a }
        if first.isEmpty || second.contains(first) { return b }
        return first + "\n\n" + second
    }

    /// A short name for a text, the same on every device (`hashValue` is seeded anew each launch).
    private static func digest(_ text: String) -> String {
        String(text.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }, radix: 36)
    }

    /// A count three ways: what each side added to the number they shared. One that went down was started again
    /// (a tasbih reset), and counts from there.
    private static func total(_ was: Double, _ mine: Double, _ other: Double) -> NSNumber {
        let sum = mine >= was || other >= was ? max(0, mine + other - was) : mine + other
        return NSNumber(value: sum).integral
    }

    private static func totals(_ base: Any?, _ ours: Any?, _ theirs: Any?) -> [String: Any] {
        let was = base as? [String: Any] ?? [:], mine = ours as? [String: Any] ?? [:], other = theirs as? [String: Any] ?? [:]
        var out: [String: Any] = [:]
        for key in Set(mine.keys).union(other.keys) {
            if mine[key] is [String: Any] || other[key] is [String: Any] {
                // A day dropped off the far end of the log on one side is gone, not started again.
                if mine[key] == nil, same(other[key], was[key]) { continue }
                if other[key] == nil, same(mine[key], was[key]) { continue }
                out[key] = totals(was[key], mine[key], other[key])
            } else if key == longest {
                out[key] = NSNumber(value: max(number(mine[key]) ?? 0, number(other[key]) ?? 0)).integral
            } else {
                let value = total(number(was[key]) ?? 0, number(mine[key]) ?? 0, number(other[key]) ?? 0)
                if value.doubleValue != 0 || (mine[key] != nil && other[key] != nil) { out[key] = value }
            }
        }
        return out
    }

    // MARK: Keys that only make sense together

    private static func settleGroups(_ merged: inout [String: Any], base: [String: Any], ours: [String: Any], theirs: [String: Any]) {
        func take(_ keys: [String], from side: [String: Any]) { for key in keys { merged[key] = side[key] } }
        func unchanged(_ keys: [String], _ side: [String: Any]) -> Bool { keys.allSatisfy { same(side[$0], base[$0]) } }

        // Where the reader left off is three keys and one place.
        let place = ["lastReadSurah", "lastReadAyah", "lastReadTimestamp"]
        if unchanged(place, ours) { take(place, from: theirs)
        } else if unchanged(place, theirs) { take(place, from: ours)
        } else { take(place, from: (number(theirs[place[2]]) ?? 0) > (number(ours[place[2]]) ?? 0) ? theirs : ours) }

        // The page reader's place, two keys; the later surah or ayah alone would be another page.
        let page = ["mushafResumeSurah", "mushafResumeAyah"]
        if unchanged(page, ours) { take(page, from: theirs) } else { take(page, from: ours) }

        // A pause is a switch and the day it began.
        let pause = ["mensesPauseActive", "mensesPauseStartStamp"]
        if unchanged(pause, ours) { take(pause, from: theirs)
        } else if unchanged(pause, theirs) { take(pause, from: ours)
        } else { take(pause, from: (number(theirs[pause[1]]) ?? 0) > (number(ours[pause[1]]) ?? 0) ? theirs : ours) }

        settlePlan(&merged, "quranPlanData", day: ["dayStartCompleted", "startPages", "portion"], start: "dayStartCompleted",
                   base: base, ours: ours, theirs: theirs)
        keepStart(&merged, "quranPlanData", ours, theirs)
        defer { keepStart(&merged, "quranRevisionPlanData", ours, theirs) }

        // A revision plan and the ayahs revised under it are one fact: joined only under the same cycle.
        let revision = ["quranRevisionPlanData", "quranRevisionRevisedData"]
        if unchanged(revision, ours) { take(revision, from: theirs); return }
        if unchanged(revision, theirs) { take(revision, from: ours); return }
        guard let mine = CloudJSON.dictionary(ours[revision[0]]) else { take(revision, from: theirs); return }
        guard let other = CloudJSON.dictionary(theirs[revision[0]]) else { take(revision, from: ours); return }
        guard ["scope", "cycleStartDate"].allSatisfy({ same(mine[$0], other[$0]) }) else {
            // Two cycles: the one begun later, with its own ayahs.
            take(revision, from: (number(other["cycleStartDate"]) ?? 0) > (number(mine["cycleStartDate"]) ?? 0) ? theirs : ours)
            return
        }
        settlePlan(&merged, revision[0], day: ["dayStartRevised", "carriedToday", "revisedBeforeToday", "portion"], start: "dayStartRevised",
                   base: base, ours: ours, theirs: theirs)
    }

    /// A plan both sides changed: field by field, with what belongs to its day taken whole from the side that is on
    /// the later day (or, on the same day, from the one that knew of more already read when it began), the days it has
    /// recorded joined, and each Mark as Read kept.
    private static func settlePlan(_ merged: inout [String: Any], _ key: String, day: [String], start: String,
                                   base: [String: Any], ours: [String: Any], theirs: [String: Any]) {
        guard !same(ours[key], base[key]), !same(theirs[key], base[key]), !same(ours[key], theirs[key]),
              let mine = CloudJSON.dictionary(ours[key]), let other = CloudJSON.dictionary(theirs[key]) else { return }
        let was = CloudJSON.dictionary(base[key])
        // Another plan altogether (begun on another day): the later one.
        guard same(mine["startDate"], other["startDate"]) else {
            merged[key] = (number(other["startDate"]) ?? 0) > (number(mine["startDate"]) ?? 0) ? theirs[key] : ours[key]
            return
        }
        let (myDay, theirDay) = (mine["dayKey"] as? String ?? "", other["dayKey"] as? String ?? "")
        let dayIsOurs = myDay == theirDay ? (number(mine[start]) ?? 0) >= (number(other[start]) ?? 0) : myDay > theirDay
        var plan = perKey(was, mine, other) { _, a, b in dayIsOurs ? a : b }
        for field in day + ["dayKey"] { plan[field] = (dayIsOurs ? mine : other)[field] }
        plan["history"] = (mine["history"] as? [String: Any] ?? [:]).merging(other["history"] as? [String: Any] ?? [:]) { (number($0) ?? 0) >= (number($1) ?? 0) ? $0 : $1 }
        plan["marks"] = objects(key, was?["marks"] as? [[String: Any]] ?? [], mine["marks"] as? [[String: Any]] ?? [], other["marks"] as? [[String: Any]] ?? [],
                                identity: ["date"], stamp: "date", oursIsLater: dayIsOurs)
        for field in ["history", "marks"] where mine[field] == nil && other[field] == nil { plan[field] = nil }
        merged[key] = CloudJSON.data(plan) ?? ours[key]
    }

    /// Where a plan begins, kept when the side that was taken does not know it: an older version writes the plan back
    /// without it, and no version ever takes it out on purpose.
    private static func keepStart(_ merged: inout [String: Any], _ key: String, _ ours: [String: Any], _ theirs: [String: Any]) {
        guard var plan = CloudJSON.dictionary(merged[key]), plan["start"] == nil else { return }
        for side in [ours, theirs] {
            guard let other = CloudJSON.dictionary(side[key]), same(other["startDate"], plan["startDate"]), let start = other["start"] else { continue }
            plan["start"] = start
            merged[key] = CloudJSON.data(plan) ?? merged[key]
            return
        }
    }

    /// Bookmarks from before each said whose count its number is in.
    private static func settleBookmarks(_ snapshot: inout CloudSnapshot) {
        #if HAS_QURAN
        if let bookmarks = snapshot.defaults["bookmarkedAyahsData"] as? Data,
           let settled = Settings.settledBookmarks(bookmarks, riwayah: snapshot.defaults["displayQiraah"] as? String ?? "") {
            snapshot.defaults["bookmarkedAyahsData"] = settled
        }
        #endif
    }

    // MARK: Pieces

    private static func sorted(_ list: [[String: Any]], by stamp: String) -> [[String: Any]] {
        list.enumerated().sorted { a, b in
            let (x, y) = (number(a.element[stamp]) ?? 0, number(b.element[stamp]) ?? 0)
            return x == y ? a.offset < b.offset : x > y
        }.map(\.element)
    }

    private static func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue }

    /// The same value, whichever order its JSON was written in. An empty blob is a key that was touched and never
    /// filled: nothing, the same as no key.
    static func same(_ a: Any?, _ b: Any?) -> Bool {
        func present(_ value: Any?) -> Any? { (value as? Data)?.isEmpty == true ? nil : value }
        guard let a = present(a), let b = present(b) else { return present(a) == nil && present(b) == nil }
        if let x = a as? Data, let y = b as? Data {
            if x == y { return true }
            guard let left = CloudJSON.object(x) as? NSObject, let right = CloudJSON.object(y) as? NSObject else { return false }
            return left.isEqual(right)
        }
        return (a as? NSObject)?.isEqual(b) ?? false
    }
}

private extension NSNumber {
    /// A whole count stored as a whole number: a tasbih of 66.0 is not what its store reads back.
    var integral: NSNumber {
        let value = doubleValue
        return value == value.rounded() && abs(value) < 9e15 ? NSNumber(value: Int(value)) : self
    }
}
#endif
