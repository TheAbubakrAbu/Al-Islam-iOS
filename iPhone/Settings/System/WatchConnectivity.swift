import Foundation
import WatchConnectivity
import Combine
import WidgetKit

/// Two-way settings sync between iPhone and Apple Watch.
///
/// The protocol is a **per-key last-writer-wins merge** (an LWW map). Every synced setting travels with
/// its own `(timestamp, deviceRank)` stamp, and a device applies an incoming key only when that key's
/// stamp is newer than the one it already holds (strictly later wall-clock time; the higher-ranked
/// device, the iPhone, wins only an exact-same-instant tie).
///
/// Why per-key and not whole-snapshot: the previous protocol stamped the *entire* snapshot with one
/// timestamp per send. Any send from a device holding one stale value re-asserted that stale value as
/// "just written," so a watch that hadn't yet received a phone edit could revert it merely by syncing an
/// unrelated change (the "Hanafi calculation keeps reverting" bug), and the phone's still-queued edit
/// then looked old to the watch and was rejected, which presented as sync being broken entirely. With
/// per-key stamps a device only fresh-stamps keys whose value it actually changed, so a stale peer loses
/// exactly the keys it is stale on and nothing else.
///
/// Other invariants, kept from (or hardened over) the previous design:
/// - **Never transmits a default.** A payload carries only settings this device actually holds (see
///   `Settings.watchSyncSnapshot()`), and the receiver only writes keys that are present, so a freshly
///   installed device cannot reset its peer.
/// - **Bookkeeping commits only after the apply.** Stamps and echo-guard state for received keys are
///   persisted in the same main-actor pass that applies them, so a suspension can never leave a device
///   believing it holds a value it never wrote (and then re-broadcasting its stale one).
/// - **Echo suppression by convergence.** `lastPushedFields` records what the reliable channel already
///   holds; after applying a peer's keys we mark them pushed, so the local didSets an apply fires never
///   echo identical state back. Each side compares only against its *own* payload form, so structural
///   asymmetries (the watch never sends `travelingMode`) can't cause endless re-send ping-pong.
/// - **Reliable channel.** `updateApplicationContext` (always delivered, latest-state-wins; safe here
///   because every payload carries the full field map) plus an immediate `sendMessage` fast path when
///   reachable; duplicates are harmless because of the per-key recency check.
/// - **Clock-skew fencing.** A field stamped absurdly far in our future (mis-set peer clock) is skipped,
///   and local stamps are derived from `max(now, held stamp.nextUp)` with a clamped seed, so timestamps
///   can never run away into the future and freeze out legitimate edits.
/// - **Legacy interop.** A payload from a peer still on the whole-snapshot build (its single timestamp
///   applied to every key) merges through the same per-key gate, seeded from the old protocol's persisted
///   recency watermark, so a stale legacy peer is rejected exactly as it was before. Outgoing payloads
///   still mirror the legacy fields so an un-updated peer keeps receiving.
///
/// All sync bookkeeping is read and mutated only on the main thread (main queue hops + `@MainActor`
/// tasks), so the WCSession delegate callbacks (background queue) and the debounced sender never race.
final class WatchConnectivityManager: NSObject, WCSessionDelegate {
    static let shared = WatchConnectivityManager()

    private let session = WCSession.default
    private var cancellables = Set<AnyCancellable>()

    /// Local persistent store (per-device; app groups don't sync across devices). Persisting the sync
    /// bookkeeping is what prevents a stale `receivedApplicationContext` from being re-applied over a
    /// newer local change on relaunch - the "change a setting, reopen, it reverts" bug.
    private let store: UserDefaults
    private static let fieldsKey = "watchSync.fieldStamps"
    private static let pushedKey = "watchSync.pushedFieldStamps"
    // Previous protocol's persisted watermark - read once to seed the per-key stamps, so a not-yet-updated
    // peer's whole-snapshot payloads face the same recency gate they always did.
    private static let legacyTimestampKey = "watchSync.knownTimestamp"
    private static let legacyRankKey = "watchSync.knownRank"
    /// The build that last looked for newly synced keys (`seedingNewKeys`).
    private static let seededBuildKey = "watchSync.seededBuild"

    /// How far ahead of our own clock an incoming stamp may be before we treat it as a bogus (mis-set)
    /// peer clock and skip that field. Paired devices stay within seconds of each other; a full hour of
    /// slack never trips in practice but stops a wildly-wrong clock from pinning a key into the future.
    private static let maxClockSkew: TimeInterval = 60 * 60

    /// One synced setting's state: the newest write we know of for that key.
    /// `t` is wall-clock seconds since 1970; `r` is the originating device's rank (iPhone 1, watch 0),
    /// used only to break an exact-same-instant tie. Kept as a Double because `Int` is 32-bit on some
    /// watchOS targets, where a millisecond timestamp would overflow.
    private struct Field {
        var t: Double
        var r: Int
        var v: Any

        var plist: [String: Any] { ["t": t, "r": r, "v": v] }

        init(t: Double, r: Int, v: Any) {
            self.t = t
            self.r = r
            self.v = v
        }

        init?(plist: Any) {
            guard let dict = plist as? [String: Any],
                  let t = (dict["t"] as? NSNumber)?.doubleValue, t.isFinite,
                  let r = (dict["r"] as? NSNumber)?.intValue,
                  let v = dict["v"] else { return nil }
            self.t = t
            self.r = r
            self.v = v
        }

        func isNewer(than other: Field?) -> Bool {
            guard let other else { return true }
            return t > other.t || (t == other.t && r > other.r)
        }
    }

    /// The newest stamp+value we know for each synced key, whether it originated here or on the peer.
    /// This is the merge state of the LWW map; persisted so a relaunch can't forget and re-accept an
    /// already-superseded payload, or fresh-stamp a value the peer legitimately overwrote.
    private var fields: [String: Field]

    /// What the reliable channel (or a converged apply) already holds, in *this device's own payload
    /// form*. The no-op guard compares the next candidate payload against this - never against the
    /// peer's differently-shaped payload - which is what keeps structural asymmetries from re-triggering
    /// sends forever.
    private var lastPushedFields: [String: Field]

    #if os(iOS)
    private let deviceRank = 1   // iPhone wins exact-tie stamps
    #else
    private let deviceRank = 0
    #endif

    private override init() {
        // Let `Settings` run its startup migrations first; the seed snapshot below must see their results.
        _ = Settings.shared.isReadyForUI

        let store = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName) ?? .standard
        self.store = store

        let seededThisLaunch: Bool
        if let data = store.data(forKey: Self.fieldsKey), let saved = Self.decodeFields(data) {
            let known = Self.seedingNewKeys(in: saved, store: store)
            self.fields = known
            self.lastPushedFields = store.data(forKey: Self.pushedKey).flatMap(Self.decodeFields) ?? [:]
            seededThisLaunch = known.count != saved.count
        } else {
            // First run on the per-key protocol (fresh install, or migration from the whole-snapshot
            // build): stamp every currently-held setting at the old protocol's recency watermark - clamped
            // to now so a watermark a past bug pinned into the future can't poison every seed - falling
            // back to 0 with this device's rank, so any real edit made after this moment outranks the seed
            // and the iPhone's rank resolves a fresh-install seed-vs-seed tie.
            let legacyT = min(store.double(forKey: Self.legacyTimestampKey), Date().timeIntervalSince1970)
            let seedT = max(legacyT, 0)
            #if os(iOS)
            let seedR = seedT > 0 ? store.integer(forKey: Self.legacyRankKey) : 1
            #else
            let seedR = seedT > 0 ? store.integer(forKey: Self.legacyRankKey) : 0
            #endif
            var seeded: [String: Field] = [:]
            for (key, value) in Settings.shared.watchSyncSnapshot() {
                seeded[key] = Field(t: seedT, r: seedR, v: value)
            }
            self.fields = seeded
            // Empty on purpose: the first activation compares the candidate payload against nothing and
            // pushes the full field map, so a peer that has never heard from this build gets everything.
            self.lastPushedFields = [:]
            seededThisLaunch = true
        }

        super.init()
        // Only a freshly seeded state needs writing: the decoded one IS what is on disk, and re-encoding
        // both maps into two plist writes through cfprefsd on every launch bought nothing.
        if seededThisLaunch { persistState() }
        guard WCSession.isSupported() else { return }

        session.delegate = self
        session.activate()

        // Push any pending local change shortly after a settings edit (debounced to batch rapid edits).
        // Hand-rolled rather than Combine's `debounce` so the window can stretch on the reduced tier:
        // 400 ms normally, 2 s under Low Power Mode - the 122-key snapshot diff is not worth running
        // on a throttled CPU after every publish.
        Settings.shared.objectWillChange
            .sink { [weak self] in self?.scheduleSnapshotPush() }
            .store(in: &cancellables)
        #if os(watchOS)
        // A surah read or played on the wrist: the watch's activity days ride in the next context
        // (`Settings.watchActivityKey`), so the phone's streak counts them.
        // The first at once, then once a minute at most (2026-12-26): every tasbih tap on the wrist sent the
        // whole map and woke the iPhone app. Leaving the Watch app still sends what is left (`flushPendingSync`).
        NotificationCenter.default.publisher(for: ActivityLog.didChangeNotification)
            .throttle(for: .seconds(60), scheduler: DispatchQueue.main, latest: true)
            .sink { [weak self] _ in self?.scheduleSnapshotPush() }
            .store(in: &cancellables)
        #endif
    }

    /// A setting synced for the first time starts at zero on both devices, so the iPhone's rank settles it
    /// (2026-12-26). Left out of the saved map it was stamped with the moment the app was opened, and a switch
    /// once tapped on the Watch, where it did nothing, undid the iPhone's own choice. Looked at once per build.
    private static func seedingNewKeys(in saved: [String: Field], store: UserDefaults) -> [String: Field] {
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        guard store.string(forKey: seededBuildKey) != build else { return saved }
        store.set(build, forKey: seededBuildKey)
        #if os(iOS)
        let rank = 1
        #else
        let rank = 0
        #endif
        var known = saved
        for (key, value) in Settings.shared.watchSyncSnapshot() where known[key] == nil && key != Settings.watchActivityKey {
            known[key] = Field(t: 0, r: rank, v: value)
        }
        return known
    }

    private var pendingSnapshotPush: DispatchWorkItem?

    private func scheduleSnapshotPush() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.scheduleSnapshotPush() }
            return
        }
        pendingSnapshotPush?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.pendingSnapshotPush = nil
            self?.sendSnapshotIfChanged()
        }
        pendingSnapshotPush = work
        let delay: TimeInterval = PerformanceProfile.shared.isSavingPower ? 2.0 : 0.4
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // MARK: - Persistence

    private func persistState() {
        store.set(Self.encodeFields(fields), forKey: Self.fieldsKey)
        store.set(Self.encodeFields(lastPushedFields), forKey: Self.pushedKey)
    }

    private static func encodeFields(_ map: [String: Field]) -> Data {
        let plist = map.mapValues { $0.plist }
        return (try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)) ?? Data()
    }

    private static func decodeFields(_ data: Data) -> [String: Field]? {
        guard !data.isEmpty,
              let raw = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any]
        else { return nil }
        var out: [String: Field] = [:]
        for (key, value) in raw {
            if let field = Field(plist: value) { out[key] = field }
        }
        return out
    }

    /// Plist-value equality (numbers, strings, bools, arrays, dicts - everything a snapshot can carry).
    private static func plistEqual(_ a: Any, _ b: Any) -> Bool {
        (a as? NSObject)?.isEqual(b) ?? false
    }

    private static func fieldMapsEqual(_ a: [String: Field], _ b: [String: Field]) -> Bool {
        guard a.count == b.count else { return false }
        for (key, fa) in a {
            guard let fb = b[key], fa.t == fb.t, fa.r == fb.r, plistEqual(fa.v, fb.v) else { return false }
        }
        return true
    }

    // MARK: - Sending

    /// Sends any pending local change immediately, bypassing the debounce. Call when the app is about to be
    /// backgrounded so a just-made change isn't lost if the app is suspended before the debounce fires.
    @MainActor func flushPendingSync() {
        sendSnapshotIfChanged()
    }

    /// Main thread only (all callers hop there). Fresh-stamps exactly the keys whose value changed since
    /// the last send/apply, then pushes the full field map if it differs from what the channel holds.
    private func sendSnapshotIfChanged() {
        guard session.activationState == .activated else { return }
        #if os(iOS)
        // No watch, no work: without this, every debounced publish on a phone that has never paired a
        // watch still built and diffed the 122-key snapshot.
        guard session.isPaired, session.isWatchAppInstalled else { return }
        #else
        // The same on the watch: without the phone app there is no counterpart, `updateApplicationContext`
        // throws, nothing is ever recorded as pushed, and every change rebuilt the snapshot, failed and
        // wrote two plist blobs (Quality Guide P12).
        guard session.isCompanionAppInstalled else { return }
        #endif

        let snapshot = Settings.shared.watchSyncSnapshot()
        let now = Date().timeIntervalSince1970

        // A key whose value still matches the merge state keeps its existing stamp - possibly the peer's.
        // Only a genuinely new local value gets a fresh stamp, nudged past the held one if the clock
        // hasn't advanced (rapid successive edits, or a backward clock correction), so the new value is
        // strictly newer than anything either device has seen for that key.
        var stampsChanged = false
        for (key, value) in snapshot {
            if let held = fields[key], Self.plistEqual(held.v, value) { continue }
            let base = fields[key]?.t ?? 0
            fields[key] = Field(t: max(now, base.nextUp), r: deviceRank, v: value)
            stampsChanged = true
        }

        // The payload carries only keys present in this device's snapshot: a key this device doesn't hold
        // (or deliberately excludes, like `travelingMode` on the watch) is "no opinion", never a delete.
        var candidate: [String: Field] = [:]
        for key in snapshot.keys {
            if let field = fields[key] { candidate[key] = field }
        }

        // Nothing to push and nothing to persist: a fresh stamp always makes the candidate differ from
        // what was last pushed, so reaching here means the stamping loop touched nothing - this is the
        // common no-op path (every debounced `objectWillChange`, e.g. a routine prayer fetch) and must
        // stay free of UserDefaults writes.
        guard !Self.fieldMapsEqual(candidate, lastPushedFields) else { return }

        var outFields: [String: Any] = [:]
        var legacySettings: [String: Any] = [:]
        // The fast path below carries only what changed since the last accepted push: the reliable
        // channel already holds the full map, and re-sending all 122 keys (plus the legacy mirror) in
        // the message doubled every edit's radio payload for a peer that merges per key anyway.
        var deltaFields: [String: Any] = [:]
        var maxT = 0.0
        for (key, field) in candidate {
            outFields[key] = field.plist
            legacySettings[key] = field.v
            maxT = max(maxT, field.t)
            if let pushed = lastPushedFields[key], pushed.t == field.t, pushed.r == field.r, Self.plistEqual(pushed.v, field.v) {
                continue
            }
            deltaFields[key] = field.plist
        }
        let payload: [String: Any] = [
            "fields": outFields,
            // Legacy mirror so a peer still on the whole-snapshot build keeps receiving; it applies these
            // with its old single-timestamp gate.
            "timestamp": maxT, "rank": deviceRank, "settings": legacySettings,
        ]

        var pushed = false
        do {
            try session.updateApplicationContext(payload)
            // Recorded only AFTER the reliable channel accepted the payload; a failed write leaves the
            // candidate ≠ lastPushed, so the next trigger (settings change, background flush, reachability
            // change, activation) simply rebuilds and retries it.
            lastPushedFields = candidate
            pushed = true
        } catch {
            logger.debug("WC updateApplicationContext error: \(error)")
        }
        // Written only when something it holds moved: a failing retry changes neither map (P12).
        if stampsChanged || pushed { persistState() }

        // Skipped on the reduced tier (Low Power Mode, thermal): the context alone reaches the peer on its
        // next activation, and the message is only the "peer is open right now" fast path.
        if session.isReachable, !deltaFields.isEmpty, !PerformanceProfile.shared.isSavingPower {
            // A peer on the whole-snapshot build ignores a message without `settings`; it still gets the
            // full payload through the application context above.
            session.sendMessage(["fields": deltaFields], replyHandler: nil) { err in
                // No bookkeeping involvement: applicationContext (above) is the reliable channel and has
                // this payload queued; the message is only the fast path for a peer that is open right now.
                logger.debug("WC sendMessage error: \(err.localizedDescription)")
            }
        }
    }

    // MARK: - Receiving

    /// Main thread only (all callers hop there). Merges an incoming payload key-by-key, applies the keys
    /// that won their recency check, and only then - in the same main-actor pass - commits the stamps and
    /// echo-guard state, so an interrupted apply can never strand bookkeeping ahead of reality.
    private func processIncoming(_ payload: [String: Any], thenPushLocal: Bool = false) {
        var incoming: [String: Field] = [:]
        if let rawFields = payload["fields"] as? [String: Any] {
            for (key, raw) in rawFields {
                if let field = Field(plist: raw) { incoming[key] = field }
            }
        } else if let ts = (payload["timestamp"] as? NSNumber)?.doubleValue, ts.isFinite,
                  let rank = (payload["rank"] as? NSNumber)?.intValue,
                  let legacy = payload["settings"] as? [String: Any] {
            // Peer still on the whole-snapshot protocol: every key shares the payload's single stamp.
            for (key, value) in legacy { incoming[key] = Field(t: ts, r: rank, v: value) }
        }

        guard !incoming.isEmpty else {
            if thenPushLocal { sendSnapshotIfChanged() }
            return
        }

        Task { @MainActor in
            let horizon = Date().timeIntervalSince1970 + Self.maxClockSkew
            var accepted: [String: Field] = [:]
            var winners: [String: Any] = [:]
            for (key, field) in incoming {
                #if os(iOS)
                // The phone-authoritative keys sync ONE WAY (phone -> watch). Drop them at the merge layer
                // - not even their stamps are adopted - so a peer that still sends them (an older watch
                // build, or a watch-side manual flip) can never influence the phone's state or its recency
                // record. See `Settings.phoneAuthoritativeSyncKeys`.
                if Settings.phoneAuthoritativeSyncKeys.contains(key) { continue }
                #endif
                // Skip a stamp absurdly far in our future (mis-set peer clock) so it can't pin this key
                // ahead and freeze out our own legitimately-newer edits.
                guard field.t <= horizon else { continue }
                guard field.isNewer(than: self.fields[key]) else { continue }
                accepted[key] = field
                winners[key] = field.v
            }

            if !accepted.isEmpty {
                Settings.shared.applyWatchSyncSnapshot(winners)

                // Commit bookkeeping from what actually stuck: value from our own post-apply snapshot
                // (so a key the apply rejected can't be resurrected under the peer's stamp), and the
                // echo guard only for keys our own payload form carries.
                let post = Settings.shared.watchSyncSnapshot()
                for (key, var field) in accepted {
                    if let actual = post[key] { field.v = actual }
                    self.fields[key] = field
                    if post[key] != nil { self.lastPushedFields[key] = field }
                }
                self.persistState()
            }

            if thenPushLocal { self.sendSnapshotIfChanged() }
        }
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error { logger.debug("WC activation failed: \(error)") }
        logger.debug("WC activation → \(activationState.rawValue)")

        // Merge any context that arrived while we were inactive (each key rejected unless strictly newer
        // than what we already hold), then push any local change that wasn't sent before - between them,
        // the latest value of every individual setting wins and both devices converge regardless of who
        // was open when. Hop to main first: this delegate runs on a background queue, and all sync
        // bookkeeping must be touched only there.
        if activationState == .activated {
            let pending = session.receivedApplicationContext
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if pending.isEmpty {
                    self.sendSnapshotIfChanged()
                } else {
                    self.processIncoming(pending, thenPushLocal: true)
                }
            }
        }

        #if os(watchOS)
        // Now that we know whether the iPhone app is installed, (re)schedule prayer notifications on
        // the watch if it needs to handle them itself. `notification: true` is load-bearing: the launch
        // fetch usually ran (and was dropped by the ownership guard) BEFORE activation resolved, so by
        // now the prayers are fresh and a plain fetch would find nothing to do - `needsFetch == false`,
        // no scheduling pass, and a standalone watch got ZERO adhans until the next day-rollover fetch.
        // The forced notification pass also re-runs the paired-watch stale-schedule wipe.
        if activationState == .activated {
            Task { @MainActor in
                Settings.shared.fetchPrayerTimes(notification: true)
            }
        }
        #endif
    }

    #if os(watchOS)
    /// The iPhone app was installed or deleted: who rings the adhan has changed
    /// (`shouldScheduleNotificationsLocally`), and nothing asked again until the Watch app's next fresh
    /// launch. A Watch used alone went on ringing beside the new phone app, and a paired one stayed
    /// silent after the phone app was deleted (2026-12-26).
    func sessionCompanionAppInstalledDidChange(_ session: WCSession) {
        Task { @MainActor in
            Settings.shared.fetchPrayerTimes(notification: true)
        }
    }
    #endif

    /// The peer just came within reach (its app opened, Bluetooth reconnected). Everything already synced
    /// is a guarded no-op; what this actually delivers is the retry for a change whose reliable send failed
    /// (see the rollback in `sendSnapshotIfChanged`) - that change would otherwise wait for the next
    /// unrelated edit.
    func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        DispatchQueue.main.async { [weak self] in
            self?.sendSnapshotIfChanged()
        }
    }

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    /// A watch was paired or the watch app was just installed. That watch has never seen our settings, and
    /// the push guard can't know that - it only remembers what we last handed the session. Clearing it
    /// forces a full field-map push (with the *existing* stamps - nothing was edited, so nothing is
    /// re-stamped) so the new watch starts from the phone's config instead of its own defaults.
    func sessionWatchStateDidChange(_ session: WCSession) {
        guard session.isPaired, session.isWatchAppInstalled else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lastPushedFields = [:]
            // Persist the cleared guard NOW: if the send below can't run (session mid-reactivation for the
            // new watch) and the app dies before the next successful push, a stale persisted guard would
            // otherwise suppress the full push the new watch is owed.
            self.persistState()
            self.sendSnapshotIfChanged()
        }
    }
    #endif

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        DispatchQueue.main.async { self.processIncoming(message) }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        DispatchQueue.main.async { self.processIncoming(applicationContext) }
    }
}

// MARK: - Settings snapshot for Watch ⇄ iPhone sync
//
// Lives with the WatchConnectivity code (its only caller) rather than in SettingsAdhan, because the synced
// set is cross-cutting - appearance + prayer/adhan + Quran + tajweed + sharing - not Adhan-specific.
extension Settings {

    /// `@AppStorage` (UserDefaults.standard) keys that are safe to mirror between iPhone and Watch.
    /// Deliberately excludes device-sensed / transient / large state (location, prayer caches, auto-detected
    /// calculation, reading position, day-specific flags) so syncing can never clobber per-device data.
    // Grouped by app domain like Settings' sections - when copied into a companion app, delete the
    // domains it doesn't ship ([Shared] stays).
    static let watchSyncedAppStorageKeys: [String] = prayerOffsetKeys + [
        // [Shared] Appearance & general
        "colorSchemeString", "defaultView", "hapticOn",
        // The one Advanced switch left (Prayer Calculation's) is not on the watch, so only the legacy single
        // key travels, for an older build on either side.
        "advancedSettings",
        // [Al-Adhan] Prayer / notifications
        // The custom-method angles travel WITH the method label (`prayerCalculation` syncs above):
        // without them a watch receiving "Custom Angles" computed with the 18/17 defaults forever.
        "customFajrAngle", "customIshaAngle",
        // Allow Notifications, the master switch over every kind below: it syncs like the per-prayer
        // switches it governs. Never written raw on arrival; `applyWatchSyncSnapshot` runs its setter.
        "notificationsEnabled",
        "calculationAutomatic", "switchHijriDateAtMaghrib", "dateNotifications", "dateNotificationsDayBefore",
        // What a notification says. The phone writes them, so a choice made on the Watch has to reach it: these
        // three switches and the day before's did nothing there (2026-12-26).
        "prayerNotificationEnglishNames", "prayerNotificationEndTimes", "prayerNotificationIshaEndsAtFajr",
        "naggingMode", "naggingStartOffset", "adhanNotificationSound", "showPrayerInfo",
        // The nagging options (2026-09-20). Not `naggingPausedUntil`: a pause is a moment, not a
        // preference, and a paired watch schedules nothing for it to silence.
        "naggingInterval", "naggingLastCalls", "naggingPerDeadlineStart", "naggingDeadlineStarts",
        "naggingFollowUpMinutes", "naggingSound", "naggingLoudLastCall", "naggingAyahInLastCall",
        "shortAdhanFajr", "shortAdhanDhuhr", "shortAdhanAsr", "shortAdhanMaghrib", "shortAdhanIsha",
        "adhanSoundFajr", "adhanSoundDhuhr", "adhanSoundAsr", "adhanSoundMaghrib", "adhanSoundIsha",
        "notificationFajr", "notificationSunrise", "notificationDhuhr", "notificationAsr",
        "notificationMaghrib", "notificationIsha", "notificationDuha", "notificationIslamicMidnight",
        "notificationLastThird", "showDuha", "showIslamicMidnight", "showLastThird",
        // "Include Optional Prayers in Widgets" reaches the complications too (Abu, 2026-12-07). The raw
        // write skips its didSet; `remirrorAppGroupPreferences` after the apply hands the complication
        // the names it counts to (`widgetOptionalPrayerNames`).
        "nextIncludesOptionalPrayers",
        // The clock every time is written on. Raw writes too, mirrored by the same call.
        "clockHours", "clockShowsPeriod",
        "naggingFajr", "naggingSunrise", "naggingDhuhr", "naggingAsr", "naggingMaghrib", "naggingIsha",
        "naggingDuha", "naggingIslamicMidnight", "naggingLastThird",
        "preNotificationFajr", "preNotificationSunrise", "preNotificationDhuhr", "preNotificationAsr",
        "preNotificationMaghrib", "preNotificationIsha", "preNotificationDuha",
        "preNotificationIslamicMidnight", "preNotificationLastThird",
        // The sky palette: editable on the phone only, but the watch complications paint with it too.
        "skyGradients",
        // [Al-Quran] Quran display
        "showArabicText", "showTransliteration", "showEnglishSaheeh", "showEnglishMustafa",
        // The translation in another language and the voice that reads one: the choices alone. Each device
        // fetches the chosen text for itself (`QuranTranslationStore.prepare`).
        "quranTranslationID", "translationVoiceID", "translationVoiceArabicFirst",
        "cleanArabicText", "hideHadithTashkeel", "hideIslamTashkeel", "quranicSukoon", "quranicMadd",
        "removeArabicDots", "beginnerMode", "highlightAllahNames",
        "useFontArabic", "THEfontArabic", "fontArabicSize", "englishFontSize",
        // The face of the hadith, the duas and the dhikr, phone to watch alone (2026-12-15).
        "islamArabicFontFace",
        "showTajweedColors", "reciter", "reciterId", "reciteType", "displayQiraah",
        "showOtherQiraatReciters",
        // (Not "quranPageMode" or "mushafPageLanguage": the watch has no page reader, and a synced
        // page mode broke its jump back to the playing ayah. Quality Guide P13.)
        "quranGridMode", "showFullSurahRow", "showMuqattaatHelper",
        "showPageJuzDividers", "searchForSurahs", "showBookmarks", "showFavorites",
        "saveLastReadAyah", "saveLastListenedSurah", "saveLastListenedAyah", "showAyahOfTheDay",
        // [Al-Quran] Tajweed categories
        "showTajweedTafkhim", "showTajweedQalqalah", "showTajweedLamShamsiyah", "showTajweedBareNuunMeem",
        "showTajweedIdghamBiGhunnahHeavy", "showTajweedGeneralGhunnah", "showTajweedIkhfaa",
        "showTajweedIqlab", "showTajweedIdghamBilaGhunnah", "showTajweedHamzatWaslSilent",
        "showTajweedSukoonJazm", "showTajweedMaddNatural2", "showTajweedMaddNaturalMiniature",
        "showTajweedMaddSeparated", "showTajweedMaddConnected", "showTajweedMaddNecessary6",
        "showTajweedMadd246",
        // The reader's custom rule colors (phone-only editor, the legend's long-description cards):
        // the watch paints the same rules, so it wears the same colors.
        "tajweedCustomColors",
        // Sharing / copy
        "shareShowAyahInformation", "shareShowSurahInformation",
        "copyAyahArabic", "copyAyahTransliteration", "copyAyahEnglishSaheeh", "copyAyahEnglishMustafa",
    ]

    /// Settings the **iPhone alone** may assert: they still travel phone -> watch, but a watch's copy is
    /// never transmitted and is dropped at the phone's merge layer if an older build sends it anyway.
    ///
    /// The face of the Islam tab's Arabic (`islamArabicFontFace`) is here because the watch has no picker of
    /// faces to choose one with. The other three are values a device DERIVES from where it is, rather than
    /// values the user typed in - which is what makes them different from every other synced key. Two devices deriving the same thing from
    /// two slightly different fixes disagree, and the disagreement round-trips forever:
    /// - `travelingMode`: the watch seeds its own home location, so its verdict differs from the phone's and
    ///   flips the just-synced value straight back (the original bug this rule was written for).
    /// - `prayerCalculation` + `calculationAutomatic`: the watch geocodes its own position and runs its own
    ///   region detection, so it re-asserts its own method over the user's Confirm/Override - and echoes
    ///   `calculationAutomatic = true` back over a phone that just turned it off, re-arming the detection
    ///   that raises the "Calculation Method Changed" card. Same failure, same rule.
    ///
    /// The phone runs the detection and syncs the RESULT; a paired watch consumes it and skips its own check
    /// (`ownsTravelingModeAutoCheck` / `ownsAutomaticCalculationCheck`). A standalone watch has no peer to
    /// receive from, keeps both checks, and is unaffected by this list.
    static let phoneAuthoritativeSyncKeys: Set<String> = Set(
        appGroupPreferences.filter { $0.watch == .phoneToWatch }.map(\.key) + ["calculationAutomatic", "islamArabicFontFace"]
    )

    /// The watch's activity days (`ActivityLog.mirrorPayload`): sent by the watch alone, merged by
    /// the phone alone (`ActivityLog.mergeWatchDays`), never a setting. One way, watch -> phone.
    static let watchActivityKey = "watchActivityDays"

    /// When the prayer tracker's pause began, or 0 while it is not paused: sent by the phone alone, taken by the watch
    /// alone (`applyTrackerPause`), so the Rakah Counter there asks about no prayer meanwhile. Always sent: the watch
    /// has no switch of its own, and a phone that left it out could never say that the pause is over.
    static let trackerPauseKey = "trackerPausedSince"

    /// A snapshot of the synced settings, containing **only keys this device has actually set**. A value
    /// the user never touched is absent from its backing store, so it is left out - and the receiver only
    /// writes keys that are present. That is the core safeguard against the "everything reset" bug: a
    /// freshly-installed (or never-configured) device cannot broadcast its defaults over an established
    /// peer, because it transmits nothing for settings it doesn't hold.
    func watchSyncSnapshot() -> [String: Any] {
        var dict: [String: Any] = [:]

        // Core @Published settings live in the app-group store (`Settings.appGroupPreferences`, the one
        // table the reset, the restore and the backup read too). Transmit one only if it was *chosen* -
        // the mere existence of the key isn't enough, because a process that assigns a default creates
        // the key too. See `Settings.explicitlySetKeys`.
        //
        // The table's `watch` column: `.never` is `customBackgroundColorHex`, which does NOT sync in
        // either direction (the reading themes are phone-only looks; on the watch a themed flat row
        // color erased the native rounded section cards and painted the whole ground gray). The
        // `.phoneToWatch` keys sync ONE WAY, value only: the phone is the sole authority - it owns the
        // home location and runs every auto-check. A watch-side flip stays on the watch (its snapshot
        // simply never carries the key), so the watch can never overwrite the phone's state. See
        // `phoneAuthoritativeSyncKeys`.
        //
        // `prayerCalculation` used to be sent only when `calculationAutomatic` was OFF, because both devices
        // ran the detection and the gate was the only thing damping the resulting loop. Now that a paired
        // watch doesn't run it at all (`ownsAutomaticCalculationCheck`), the gate has to go: with the watch
        // no longer deriving a method, withholding the phone's automatic one would leave a paired watch
        // computing its prayer times from whatever method it happened to be holding.
        let chosen = explicitlySetKeys
        for preference in Self.appGroupPreferences where preference.watch != .never && chosen.contains(preference.key) {
            #if os(watchOS)
            if preference.watch == .phoneToWatch { continue }
            #endif
            dict[preference.key] = preference.current(self)
        }
        #if os(watchOS)
        // The wrist's own reading and listening days, for the phone's streak (decision C of the
        // Tilawa Guide). Absent while the watch has nothing to report: "no opinion", never a delete.
        let activity = ActivityLog.shared.mirrorPayload()
        if !activity.isEmpty { dict[Self.watchActivityKey] = activity }
        #if HAS_ADHAN
        // A yes to the Rakah Counter's "Did you pray Dhuhr?", for the phone's tracker
        // (RakahTrackerLink.swift). The same rule: absent until there is one.
        let rakahAnswers = RakahWatchAnswers.payload
        if !rakahAnswers.isEmpty { dict[Self.watchRakahAnswersKey] = rakahAnswers }
        #endif
        #elseif HAS_ADHAN
        // The stamp as it is kept: it names a date in any time zone (`pauseStamp`).
        dict[Self.trackerPauseKey] = mensesPauseActive ? (mensesPauseStartStamp > 0 ? mensesPauseStartStamp : Self.pauseStamp(for: Date())) : 0
        #endif

        // @AppStorage settings - likewise only keys that have been explicitly written.
        let store = UserDefaults.standard
        for key in Self.watchSyncedAppStorageKeys where store.object(forKey: key) != nil {
            #if os(watchOS)
            // A watch never asserts these; it only receives them.
            if Self.phoneAuthoritativeSyncKeys.contains(key) { continue }
            #endif
            dict[key] = store.object(forKey: key)
        }

        // The reading themes (Sepia/Gray/Custom) are phone-only: the watch has no themed row/ground
        // rendering (see the `customBackgroundColorHex` note above), so it receives only the BASE
        // scheme the theme sits on. Sanitized at send AND at the watch's apply, so an older peer
        // build on either side can't smuggle a theme string across.
        if let scheme = dict["colorSchemeString"] as? String {
            dict["colorSchemeString"] = Self.baseColorScheme(scheme, customHex: customBackgroundColorHex)
        }
        // A BETA riwayah's text exists on the phone only (BetaQiraatStore is iOS-only): the watch would
        // show Hafs under "Current Riwayah: Hisham". It is sent as Hafs, sanitized at send AND at the
        // watch's apply, the reading themes' pattern (Quality Guide A8).
        if let tag = dict["displayQiraah"] as? String, Settings.Riwayah.isBeta(tag) {
            dict["displayQiraah"] = Settings.Riwayah.hafsTag
        }
        return dict
    }

    /// Apply settings received from the paired device - the manager passes only the keys that won their
    /// per-key recency check. Only keys actually present are written, via the real setters (so persistence
    /// + side effects fire correctly), then a single recompute/refresh - and only if something actually
    /// changed. A payload that changes nothing must be a complete no-op: the force-fetch it used to run
    /// unconditionally rescheduled notifications and re-ran the travel/calculation auto-checks every time
    /// the watch was merely opened, which is where the phantom phone notifications came from.
    @MainActor
    func applyWatchSyncSnapshot(_ dict: [String: Any]) {
        var changed = false
        /// The keys the raw write below replaced.
        var written: Set<String> = []

        // The app-group preferences, through their setters (`assign` refuses a wrong type and a
        // value already held). `.never` (`customBackgroundColorHex`) is never applied - reading
        // themes are phone-only (see `watchSyncSnapshot`); an older peer build may still send it, and
        // it must not land here. `.phoneToWatch`: the watch adopts the phone's travelingMode and
        // prayerCalculation; the phone ignores both keys entirely (an older watch build may still send
        // them - they must not win). The recompute below runs with auto-checks off, so receiving a
        // method can't make this device immediately re-detect and argue with it.
        for preference in Self.appGroupPreferences where preference.watch != .never {
            #if os(iOS)
            if preference.watch == .phoneToWatch { continue }
            #endif
            if let value = dict[preference.key], preference.assign(self, value) { changed = true }
        }

        #if os(iOS)
        // The watch's activity days: merged into the log, not a setting, so they never mark `changed`
        // (no prayer refetch for a surah read on the wrist).
        if let activity = dict[Self.watchActivityKey] as? [String: [String: Int]] {
            ActivityLog.shared.mergeWatchDays(activity)
        }
        #if HAS_ADHAN
        // The watch's answers to the Rakah Counter's question: marks in the tracker, each taken once
        // (`applyWatchRakahAnswers`). The tracker's own write refreshes what shows it.
        if let answers = dict[Self.watchRakahAnswersKey] {
            applyWatchRakahAnswers(answers)
        }
        #endif
        #elseif HAS_ADHAN
        applyTrackerPause(dict[Self.trackerPauseKey])
        #endif

        let store = UserDefaults.standard
        #if os(watchOS)
        // A page mode an older build synced here: the watch has no page reader (P13).
        for key in ["quranPageMode", "mushafPageLanguage"] where store.object(forKey: key) != nil {
            store.removeObject(forKey: key)
        }
        #endif
        #if HAS_QURAN
        // The riwayah is about to be replaced by a raw write: the bookmarks here keep the count they were made in.
        if let riwayah = dict["displayQiraah"] as? String, riwayah != displayQiraah { settleBookmarkCounts(displayQiraah) }
        // And where the reader left off and the reading history follow their words to the new count, as they do
        // when the riwayah is picked on this device: the raw write below skips the setter that says so, and
        // Last Read 2:255 read in Hafs then opened Warsh two ayahs further on (2026-12-25).
        let riwayahBefore = displayQiraah
        #endif
        for key in Self.watchSyncedAppStorageKeys {
            #if os(iOS)
            // Phone-authoritative: normally already dropped at the merge layer, but the apply must refuse
            // them on its own too - it is the only thing standing between a stray payload and the user's
            // explicit choice.
            if Self.phoneAuthoritativeSyncKeys.contains(key) { continue }
            #endif
            // Through its setter after this loop, never a raw write (see below).
            if key == "notificationsEnabled" { continue }
            guard let rawIncoming = dict[key] else { continue }
            #if os(watchOS)
            // Reading themes never land on the watch: an older phone build may still send "sepia"/
            // "gray"/"custom" - reduce it to the base scheme here (see `watchSyncSnapshot`).
            let incoming: Any = {
                if key == "colorSchemeString", let scheme = rawIncoming as? String {
                    return Settings.baseColorScheme(scheme, customHex: customBackgroundColorHex)
                }
                // No beta text on the watch (see `watchSyncSnapshot`).
                if key == "displayQiraah", let tag = rawIncoming as? String, Settings.Riwayah.isBeta(tag) {
                    return Settings.Riwayah.hafsTag
                }
                return rawIncoming
            }()
            #else
            let incoming = rawIncoming
            #endif
            let current = store.object(forKey: key)
            // NSObject equality covers every plist type the snapshot can carry (numbers, strings, arrays, dicts).
            if let current = current as? NSObject, let incoming = incoming as? NSObject, current == incoming { continue }
            // The raw write tells no slice, and since the slices refactor no view observes `Settings`
            // itself, so the owning slice publishes here (what a `@Setting` setter does after its write)
            // or an open page keeps showing the value the peer just replaced.
            store.set(incoming, forKey: key)
            SettingsSlices.willChange(key)
            written.insert(key)
            changed = true
        }

        // Several synced keys live in standard defaults but are mirrored into the App Group for the
        // widget/complication providers (the Hijri switch, the sky palette, the six manual prayer
        // offsets, the custom Fajr/Isha angles...). The raw store.set above bypasses each didSet, so
        // the mirrors are refreshed here, all of them: on the watch this sync IS the write path, and
        // without it the complication recomputes prayer times with offsets of 0. The list is
        // `Settings.appGroupMirroredStorageKeys`; this block used to name eight of them by hand and
        // missed the two custom angles, which the watch does receive.
        remirrorAppGroupPreferences()
        #if HAS_QURAN
        // The raw write above published nothing yet, so the remembered answer to "which riwayah is
        // on screen" is still the old one, and the listener carrying Last Read and the history to
        // the new count asked it: old to old, nothing moved (2026-12-25). Forgotten first.
        clearRenderMemos()
        announceNumbering(from: riwayahBefore)
        #endif
        #if os(iOS)
        // The raw write runs no `didSet`, so what a change made on this phone does next is done here. A
        // Quran font picked on the Watch left the hadiths, duas and names in the old font under a Same
        // Font Everywhere switch that was on, and the vowel-mark switches left the reminders already
        // waiting in the old writing, until the next launch (2026-12-26).
        if written.contains("THEfontArabic") { shareQuranFont() }
        if !written.isDisjoint(with: ["cleanArabicText", "hideIslamTashkeel", "quranicSukoon", "quranicMadd"]) {
            tashkeelDidChange()
        }
        #endif

        // Allow Notifications goes through its setter, so the receiving device does exactly what a flip
        // on it does (`notificationsEnabledDidChange`): off supersedes a queued pass and clears pending and
        // delivered requests; on reschedules and posts `notificationsEnabledDidChangeNotification`, which
        // re-arms the phone's reminders and planner; either way the AdhanSettings slice publishes, so an
        // open Notification Settings page follows. It runs after the raw writes on purpose: the pass it
        // starts reads every other key this payload carried. Only on a real change, because a didSet
        // fires on every assignment, equal or not. It leaves `changed` alone: the didSet's pass is the
        // reschedule, and nothing the forced fetch below recomputes reads the switch. No echo: the manager
        // records the applied value as already pushed in this same main-actor pass (`processIncoming`), so
        // the debounced send the setter's publish schedules finds nothing new to stamp or send back.
        if let enabled = dict["notificationsEnabled"] as? Bool, enabled != notificationsEnabled {
            notificationsEnabled = enabled
        }

        guard changed else { return }

        objectWillChange.send()
        updateDates()
        // The forced fetch reloads every widget itself (deferred); the immediate reload here doubled it.
        fetchPrayerTimes(force: true, runAutoChecks: false)
    }
}
