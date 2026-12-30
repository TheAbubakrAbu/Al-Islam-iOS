import SwiftUI
import AVFoundation
import MediaPlayer
import Combine
import Foundation
import CryptoKit
import Network
// `ControlCenter.reloadControls`, for the Control Center recitation toggle.
import WidgetKit

struct SurahQueueItem: Identifiable, Equatable {
    let id = UUID()
    let surahNumber: Int
    let surahName: String
}

// `PlaybackVisibility` (the bar-visibility slice every list observes) lives in Helpers/ViewExtensions -
// NOT here - so shared chrome compiles in sibling apps without the Quran module. This player feeds it
// from the `isPlaying`/`isPaused` didSets and installs its bar content + the speech session hook in
// `init` below; that self-registration is the Quran module's entire wiring into shared code.
/// The playback failure dialog's state. Its own object so the Quran root and the readers, which
/// present the dialog, need not observe the player and its per-ayah publishes (see `NowPlayingState`).
final class PlaybackAlerts: ObservableObject {
    @Published var showInternetAlert = false
    @Published var playbackAlertTitle = String(localized: "Playback Error")
    @Published var playbackAlertMessage = String(localized: "Unable to load this recitation right now. Please try again.")
    @Published var offlineReciterSwitch: QuranPlayer.OfflineReciterSwitch?
    init() { ObjectPublishCounter.attach(self, label: "PlaybackAlerts") }
}

/// The three history lists the Quran tab's summary tiles draw. Same reason as `PlaybackAlerts`: the
/// tiles used to observe the whole player and re-evaluate on every ayah advance. The player installs
/// the persistence hooks in its init; writes through the player's forwarding properties or directly
/// on this object both persist.
final class PlaybackHistory: ObservableObject {
    @Published var listeningHistory: [ListeningHistoryItem] = [] { didSet { didChangeListening?() } }
    @Published var readingHistory: [ReadingHistoryItem] = [] { didSet { didChangeReading?() } }
    @Published var ayahListeningHistory: [AyahListeningHistoryItem] = [] { didSet { didChangeAyahListening?() } }
    var didChangeListening: (() -> Void)?
    var didChangeReading: (() -> Void)?
    var didChangeAyahListening: (() -> Void)?
    init() { ObjectPublishCounter.attach(self, label: "PlaybackHistory") }
}

/// The coarse play state for views that mount or enable a control on it and draw nothing per ayah:
/// the Quran root (the bar's slot, the stop button) and the summary tiles (their play buttons).
/// Changes a handful of times per session, where `NowPlayingState` changes on every ayah. Refreshed
/// from the same coalesced pass as the snapshot; each field publishes only when it changes.
final class PlaybackPhase: ObservableObject {
    @Published private(set) var isPlaying = false
    @Published private(set) var isPaused = false
    @Published private(set) var isLoading = false
    @Published private(set) var isPlayingSurah = false
    init() { ObjectPublishCounter.attach(self, label: "PlaybackPhase") }

    func update(isPlaying: Bool, isPaused: Bool, isLoading: Bool, isPlayingSurah: Bool) {
        if self.isPlaying != isPlaying { self.isPlaying = isPlaying }
        if self.isPaused != isPaused { self.isPaused = isPaused }
        if self.isLoading != isLoading { self.isLoading = isLoading }
        if self.isPlayingSurah != isPlayingSurah { self.isPlayingSurah = isPlayingSurah }
    }
}

/// The slice of the player the Now Playing card draws, republished at most once per main-queue turn.
///
/// An ayah advance writes the player five or six times in a row (`currentAyahNumber`, the four
/// custom-range counters, `isLoading` from the item's status observer), and the card is mounted once
/// per list on screen: the Quran tab's own inset plus `PlaybackVisibility.barContent` under every
/// other tab's list. Observing the player directly cost sixteen to twenty-two card bodies per
/// advance. The card observes this object instead: the player's `objectWillChange` schedules one
/// refresh on the main queue, and the refresh publishes only when a field the card reads changed
/// (`Snapshot` is `Equatable`). Actions (`pause`, `seek`, ...) and the `AVPlayer` itself are still
/// called on the un-observed player; they publish nothing.
final class NowPlayingState: ObservableObject {
    struct Snapshot: Equatable {
        var isPlaying = false
        var isPaused = false
        var isLoading = false
        /// Asked for, and nothing of it can sound yet (`QuranPlayer.isAwaitingFirstSound`); a stall is not one.
        var isStarting = false
        var currentSurahNumber: Int?
        var currentAyahNumber: Int?
        var isPlayingSurah = false
        var isPlayingCustomRange = false
        var nowPlayingTitle: String?
        var nowPlayingReciter: String?
        var customRangeStartAyah: Int?
        var customRangeEndAyah: Int?
        var customRangeStartSurahNumber: Int?
        var customRangeEndSurahNumber: Int?
        var customRangeRepeatPerAyah = 1
        var customRangeRepeatSection = 1
        var customRangeCurrentIndex: Int?
        var customRangeTotalItems: Int?
        var customRangeCurrentRepeatWithinAyah: Int?
        var customRangeRepeatSectionIndex: Int?
        var surahQueue: [SurahQueueItem] = []
    }

    @Published private(set) var snapshot = Snapshot()
    private var refreshScheduled = false

    init() { ObjectPublishCounter.attach(self, label: "NowPlaying") }

    /// The playing ayah as the reader on screen counts it. The player counts by Hafs and a reader by the
    /// riwayah it shows, so a reader compares its ayahs with THIS: a riwayah changed while single ayahs
    /// play, or an ayah started from CarPlay under Warsh, left the lit ayah one off the voice (2026-12-25).
    /// Under Hafs it is the same number.
    var readerAyahNumber: Int? {
        guard let ayah = snapshot.currentAyahNumber else { return nil }
        guard let surah = snapshot.currentSurahNumber else { return ayah }
        return QiraahComparison.readerNumber(forHafs: ayah, surahID: surah)
    }

    var isPlaying: Bool { snapshot.isPlaying }
    var isPaused: Bool { snapshot.isPaused }
    var isLoading: Bool { snapshot.isLoading }
    var isStarting: Bool { snapshot.isStarting }
    var currentSurahNumber: Int? { snapshot.currentSurahNumber }
    var currentAyahNumber: Int? { snapshot.currentAyahNumber }
    var isPlayingSurah: Bool { snapshot.isPlayingSurah }
    var isPlayingCustomRange: Bool { snapshot.isPlayingCustomRange }
    var nowPlayingTitle: String? { snapshot.nowPlayingTitle }
    var nowPlayingReciter: String? { snapshot.nowPlayingReciter }
    var customRangeStartAyah: Int? { snapshot.customRangeStartAyah }
    var customRangeEndAyah: Int? { snapshot.customRangeEndAyah }
    var customRangeStartSurahNumber: Int? { snapshot.customRangeStartSurahNumber }
    var customRangeEndSurahNumber: Int? { snapshot.customRangeEndSurahNumber }
    var customRangeRepeatPerAyah: Int { snapshot.customRangeRepeatPerAyah }
    var customRangeRepeatSection: Int { snapshot.customRangeRepeatSection }
    var customRangeCurrentIndex: Int? { snapshot.customRangeCurrentIndex }
    var customRangeTotalItems: Int? { snapshot.customRangeTotalItems }
    var customRangeCurrentRepeatWithinAyah: Int? { snapshot.customRangeCurrentRepeatWithinAyah }
    var customRangeRepeatSectionIndex: Int? { snapshot.customRangeRepeatSectionIndex }
    var surahQueue: [SurahQueueItem] { snapshot.surahQueue }

    /// Called from the player's `objectWillChange` (before the write lands), so the read is deferred to
    /// the next main-queue turn, by which time every write of the burst has landed.
    func scheduleRefresh(from player: QuranPlayer) {
        guard !refreshScheduled else { return }
        refreshScheduled = true
        DispatchQueue.main.async { [weak self, weak player] in
            guard let self else { return }
            self.refreshScheduled = false
            guard let player else { return }
            player.phase.update(isPlaying: player.isPlaying, isPaused: player.isPaused,
                                isLoading: player.isLoading, isPlayingSurah: player.isPlayingSurah)
            let next = Snapshot(
                isPlaying: player.isPlaying, isPaused: player.isPaused, isLoading: player.isLoading,
                isStarting: player.isLoading && (player.isAwaitingFirstSound || !(player.isPlaying || player.isPaused)),
                currentSurahNumber: player.currentSurahNumber, currentAyahNumber: player.currentAyahNumber,
                isPlayingSurah: player.isPlayingSurah, isPlayingCustomRange: player.isPlayingCustomRange,
                nowPlayingTitle: player.nowPlayingTitle, nowPlayingReciter: player.nowPlayingReciter,
                customRangeStartAyah: player.customRangeStartAyah, customRangeEndAyah: player.customRangeEndAyah,
                customRangeStartSurahNumber: player.customRangeStartSurahNumber, customRangeEndSurahNumber: player.customRangeEndSurahNumber,
                customRangeRepeatPerAyah: player.customRangeRepeatPerAyah, customRangeRepeatSection: player.customRangeRepeatSection,
                customRangeCurrentIndex: player.customRangeCurrentIndex, customRangeTotalItems: player.customRangeTotalItems,
                customRangeCurrentRepeatWithinAyah: player.customRangeCurrentRepeatWithinAyah,
                customRangeRepeatSectionIndex: player.customRangeRepeatSectionIndex,
                surahQueue: player.surahQueue
            )
            if next != self.snapshot { self.snapshot = next }
            if next.isPlaying, let surah = next.currentSurahNumber {
                UsageLog.begin(.listening(surah: surah, reciter: next.nowPlayingReciter ?? ""))
            } else {
                UsageLog.end(.listening)
            }
        }
    }

    #if DEBUG
    /// Seeds the card's state directly, for SwiftUI previews only. The real snapshot is written from
    /// the player's own fields (`scheduleRefresh`), which needs an AVPlayer, a reciter and a network
    /// fetch - none of which exist in a preview canvas, so without this seam every preview of the bar
    /// renders the stopped (empty) state and shows nothing of what it is for.
    ///
    /// DEBUG-only and never called from app code: the preview is the single caller.
    func previewSeed(_ configure: (inout Snapshot) -> Void) {
        var next = snapshot
        configure(&next)
        snapshot = next
    }
    #endif
}

final class QuranPlayer: ObservableObject {
    static let shared = QuranPlayer()

    /// A `@Published` write only when the value differs: an equal write still publishes
    /// `objectWillChange`, and the observers (the coalesced `NowPlayingState` refresh, the remaining
    /// raw observers) pay for each one (Phase 10.6).
    private func setIfChanged<T: Equatable>(_ keyPath: ReferenceWritableKeyPath<QuranPlayer, T>, _ value: T) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }

    /// Mirrors `isPlaying` into the App Group and nudges the Control Center controls, which are not
    /// timelines and so are never refreshed by `WidgetCenter.reloadTimelines`. See `ControlWidgetKind`.
    ///
    /// iOS only, and not merely because Control Center is: this file compiles into the WATCH target too,
    /// where `ControlSupport.swift` is not a member, so the names below do not exist there.
    func mirrorPlaybackStateForControls() {
        #if os(iOS)
        guard Settings.isAppProcess else { return }
        UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)?
            .set(isPlaying, forKey: AppIdentifiers.widgetIsPlayingKey)
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadControls(ofKind: ControlWidgetKind.resumeRecitation)
        }
        #endif
    }

    private static let listeningHistoryKey = "quranListeningHistoryData"
    private static let readingHistoryKey = "quranReadingHistoryData"
    private static let ayahListeningHistoryKey = "quranAyahListeningHistoryData"
    
    let settings = Settings.shared
    @ObservedObject var quranData = QuranData.shared
    
    @Published var isLoading = false {
        didSet { noteBar() }
    }
    @Published private(set) var isReadyForUI = false
    @Published private(set) var isPlaying = false {
        didSet {
            noteBar()
            // The Control Center toggle lives in another process and cannot see this object, so the
            // flag it reads is mirrored to the App Group here - on the one didSet every transport path
            // already funnels through, rather than on each of play/pause/resume/stop.
            // Not when playing is written over playing: every pass of a repeated ayah, a repeated surah and
            // each new item ready wrote the same flag and asked Control Center to reload its control
            // (another process woken) with nothing changed. A stop written over a stop still goes through:
            // that is how a play asked from the control and failed puts the control back (2026-12-26).
            if !(isPlaying && oldValue) { mirrorPlaybackStateForControls() }
            if isPlaying, !oldValue {
                ArabicSpeech.giveWay()
                #if os(iOS) && HAS_ADHAN
                ForegroundAdhanPlayer.giveWay()
                #endif
            }
        }
    }
    @Published private(set) var isPaused = false {
        didSet { noteBar() }
    }
    private func noteBar() {
        PlaybackVisibility.shared.update(live: isPlaying || isPaused, loading: isLoading)
    }
    
    @Published var currentSurahNumber: Int?
    @Published var currentAyahNumber: Int?
    @Published var isPlayingSurah = false
    @Published var isPlayingCustomRange = false
    /// The failure dialog, on `alerts` (see `PlaybackAlerts`); these forward and do not publish on the player.
    let alerts = PlaybackAlerts()
    var showInternetAlert: Bool {
        get { alerts.showInternetAlert }
        set { alerts.showInternetAlert = newValue }
    }
    var playbackAlertTitle: String {
        get { alerts.playbackAlertTitle }
        set { alerts.playbackAlertTitle = newValue }
    }
    var playbackAlertMessage: String {
        get { alerts.playbackAlertMessage }
        set { alerts.playbackAlertMessage = newValue }
    }

    /// Offered alongside the playback alert when streaming is impossible but other reciters have this
    /// surah on disk: the dialog gains a "switch and play" button for `suggested`.
    struct OfflineReciterSwitch: Equatable {
        let surahNumber: Int
        let surahName: String
        let downloadedReciters: [Reciter]
        let suggested: Reciter
    }
    var offlineReciterSwitch: OfflineReciterSwitch? {
        get { alerts.offlineReciterSwitch }
        set { alerts.offlineReciterSwitch = newValue }
    }

    /// Reciter ids whose Minshawi ayah substitution the user has already been told about. Joined with a
    /// unit separator because `Reciter.id` itself contains "|". Remembered across launches.
    @AppStorage("confirmedMinshawiAyahFallbackReciterIDs") private var confirmedMinshawiAyahFallbackReciterIDsRaw = ""
    private static let minshawiConfirmationSeparator = "\u{1F}"

    @Published private(set) var surahQueue: [SurahQueueItem] = []

    @Published private(set) var customRangeStartAyah: Int?
    @Published private(set) var customRangeEndAyah: Int?
    /// The surahs the playing range spans (2026-10-31: a range may run past its surah into the next
    /// ones, for a juz). Both nil when no range plays; equal for a range inside one surah.
    @Published private(set) var customRangeStartSurahNumber: Int?
    @Published private(set) var customRangeEndSurahNumber: Int?
    @Published private(set) var customRangeRepeatPerAyah: Int = 1
    @Published private(set) var customRangeRepeatSection: Int = 1
    @Published private(set) var customRangeCurrentIndex: Int?
    @Published private(set) var customRangeTotalItems: Int?
    @Published private(set) var customRangeCurrentRepeatWithinAyah: Int?
    @Published private(set) var customRangeRepeatSectionIndex: Int?

    /// The history lists, on `history` (see `PlaybackHistory`); these forward and do not publish on the player.
    let history = PlaybackHistory()
    var listeningHistory: [ListeningHistoryItem] {
        get { history.listeningHistory }
        set { history.listeningHistory = newValue }
    }
    var readingHistory: [ReadingHistoryItem] {
        get { history.readingHistory }
        set { history.readingHistory = newValue }
    }
    var ayahListeningHistory: [AyahListeningHistoryItem] {
        get { history.ayahListeningHistory }
        set { history.ayahListeningHistory = newValue }
    }

    private var lastSavedListeningSurahNumber: Int?
    private var lastSavedReadingPosition: (surahNumber: Int, ayahNumber: Int)?

    /// The back button's tap count and the time of the last tap, for `consumeBackTap()`. One pair
    /// for every mode, since only one plays at a time.
    private var backButtonClickCount = 0
    private var backButtonClickTimestamp: Date?
    private var continueRecitationFromAyah = false
    /// Which ayah each queued item IS, by item identity, for the continue-from-ayah queue.
    ///
    /// The advance used to be a blind `currentAyahNumber + 1` on every `currentItem` KVO. That is not
    /// idempotent: AVQueuePlayer can publish `currentItem` more than once around a drained-and-
    /// refilled queue, and two deliveries each added one, so the highlight and the Now Playing title
    /// ran ahead of the audio. Recorded when the item is queued and looked up by identity - the same
    /// fix the custom-range twin already carries (`customRangeItemPositions`).
    ///
    /// Carries the SURAH as well as the ayah since 2026-10-07: `.juz` and `.forever` cross surah
    /// boundaries, so an item's ayah number alone no longer identifies it (every surah has an ayah 1).
    /// The advance reads the surah back off the item to know which surah it is now in.
    private var continueAyahItemNumbers: [ObjectIdentifier: (surahNumber: Int, ayahNumber: Int)] = [:]
    /// Each queued continue item's `status` watch (`enqueueContinueItem`), pruned with the numbers above.
    private var continueItemFailureObservers: [ObjectIdentifier: NSKeyValueObservation] = [:]
    /// The queued ayahs (surah * 1000 + ayah) that have failed once in this recitation: the first
    /// failure is retried when the queue runs dry, the second ends it (`enqueueContinueItem`).
    private var continueFailedOnce: Set<Int> = []
    private var didHandleSingleAyahEnd = false
    
    var player: AVPlayer? {
        didSet {
            seekInFlight = false; pendingSeek = nil   // a new player has no seek in flight
            if let old = oldValue, let observer = playheadObserver {
                old.removeTimeObserver(observer)
                playheadObserver = nil
            }
            lastKnownSeconds = 0
            if let p = player {
                // Every recitation player passes through here, the queues and a prewarmed surah
                // included, so this is where each one learns the listener's speed: `play()` starts
                // at `defaultRate` (RecitationSpeed.swift).
                let rate = recitationRate
                if p.defaultRate != rate { p.defaultRate = rate }
                playheadObserver = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
                                                             queue: .main) { [weak self] time in
                    self?.lastKnownSeconds = CMTimeGetSeconds(time)
                }
            }
        }
    }
    /// The playhead as the player last reported it: a periodic observer four times a second (which also
    /// fires on every time jump, start and stop), plus every seek's target. What the UI and the
    /// now-playing info read. `player.currentTime()` itself takes the item's MediaToolbox lock, which a
    /// seek, a new stream or a resume holds for seconds: the player bar's progress row read it on every
    /// TimelineView tick and stalled the main thread 5-13 s at a time, and once for 15 minutes behind a
    /// double seek (both sampled, 2026-10-13). Nothing on the main thread calls `currentTime()` now.
    private(set) var lastKnownSeconds: Double = 0
    private var playheadObserver: Any?
    /// One seek at a time (see `seek(toSeconds:completion:)`); the latest target waits for the one in flight.
    private var seekInFlight = false
    private var pendingSeek: (seconds: Double, completion: (() -> Void)?)?
    private var queuePlayer: AVQueuePlayer?
    
    private var statusObserver: NSKeyValueObservation?
    private var queuePlayerItemObserver: NSKeyValueObservation?
    private var notificationObservers = [NSObjectProtocol]()
    /// The playing player's `timeControlStatus` and `reasonForWaitingToPlay`, and the half-second grace
    /// before a wait shows the loading gear (see `observeBuffering`).
    private var bufferingObserver: NSKeyValueObservation?
    private var bufferingReasonObserver: NSKeyValueObservation?
    private var bufferingSpinnerWork: DispatchWorkItem?
    /// The gear is up because of a wait (not because a start is still loading), so a pause takes it down.
    private var bufferingRaisedLoading = false
    /// A real wait happened since the audio last ran, so its resumption re-syncs the lock screen.
    private var bufferingWasWaiting = false

    /// Which continue-from-ayah recitation a download belongs to: renewed by every ayah start and by
    /// `stop()`, so a next-ayah file that lands late is never queued into a recitation that has moved on.
    private var continueToken = UUID()
    /// The next ayah while its file downloads (see `enqueueContinueItem`). A queue that runs dry meanwhile
    /// WAITS for it instead of ending, or of queueing the stream that was freezing the hand-off.
    private var continueAwaitedPosition: (surahNumber: Int, ayahNumber: Int)?

    /// Periodic observer on the surah player used to prewarm the next surah near the end of the current one.
    private var surahTimeObserver: Any?
    /// The recited word's follower (WordHighlight.swift): started when an ayah item becomes current,
    /// stopped with the other observers. Main-actor work, reached through `withWordTracker`.
    let wordTracker = WordHighlightTracker()

    /// Every caller is on main already (the status and queue observers hop there; stop and the ready
    /// handlers run from the UI), so this is the isolation statement, with a hop for any future path.
    private func withWordTracker(_ body: @escaping @MainActor (WordHighlightTracker) -> Void) {
        let tracker = wordTracker
        if Thread.isMainThread {
            MainActor.assumeIsolated { body(tracker) }
        } else {
            DispatchQueue.main.async { MainActor.assumeIsolated { body(tracker) } }
        }
    }

    /// The next surah, already created and buffering in a paused player, ready to be promoted for a gapless
    /// hand-off (mirrors the AVQueuePlayer next-ayah prefetch). Built ~`surahPrewarmLeadTime` before the end.
    private struct PrewarmedSurah {
        let surahNumber: Int
        let surahName: String
        let reciterSurahLink: String
        let url: URL
        let player: AVPlayer
        let item: AVPlayerItem
    }
    private var prewarmedSurah: PrewarmedSurah?
    private let surahPrewarmLeadTime: TimeInterval = 10
    
    var nowPlayingTitle: String?
    var nowPlayingReciter: String?
    /// What `NowPlayingView` observes (see `NowPlayingState`); refreshed from `objectWillChange` below.
    let nowPlaying = NowPlayingState()
    /// The coarse play state (see `PlaybackPhase`), refreshed in the same pass.
    let phase = PlaybackPhase()
    private var nowPlayingRefreshSink: AnyCancellable?

    private let reciterDownloadManager = ReciterDownloadManager.shared
    private let localSurahStartupBuffer: TimeInterval = 0.03
    private let remoteSurahStartupBuffer: TimeInterval = 0.75
    private let ayahStartupBuffer: TimeInterval = 0.6

    /// Tracks reachability so an offline tap on a non-downloaded reciter can offer the downloaded ones
    /// immediately, instead of spinning until the AVPlayerItem times out into a generic failure.
    private static let networkMonitor = NWPathMonitor()
    private static let networkMonitorQueue = DispatchQueue(label: "\(AppIdentifiers.appName).QuranPlayerNetworkMonitor")
    private static var isNetworkReachable = true

    private init() {
        ObjectPublishCounter.attach(self, label: "QuranPlayer")
        nowPlayingRefreshSink = objectWillChange.sink { [weak self] _ in
            guard let self else { return }
            self.nowPlaying.scheduleRefresh(from: self)
        }
        // The history's save hooks are set after the load below (2026-12-26): set before it, every launch
        // encoded the three lists it had just read and wrote them straight back, before the first frame.
        // Self-registration into shared chrome (see the note above the class): the bar the now-playing
        // inset renders, and the speech engine's "does recitation still own the audio session?" probe.
        // Both closures resolve `.shared` lazily at CALL time - never during this init - and both stay
        // nil in sibling apps that don't compile this module.
        PlaybackVisibility.shared.barContent = { AnyView(NowPlayingView()) }
        ArabicSpeech.recitationOwnsSession = {
            if QuranPlayer.shared.isPlaying || QuranPlayer.shared.isPaused { return true }
            #if os(iOS)
            return MainActor.assumeIsolated { AuxiliaryAudio.isPlaying }
            #else
            return false
            #endif
        }
        // Read aloud and recited at once were two voices over each other: the speech pauses the
        // recitation (not resumed after it, the short clips' rule) and stops a clip or a dua's recording.
        ArabicSpeech.quietOtherAudio = {
            #if os(iOS)
            MainActor.assumeIsolated { AuxiliaryAudio.stopAll() }
            #endif
            if QuranPlayer.shared.isPlaying || QuranPlayer.shared.isLoading { QuranPlayer.shared.pause() }
        }
        #if os(iOS) && HAS_ADHAN
        // The foreground adhan pauses recitation while it plays; installed here (same seam) so its file in
        // the Adhan module names no Quran type. iOS only - the watch has no foreground adhan player.
        ForegroundAdhanPlayer.pauseRecitationIfPlaying = {
            // One still loading too: it began a moment into the adhan and ended it.
            guard QuranPlayer.shared.isPlaying || QuranPlayer.shared.isLoading, !QuranPlayer.shared.isPaused else { return false }
            QuranPlayer.shared.pause(saveInfo: false)
            return true
        }
        ForegroundAdhanPlayer.resumeRecitation = { QuranPlayer.shared.resumeAfterAdhan() }
        #endif

        loadHistoryFromDefaults()
        history.didChangeListening = { [weak self] in self?.persistListeningHistory() }
        history.didChangeReading = { [weak self] in self?.persistReadingHistory() }
        history.didChangeAyahListening = { [weak self] in self?.persistAyahListeningHistory() }
        isReadyForUI = true
        #if os(iOS)
        // The Control Center toggle reads this flag from the App Group, and nothing is playing yet: a
        // process that was closed in the middle of a recitation left it on, and the toggle with it.
        if Settings.isAppProcess,
           UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)?.bool(forKey: AppIdentifiers.widgetIsPlayingKey) == true {
            mirrorPlaybackStateForControls()
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.willTerminateNotification, object: nil, queue: nil
        ) { _ in
            UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)?
                .set(false, forKey: AppIdentifiers.widgetIsPlayingKey)
            if #available(iOS 18.0, *) {
                ControlCenter.shared.reloadControls(ofKind: ControlWidgetKind.resumeRecitation)
            }
        }
        #endif
        storageObserver = StoredContentObserver(
            flush: { QuranPlayer.shared.flushPendingLastListenedAyah() },
            reload: { QuranPlayer.shared.reloadHistoryFromStorage() }
        )
        if Settings.isAppProcess {
            NotificationCenter.default.addObserver(
                forName: Settings.numberingChangedNotification, object: nil, queue: nil
            ) { note in
                guard let riwayah = note.object as? String else { return }
                QuranPlayer.shared.carryReadingPlaces(from: riwayah)
            }
            NotificationCenter.default.addObserver(
                forName: Settings.lastReadLeftSurahNotification, object: nil, queue: nil
            ) { note in
                guard let surah = note.userInfo?["surah"] as? Int, let ayah = note.userInfo?["ayah"] as? Int else { return }
                QuranPlayer.shared.fileReadingPlaceLeft(surahNumber: surah, ayahNumber: ayah)
            }
        }

        // The audio session observers, the path monitor and the remote-command centre are installed
        // AFTER the launch cover lifts (or on the first play, whichever is first): `AVAudioSession
        // .sharedInstance()` and `MPRemoteCommandCenter.shared()` are process-wide services whose first
        // touch is tens of milliseconds, and this object is created before the first frame for the
        // environment. Nothing can play before the reveal except a Siri/debug start, which installs on
        // its way in.
        Task { @MainActor [weak self] in
            await AppReveal.waitUntilRevealed()
            #if os(watchOS)
            // The reveal is the START of the cover's 0.5 s dissolve, and this install (the path monitor,
            // three audio-session observers, the remote command centre) measured ~180 ms of main thread
            // on the watch simulator: dropped frames in the dissolve once the watch began mirroring
            // the reveal (2026-10-12). A beat later, after the dissolve. Every play entry point
            // installs on its way in, so nothing waits on this.
            try? await Task.sleep(nanoseconds: 900_000_000)
            #endif
            self?.installAudioInfrastructureIfNeeded()
        }

        #if DEBUG && os(iOS)
        // Headless verification: `-playSurah <n>` starts surah playback a moment after launch so the
        // Now Playing bar can be screenshotted from `simctl` (no tap tooling on this machine). The
        // delay lets the UI (and the network path monitor) settle first.
        // Both args wait for QuranData's async load (playCustomRange guards on it - firing at a fixed
        // delay silently no-oped on cold launches).
        func debugStartWhenDataReady(_ start: @escaping () -> Void, attempts: Int = 24) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if QuranData.shared.quran.isEmpty {
                    guard attempts > 0 else { return }
                    debugStartWhenDataReady(start, attempts: attempts - 1)
                    return
                }
                start()
            }
        }
        // `-playSurah n[:repeat]` and `-playAyah s:a[:repeat]`, where repeat is a count or `inf`.
        func debugRepeat(_ field: Substring?) -> Int {
            guard let field else { return 1 }
            return field == "inf" ? QuranPlayer.infiniteRepeat : max(1, Int(field) ?? 1)
        }
        if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-playSurah"),
           ProcessInfo.processInfo.arguments.indices.contains(idx + 1) {
            let fields = ProcessInfo.processInfo.arguments[idx + 1].split(separator: ":")
            if let first = fields.first, let surahNumber = Int(first) {
                let repeatCount = debugRepeat(fields.dropFirst().first)
                debugStartWhenDataReady {
                    let name = QuranData.shared.quran.first(where: { $0.id == surahNumber })?.nameTransliteration ?? "Surah \(surahNumber)"
                    QuranPlayer.shared.playSurah(surahNumber: surahNumber, surahName: name, repeatCount: repeatCount)
                }
            }
        }
        if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-playAyah"),
           ProcessInfo.processInfo.arguments.indices.contains(idx + 1) {
            let fields = ProcessInfo.processInfo.arguments[idx + 1].split(separator: ":")
            if fields.count >= 2, let surahNumber = Int(fields[0]), let ayahNumber = Int(fields[1]) {
                let repeatCount = debugRepeat(fields.count > 2 ? fields[2] : nil)
                debugStartWhenDataReady {
                    QuranPlayer.shared.playAyah(surahNumber: surahNumber, ayahNumber: ayahNumber, repeatCount: repeatCount)
                }
            }
        }
        // `-playFromAyah s:a[:scope]`: Play From Ayah, scope `page`, `surah` (the default), `juz` or
        // `forever`. With `-ayahAudioBase` and `-playbackProbe` it replays a network stall headlessly.
        if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-playFromAyah"),
           ProcessInfo.processInfo.arguments.indices.contains(idx + 1) {
            let fields = ProcessInfo.processInfo.arguments[idx + 1].split(separator: ":")
            if fields.count >= 2, let surahNumber = Int(fields[0]), let ayahNumber = Int(fields[1]) {
                let scope = fields.count > 2 ? ContinueScope(rawValue: String(fields[2])) ?? .surah : .surah
                debugStartWhenDataReady {
                    QuranPlayer.shared.playAyah(surahNumber: surahNumber, ayahNumber: ayahNumber,
                                                continueRecitation: true, continueScope: scope)
                }
            }
        }
        // `-playbackProbe`: logs the player twice a second (`PLAYBACKPROBE` in the unified log), the
        // evidence for a recitation that stops while the bar still says it is playing.
        if ProcessInfo.processInfo.arguments.contains("-playbackProbe") {
            Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                QuranPlayer.shared.logPlaybackProbe()
            }
        }
        #if os(iOS)
        // `-playWordByWord s:a`: Play Word by Word on one ayah (WordClipPlayer), so the recited-word
        // highlight can be screenshotted without a tap.
        if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-playWordByWord"),
           ProcessInfo.processInfo.arguments.indices.contains(idx + 1) {
            let parts = ProcessInfo.processInfo.arguments[idx + 1].split(separator: ":").compactMap { Int($0) }
            if parts.count == 2 {
                debugStartWhenDataReady {
                    MainActor.assumeIsolated { WordClipPlayer.shared.play(surah: parts[0], ayah: parts[1]) }
                }
            }
        }
        // `-playWord s:a:p`: one word's clip (the word card's Listen), lit on its own. A clip lasts
        // about a second, so it waits out the splash (data is ready long before the reader shows).
        if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-playWord"),
           ProcessInfo.processInfo.arguments.indices.contains(idx + 1) {
            let parts = ProcessInfo.processInfo.arguments[idx + 1].split(separator: ":").compactMap { Int($0) }
            if parts.count == 3 {
                debugStartWhenDataReady {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                        MainActor.assumeIsolated { WordClipPlayer.shared.playWord(surah: parts[0], ayah: parts[1], position: parts[2]) }
                    }
                }
            }
        }
        #endif
        // `-playCustomRange s:a:b[:perAyah[:section[:endSurah]]]`: ayah-by-ayah range playback, for
        // verifying the reader's playback-driven page turns headlessly (pick a range that crosses a page
        // boundary), and repeats: `112:1:4:2:inf` plays each ayah twice and the range forever;
        // `113:1:3:1:1:114` runs from 113:1 to 114:3, across the surah end. `-playCustomRangeDelay <s>`
        // starts it that many seconds late, so with `-playAyah` it replaces a recitation already up:
        // the Now Playing card gaining lines under a band that is already up (2026-11-21).
        if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-playCustomRange"),
           ProcessInfo.processInfo.arguments.indices.contains(idx + 1) {
            let fields = ProcessInfo.processInfo.arguments[idx + 1].split(separator: ":").map(String.init)
            let parts = fields.map { $0 == "inf" ? QuranPlayer.infiniteRepeat : (Int($0) ?? 0) }
            let delay = ProcessInfo.processInfo.arguments.firstIndex(of: "-playCustomRangeDelay")
                .flatMap { ProcessInfo.processInfo.arguments.indices.contains($0 + 1) ? Double(ProcessInfo.processInfo.arguments[$0 + 1]) : nil } ?? 0
            if parts.count >= 3, parts.allSatisfy({ $0 > 0 }) {
                debugStartWhenDataReady {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                        let name = QuranData.shared.quran.first(where: { $0.id == parts[0] })?.nameTransliteration ?? "Surah \(parts[0])"
                        QuranPlayer.shared.playCustomRange(
                            surahNumber: parts[0], surahName: name,
                            startAyah: parts[1], endAyah: parts[2],
                            endSurahNumber: parts.count > 5 ? parts[5] : nil,
                            repeatPerAyah: parts.count > 3 ? parts[3] : 1,
                            repeatSection: parts.count > 4 ? parts[4] : 1
                        )
                    }
                }
            }
        }
        #endif
    }

    func waitUntilReady() async {
        for await ready in $isReadyForUI.values where ready { return }
    }

    private var audioInfrastructureInstalled = false

    /// The parts of playback setup that are not needed until something plays: interruption, route-change
    /// and media-services-reset observers, the reachability monitor, and the lock-screen / Control Centre
    /// command handlers. Idempotent; every play entry point calls it, and the reveal task in `init` calls
    /// it for a session that never plays so the lock-screen controls exist the moment they are needed.
    private func installAudioInfrastructureIfNeeded() {
        guard !audioInfrastructureInstalled else { return }
        audioInfrastructureInstalled = true

        #if os(iOS)
        Self.networkMonitor.pathUpdateHandler = { path in
            let reachable = (path.status == .satisfied)
            DispatchQueue.main.async { Self.isNetworkReachable = reachable }
        }
        Self.networkMonitor.start(queue: Self.networkMonitorQueue)
        #endif
        // On the Watch the path reads "unsatisfied" for an ordinary app, online or not (Apple's TN3135), and Play
        // Surah left the read-aloud meaning out because of it (2026-12-26). The flag stays true there, and a file
        // that cannot be fetched says so itself.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInterruption),
            name: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance()
        )
        // Unplugging headphones (or a Bluetooth device dropping) must PAUSE, not continue out of the
        // speaker - with a `.playback` session iOS does not do this for us, and recitation suddenly
        // blasting from the phone in public is exactly what the standard media-app convention prevents.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRouteChange),
            name: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance()
        )
        // If the media server itself restarts, every AVPlayer and the session are dead objects; playing
        // into them produces silent, stuck UI. Reset to a clean stopped state instead.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMediaServicesReset),
            name: AVAudioSession.mediaServicesWereResetNotification,
            object: AVAudioSession.sharedInstance()
        )
        setupRemoteTransportControls()
        LaunchClock.mark("audio infrastructure installed")
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        deactivateAudioSession()
    }
    
    #if os(watchOS)
    /// watchOS audio routing. There are two genuinely different paths and picking the wrong one is what
    /// used to strand people on the "Connect to a device" sheet:
    ///
    /// - **Something wireless is already connected** → `.longFormAudio` plus the ASYNC
    ///   `activate(options:completionHandler:)`. That combination is the only one that keeps a multi-minute
    ///   surah playing with the wrist down (it rides the `audio` background mode declared in Info-Main.plist).
    ///   The iOS-style synchronous `setActive(true)` never routes long-form audio on the watch, which is why
    ///   full-surah playback silently produced nothing while short per-ayah clips scraped by.
    ///
    /// - **Nothing connected** → the DEFAULT route-sharing policy, which plays out of the watch's own
    ///   speaker. `.longFormAudio` can NOT use the speaker: activating it with no active route makes the
    ///   system present its route picker, so anyone who just wanted to listen on the watch got nagged to
    ///   pair headphones (and got it again even with Bluetooth off, because the sheet is the system asking
    ///   for a route, not the app asking for Bluetooth). Apple's guidance is explicit - to play through the
    ///   speaker, don't set the long-form policy.
    ///
    /// The route is re-evaluated on every fresh activation, so connecting AirPods and playing again picks
    /// the long-form path back up on its own.
    private var audioSessionActivated = false
    private var audioSessionActivating = false
    private var pendingSessionStarts: [() -> Void] = []

    /// True when there is already an output we can hand long-form audio to. When this is false, asking for
    /// `.longFormAudio` is what summons the route sheet.
    private var hasWirelessAudioRoute: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains { output in
            switch output.portType {
            case .bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .airPlay: return true
            default:                                                    return false
            }
        }
    }
    #endif

    private func setupAudioSession() {
        let s = AVAudioSession.sharedInstance()
        #if os(watchOS)
        guard !audioSessionActivated, !audioSessionActivating else { return }

        // Nothing to send long-form audio to: go straight out of the watch speaker rather than making the
        // system ask for a device the listener never wanted.
        guard hasWirelessAudioRoute else {
            activateWatchSpeakerSession()
            return
        }

        do {
            try s.setCategory(.playback, mode: .default, policy: .longFormAudio)
        } catch {
            logger.debug("Audio session category failed: \(error)")
        }
        audioSessionActivating = true
        s.activate(options: []) { [weak self] success, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.audioSessionActivating = false
                if let error { logger.debug("Audio session activation failed: \(error)") }

                if success {
                    self.audioSessionActivated = true
                    let starts = self.pendingSessionStarts
                    self.pendingSessionStarts = []
                    starts.forEach { $0() }
                } else {
                    // The headphones went away between the route check and the activation, or the listener
                    // dismissed the sheet. Dismissing it means "not on headphones" - so play on the speaker
                    // instead of scolding them into pairing something.
                    self.activateWatchSpeakerSession()
                }
            }
        }
        #else
        // `setActive(true)` configures the audio route and blocks its caller for tens to hundreds of
        // milliseconds; on the main thread that is a visible hang, which is what Xcode's "AVAudioSession
        // Hang Risk" warning names. Every iOS caller here is followed by asynchronous work (a download,
        // or an AVPlayerItem that buffers before it plays), so the activation only has to land before
        // audio actually starts - not before this returns. `AudioSessionLane` is serial, so an activation
        // and the deactivation that follows it keep their order.
        AudioSessionLane.queue.async {
            do {
                try s.setCategory(.playback)
                try s.setActive(true, options: .notifyOthersOnDeactivation)
            } catch { logger.debug("Audio session setup failed: \(error)") }
        }
        #endif
    }

    #if os(watchOS)
    /// The watch-speaker path: the DEFAULT route-sharing policy (no `.longFormAudio`), activated
    /// synchronously. This is what makes the recitation come out of the watch itself, and it is also the
    /// fallback when a long-form activation doesn't land - either way the listener gets audio instead of
    /// a route sheet. Trade-off worth knowing: without the long-form policy the system may stop playback
    /// when the app leaves the foreground, so headphones remain the better experience for a whole surah.
    private func activateWatchSpeakerSession() {
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setCategory(.playback, mode: .default)
            try s.setActive(true, options: .notifyOthersOnDeactivation)
            audioSessionActivated = true
        } catch {
            logger.debug("Watch speaker session failed: \(error)")
            audioSessionActivated = false
        }

        let starts = pendingSessionStarts
        pendingSessionStarts = []

        guard audioSessionActivated else {
            // Genuinely no way to play. The call sites flipped isPlaying on when the item became ready -
            // audio never started, so roll the play state back rather than showing a "playing" UI over
            // silence.
            player?.pause()
            queuePlayer?.pause()
            isLoading = false
            isPlaying = false
            isPaused = false
            presentPlaybackFailure(
                String(localized: "The watch couldn't start audio. Try again, or connect Bluetooth headphones like AirPods."),
                title: String(localized: "Playback Error")
            )
            return
        }
        starts.forEach { $0() }
    }
    #endif

    /// Runs a play-start once the audio session is ready for it.
    ///
    /// watchOS: once the async long-form activation has an output route. Starting the player before
    /// that completes is silently dropped by the system, which looked like "loading forever".
    ///
    /// iOS: through the session lane and back. `setupAudioSession` activates on `AudioSessionLane.queue`
    /// (serial), so a start queued behind it runs only once the category is `.playback` and the session
    /// is active. Started directly, `resumeAfterAdhan` resumed under the adhan's `.ambient` (ringer-muted,
    /// stopped by the lock) for the tens of milliseconds the activation still took. With nothing pending
    /// the round trip is one dispatch each way.
    ///
    /// `ifStillPlaying`: the start is dropped when a Pause or a Stop got in while it waited. The four "item is
    /// ready" paths ask for it: their start waits behind a `setActive(true)` that takes tens to hundreds of
    /// milliseconds, and a Pause tapped in that gap (as the spinner turns into the pause button) was undone
    /// by the start landing after it, a recitation under a bar that said paused (2026-12-25). The callers set
    /// `isPlaying` right after this call, so it is only read where the start runs later, never on the watch's
    /// path that starts at once.
    private func whenAudioSessionReady(ifStillPlaying: Bool = false, _ start: @escaping () -> Void) {
        #if os(watchOS)
        if audioSessionActivated {
            start()
        } else {
            pendingSessionStarts.append { [weak self] in
                if ifStillPlaying, self?.isPlaying != true { return }
                start()
            }
            setupAudioSession()
        }
        #else
        AudioSessionLane.queue.async { [weak self] in
            DispatchQueue.main.async {
                if ifStillPlaying, self?.isPlaying != true { return }
                // Normal recitation (including an ayah double tap) owns the audio now.
                // Word clips have a separate player and otherwise keep sounding over it.
                MainActor.assumeIsolated { AuxiliaryAudio.stopAll() }
                start()
            }
        }
        #endif
    }

    /// Only the AVAudioSession call - safe from any thread. The watch's session flags are NOT reset
    /// here: `stop()` runs this on a global queue, and resetting `pendingSessionStarts` there raced
    /// the main thread's activation callbacks (concurrent Array mutation). The flags reset on main,
    /// in `stop()`, before the hop.
    private func deactivateAudioSession() {
        // Deactivation blocks exactly the way activation does, so it rides the same serial lane: that
        // also keeps it behind any activation already queued, which a bare `async` to a concurrent
        // queue would not.
        AudioSessionLane.queue.async {
            do {
                try AVAudioSession.sharedInstance().setActive(false,
                                                              options: .notifyOthersOnDeactivation)
            } catch { logger.debug("Audio session deactivate failed: \(error)") }
        }
    }

    private func makeFastStartItem(url: URL, bufferDuration: TimeInterval = 2) -> AVPlayerItem {
        // islamweb-hosted riwayah feeds refuse requests without their Referer header;
        // `assetOptions` is empty for every other host, so this is a no-op for mp3quran & co.
        var options: [String: Any] = [AVURLAssetPreferPreciseDurationAndTimingKey: false]
        ReciterAudioHosting.assetOptions(for: url).forEach { options[$0.key] = $0.value }
        let asset = AVURLAsset(url: url, options: options)
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = bufferDuration
        RecitationSpeed.keepPitch(of: item)
        return item
    }

    /// Every recitation player is set up here, the queue players included.
    ///
    /// The fast start comes from `playImmediately(atRate:)` at each start, NOT from switching off
    /// `automaticallyWaitsToMinimizeStalling`. It was off on every player until 2026-10-11 (Abu: "it stops
    /// halfway or at the end of the ayah and doesn't keep going unless I go back ten seconds"), and with it
    /// off AVFoundation answers a network dip by PAUSING the player (rate 0) for good: nothing in the app
    /// restarts it, and the bar went on saying it was playing over silence. Measured against a stalling
    /// local server on the iPhone 17 Pro simulator: off, the player never resumed after the data came
    /// back; on, it waited and carried on within a second of it, from where it stopped.
    private func configureFastStartPlayer(_ player: AVPlayer, bufferDuration: TimeInterval = 2) {
        player.automaticallyWaitsToMinimizeStalling = true
        player.currentItem?.preferredForwardBufferDuration = bufferDuration
    }

    /// Shows the loading gear while the recitation waits on the network, and takes it away the moment
    /// audio runs again (2026-10-11). With stall recovery on, a dip mid-ayah leaves `isPlaying` true while
    /// the player waits, and a queue run dry waits for its next ayah's download: without this the reader
    /// showed a playing recitation over silence. Half a second of grace keeps a brief dip from flashing
    /// the gear. The reasons are explicit: `.evaluatingBufferingRate` passes at every start and seek and
    /// is no stall. Both properties are watched, because AVFoundation can re-label a wait from one reason
    /// to another without the status itself changing.
    private func observeBuffering(of observed: AVPlayer) {
        bufferingSpinnerWork?.cancel()
        bufferingSpinnerWork = nil
        bufferingRaisedLoading = false
        bufferingWasWaiting = false
        let changed: (AVPlayer) -> Void = { [weak self] p in
            DispatchQueue.main.async { self?.bufferingStateChanged(p) }
        }
        bufferingObserver = observed.observe(\.timeControlStatus, options: [.new]) { p, _ in changed(p) }
        bufferingReasonObserver = observed.observe(\.reasonForWaitingToPlay, options: [.new]) { p, _ in changed(p) }
    }

    /// One look at the playing player's wait, from either observer in `observeBuffering`.
    private func bufferingStateChanged(_ p: AVPlayer) {
        guard player === p else { return }
        switch p.timeControlStatus {
        case .playing:
            bufferingSpinnerWork?.cancel()
            bufferingSpinnerWork = nil
            bufferingRaisedLoading = false
            if isLoading { isLoading = false }
            // Every arrival at `.playing` re-pushes the now-playing info, not only the end of a stall.
            // The start paths write it BEFORE their deferred `playImmediately` runs (`whenAudioSessionReady`
            // is two dispatch hops), so that write carries rate 0 and elapsed 0; nothing else wrote it
            // again, and a prewarmed next surah (no stall, no `.toMinimizeStalls` wait) left the lock
            // screen frozen at 0:00 for the whole surah (35 -> 36, 2026-10-22). This is the one moment
            // the rate is known to be the recitation's own (1, or the listener's speed). After a stall
            // it also puts the clock back where the audio is (the rate stayed up through the wait, so
            // the lock screen ran on over the silence).
            bufferingWasWaiting = false
            updateNowPlayingInfo()
        case .waitingToPlayAtSpecifiedRate:
            guard p.reasonForWaitingToPlay == .toMinimizeStalls || p.reasonForWaitingToPlay == .noItemToPlay
            else { return }
            bufferingWasWaiting = true
            guard bufferingSpinnerWork == nil else { return }
            let waiting = ObjectIdentifier(p)
            let work = DispatchWorkItem { [weak self] in
                guard let self, let current = self.player, ObjectIdentifier(current) == waiting else { return }
                self.bufferingSpinnerWork = nil
                if current.timeControlStatus == .waitingToPlayAtSpecifiedRate,
                   self.isPlaying, !self.isPaused, !self.isLoading {
                    self.isLoading = true
                    self.bufferingRaisedLoading = true
                }
            }
            bufferingSpinnerWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
        case .paused:
            // A pause (the listener's, an interruption's, a lost route's) ends the wait: the gear this
            // observer raised goes with it, or the reader spun it over a paused recitation. A gear the
            // START raised (the first item still loading) is not this observer's to clear.
            bufferingSpinnerWork?.cancel()
            bufferingSpinnerWork = nil
            bufferingWasWaiting = false
            if bufferingRaisedLoading {
                bufferingRaisedLoading = false
                if isLoading { isLoading = false }
            }
        default:
            break
        }
    }

    private func presentPlaybackFailure(_ message: String, title: String = String(localized: "Playback Error"), offlineSwitch: OfflineReciterSwitch? = nil) {
        DispatchQueue.main.async {
            // The audio stops with the bar: a failure used to clear `isPlaying` while the previous
            // recitation played on, and the lock screen's pause then failed (R1).
            self.stop()
            self.isLoading = false
            self.isPlaying = false
            self.isPaused = false
            self.playbackAlertTitle = title
            self.playbackAlertMessage = message
            self.offlineReciterSwitch = offlineSwitch
            self.showInternetAlert = true
            self.idleTimerSet(false)
            #if os(iOS)
            // A recitation that would not play: no review prompt on its heels (AppReview.swift).
            AppReviewManager.shared.noteSetback(.major)
            #endif
        }
    }

    /// What actually went wrong with a failed item, bucketed for the user. Every `.failed` observer used
    /// to collapse into one "check your internet connection" line, so a server missing the file (a 404 -
    /// the Hazza Al-Balushi report) read as an offline problem on a perfectly connected phone.
    enum PlaybackFailureKind {
        case offline, timeout, notFound, server, unknown
    }

    static func classifyPlaybackError(_ error: Error?) -> PlaybackFailureKind {
        guard let nsError = error as NSError? else { return .unknown }
        // AVFoundation wraps the transport failure; the underlying error carries the real cause.
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError {
            let kind = classifyPlaybackError(underlying)
            if kind != .unknown { return kind }
        }
        switch (nsError.domain, nsError.code) {
        case (NSURLErrorDomain, NSURLErrorNotConnectedToInternet),
             (NSURLErrorDomain, NSURLErrorNetworkConnectionLost),
             (NSURLErrorDomain, NSURLErrorInternationalRoamingOff),
             (NSURLErrorDomain, NSURLErrorDataNotAllowed),
             // DNS failures are connectivity-shaped in practice (captive portals, dead Wi-Fi).
             (NSURLErrorDomain, NSURLErrorCannotFindHost),
             (NSURLErrorDomain, NSURLErrorDNSLookupFailed):
            return .offline
        case (NSURLErrorDomain, NSURLErrorTimedOut):
            return .timeout
        case (NSURLErrorDomain, NSURLErrorFileDoesNotExist),
             (NSURLErrorDomain, NSURLErrorZeroByteResource),
             (NSURLErrorDomain, NSURLErrorResourceUnavailable),
             // The CoreMedia HTTP loader's "server sent 404" / "403" codes.
             ("CoreMediaErrorDomain", -12938),
             ("CoreMediaErrorDomain", -12660):
            return .notFound
        case (NSURLErrorDomain, NSURLErrorBadServerResponse),
             (NSURLErrorDomain, NSURLErrorCannotConnectToHost):
            return .server
        default:
            return .unknown
        }
    }

    /// The specific, honest alert for a failed load: names the real problem (missing file, timeout,
    /// server trouble, offline) instead of blaming the connection for everything. `what` reads like
    /// "surah" / "ayah" / "custom range"; `wasLocal` marks a corrupt DOWNLOADED file, which is a
    /// re-download problem, not a network one.
    func playbackFailureDetails(for error: Error?, reciter: Reciter?, what: String,
                                wasLocal: Bool = false) -> (title: String, message: String) {
        if wasLocal {
            return (String(localized: "Downloaded File Problem"),
                    String(localized: "The downloaded audio for this \(what) could not be played. The file may be damaged. Re-download this reciter in Settings → Manage Audio."))
        }
        switch Self.classifyPlaybackError(error) {
        case .offline:
            return (String(localized: "No Internet Connection"),
                    String(localized: "You appear to be offline. Connect to the internet and try again."))
        case .timeout:
            return (String(localized: "Server Not Responding"),
                    String(localized: "The audio server is taking too long to respond. Try again in a moment."))
        case .notFound:
            let name = reciter?.displayName ?? String(localized: "this reciter")
            return (String(localized: "Recitation Not Available"),
                    String(localized: "The audio for this \(what) could not be found on the server. \(name) may not have recorded it. Try another reciter."))
        case .server:
            return (String(localized: "Server Problem"),
                    String(localized: "The audio server could not serve this \(what) right now. Please try again later or pick another reciter."))
        case .unknown:
            var message = String(localized: "Unable to load this \(what). Check your internet connection and try again.")
            if let description = (error as NSError?)?.localizedDescription, !description.isEmpty {
                message += "\n(\(description))"
            }
            return (String(localized: "Playback Error"), message)
        }
    }

    /// Downloaded reciters that carry `surahNumber`, favorites first, alphabetical within each tier
    /// (the global `reciters` list is already name-sorted, so filtering preserves that order).
    private func downloadedRecitersForSurah(_ surahNumber: Int, excluding excluded: Reciter) -> [Reciter] {
        let downloaded = reciters.filter {
            $0.id != excluded.id &&
            reciterDownloadManager.localSurahURL(reciter: $0, surahNumber: surahNumber) != nil
        }
        let favorites = downloaded.filter { settings.isReciterFavorite(reciterID: $0.id) }
        let rest = downloaded.filter { !settings.isReciterFavorite(reciterID: $0.id) }
        return favorites + rest
    }

    /// When a surah can't be streamed, offer the reciters that DO have it on disk. Returns false when
    /// there's nothing to offer (caller falls back to the generic failure alert).
    private func presentOfflineReciterOptions(surahNumber: Int, surahName: String, failedReciter: Reciter) -> Bool {
        let downloaded = downloadedRecitersForSurah(surahNumber, excluding: failedReciter)
        guard let suggested = downloaded.first else { return false }

        let names = downloaded.map(\.displayName).joined(separator: ", ")
        let countText = downloaded.count == 1
            ? String(localized: "1 reciter downloaded")
            : String(localized: "\(downloaded.count) reciters downloaded")
        presentPlaybackFailure(
            String(localized: "\(failedReciter.displayName) isn't downloaded and can't be streamed without internet. You have \(countText): \(names)."),
            title: String(localized: "Reciter Not Downloaded"),
            offlineSwitch: OfflineReciterSwitch(
                surahNumber: surahNumber,
                surahName: surahName,
                downloadedReciters: downloaded,
                suggested: suggested
            )
        )
        return true
    }

    /// Accepts the offer above: switches the selected reciter and replays the surah from it.
    func acceptOfflineReciterSwitch() {
        guard let offer = offlineReciterSwitch else { return }
        offlineReciterSwitch = nil
        showInternetAlert = false
        settings.setSelectedReciter(offer.suggested)
        playSurah(surahNumber: offer.surahNumber, surahName: offer.surahName)
    }
    
    /// Whether the interruption that began paused a recitation that was playing (R2).
    private var resumeAfterInterruption = false

    /// A random reciter who RECORDED the surah (a partial reciter such as Dibirov, 24 surahs, or
    /// Minshawi 1387, 26, used to be picked and then fail with "has not recorded this surah"), from
    /// the displayed riwayah's reciters when any carry it, else from any who do (Quality Guide R3).
    /// Nil surah: any reciter of the displayed riwayah.
    static func randomReciter(recording surah: Int?, displayQiraah: String?) -> Reciter? {
        let display = Settings.Riwayah.canonicalTag(displayQiraah ?? "")
        let carrying = reciters.filter { surah.map($0.carriesSurah) ?? true }
        let sameRiwayah = carrying.filter { Settings.Riwayah.canonicalTag($0.qiraah ?? "") == display }
        return (sameRiwayah.isEmpty ? carrying : sameRiwayah).randomElement()
    }

    @objc private func handleInterruption(notification: Notification) {
        guard
            let user = notification.userInfo,
            let tVal = user[AVAudioSessionInterruptionTypeKey] as? UInt,
            let type = AVAudioSession.InterruptionType(rawValue: tVal)
        else { return }

        // Interruption notifications arrive on the session's own queue, not main. Everything below mutates
        // @Published state - the same discipline the KVO observers in this file already follow.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            switch type {
            case .began:
                #if os(watchOS)
                // The system deactivated our session for the interrupting audio. The flag must reflect that,
                // or the resume below would "play" into a dead session and produce silence.
                self.audioSessionActivated = false
                #endif
                // Only what THIS player was sounding is paused, and later resumed: the same shared session
                // carries the adhan player, its preview, the qiraat variants and the letter voice, and
                // their interruptions set `isPaused` with no player loaded (the bar came back over silence),
                // while a recitation the reader had PAUSED started by itself after a call (R2).
                // A recitation still loading counts: it became ready in the middle of the call, and the
                // bar said playing over silence once the call ended.
                self.resumeAfterInterruption = (self.player != nil || self.queuePlayer != nil || self.pendingRepeatFetch != nil)
                    && (self.isPlaying || self.isAwaitingFirstSound) && !self.isPaused
                guard self.resumeAfterInterruption else { return }
                self.pause()
                self.idleTimerSet(false)

            case .ended:
                guard self.resumeAfterInterruption else { return }
                self.resumeAfterInterruption = false
                if let opts = user[AVAudioSessionInterruptionOptionKey] as? UInt,
                   AVAudioSession.InterruptionOptions(rawValue: opts).contains(.shouldResume) {
                    self.resume()
                }

            @unknown default:
                break
            }
            self.updateNowPlayingInfo()
        }
    }
    
    /// Pauses when the current output route disappears (wired headphones unplugged, Bluetooth device
    /// off). Other route changes - a new device connecting, category renegotiation - are left alone.
    @objc private func handleRouteChange(notification: Notification) {
        guard
            let info = notification.userInfo,
            let reasonValue = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
            let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue),
            reason == .oldDeviceUnavailable
        else { return }

        // Route notifications arrive on the session's queue; @Published mutations hop to main, same as
        // the interruption handler above.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            #if os(watchOS)
            // The headphones are gone, and with them the only route a long-form session can use. The
            // session is chosen again at the next Play, which finds no headphones and takes the Watch's
            // own speaker. Kept, Play after the AirPods went back in their case reused the long-form
            // session and was silent until Stop (2026-12-25). Paused or playing alike, so before the guard.
            self.audioSessionActivated = false
            #endif
            // A recitation still loading counts: unplugged in that moment, it began out loud a few
            // seconds later.
            guard self.isPlaying || self.isAwaitingFirstSound else { return }
            self.pause()
            self.updateNowPlayingInfo()
        }
    }

    /// The audio server restarted (rare, but real): the session and every player object are invalid.
    /// Tear down to a clean stopped state so the next tap starts fresh instead of playing into a corpse.
    @objc private func handleMediaServicesReset(notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            #if os(watchOS)
            self.audioSessionActivated = false
            #endif
            if self.isPlaying || self.isPaused || self.isLoading {
                self.stop()
            }
        }
    }

    private func setupRemoteTransportControls() {
        let cmd = MPRemoteCommandCenter.shared()
        
        // MPRemoteCommand handlers are invoked on a MediaPlayer queue, not main. The guards read state to
        // decide the returned status (a benign racy read); every MUTATION of @Published state and every
        // player call hops to main, matching the discipline the KVO observers in this file follow.
        cmd.playCommand.addTarget { [unowned self] _ in
            // Nothing loaded (after a stop, or a bar left over from another player's interruption): a
            // Play here set `isPlaying` over silence (R2).
            guard !isPlaying, player != nil || queuePlayer != nil else { return .commandFailed }
            // The bar's own Play: a copy of it here left a Pause asked for while the surah loaded
            // standing, so Play from the lock screen was undone the moment the surah arrived.
            DispatchQueue.main.async { self.resume() }
            return .success
        }

        cmd.pauseCommand.addTarget { [unowned self] _ in
            guard isPlaying else { return .commandFailed }
            DispatchQueue.main.async { self.pause() }
            return .success
        }

        cmd.stopCommand.addTarget { [unowned self] _ in
            guard isPlaying else { return .commandFailed }
            DispatchQueue.main.async {
                self.pause()
                self.isPlaying = false
                self.isPaused = false
            }
            return .success
        }

        cmd.previousTrackCommand.addTarget { [unowned self] _ in
            DispatchQueue.main.async { self.skipBackward() }
            return .success
        }
        cmd.nextTrackCommand.addTarget { [unowned self] _ in
            DispatchQueue.main.async { self.skipForward() }
            return .success
        }

        cmd.skipBackwardCommand.addTarget { [unowned self] _ in
            guard player != nil else { return .commandFailed }
            DispatchQueue.main.async { self.skipBackward() }
            return .success
        }
        cmd.skipForwardCommand.addTarget { [unowned self] _ in
            guard player != nil else { return .commandFailed }
            DispatchQueue.main.async { self.skipForward() }
            return .success
        }
        cmd.skipBackwardCommand.isEnabled = false
        cmd.skipForwardCommand.isEnabled = false
        cmd.skipBackwardCommand.preferredIntervals = []
        cmd.skipForwardCommand.preferredIntervals = []
        // Keep every system surface on previous/next controls instead of +/- seconds. Set once here
        // (Phase 10.6): `updateNowPlayingInfo` rewrote these six flags on every ayah advance, pause,
        // seek and repeat, each a MediaRemote round trip for a value that never changes.
        cmd.previousTrackCommand.isEnabled = true
        cmd.nextTrackCommand.isEnabled = true

        cmd.changePlaybackPositionCommand.addTarget { [unowned self] evt in
            guard
                let e = evt as? MPChangePlaybackPositionCommandEvent,
                player != nil
            else { return .commandFailed }
            let target = e.positionTime
            // Through `seek(toSeconds:)` like every in-app seek: one seek at a time on the item (two
            // quick lock-screen scrubs over a stream put two in flight, the MediaToolbox hang), the
            // timescale-600 target, and a now-playing write that reports the sought time instead of a
            // `lastKnownSeconds` the periodic observer had not moved yet.
            DispatchQueue.main.async { self.seek(toSeconds: target) }
            return .success
        }
    }
    
    /// Back, in the app and from Control Center alike: ONE tap restarts what is playing (a surah, an
    /// ayah at its first repeat, a range ayah at its first pass), a SECOND within 1.5 s goes back one
    /// (the previous surah / ayah / ayah of the range). The same rule in every mode (Abu, 2026-10-23:
    /// "be consistent with going back and forward... resets to the beginning 1/X but if I do it twice
    /// then it goes back"). Before: the ayah modes went straight to the previous ayah from Control
    /// Center, a range went straight to the previous ayah everywhere, and an in-app ayah restart
    /// waited 0.4 s and kept the repeat count where it was (x3/5) instead of starting over.
    func skipBackward() {
        if isPlayingCustomRange { customRangeSkipBackward(); return }
        guard player != nil else { return }
        isPlayingSurah ? surahSkipBackward() : ayahSkipBackward()
    }
    /// Forward: the next surah / ayah / ayah of the range, with no restart step. A back tap before it
    /// is forgotten: Back, Next, Back inside 1.5 s counted the third tap as the second of a pair and
    /// left the new ayah for the one before it, where a lone tap restarts what is playing.
    func skipForward() {
        resetBackTaps()
        if isPlayingCustomRange { customRangeSkipAyah(by: 1); return }
        guard player != nil else { return }
        isPlayingSurah ? surahSkipForward() : ayahSkipForward(continueRecitation: continueRecitationFromAyah)
    }

    /// Counts a back tap: true for the second tap within 1.5 s of the first, which goes back one;
    /// false for a lone tap, which restarts. The window is 1.5 s (was 0.75 s) so the second tap is
    /// easy to land from Control Center / the Lock Screen / Notification Center, where taps are slower.
    /// `now` is injectable for `QuranPlayerBackTapTests`.
    func consumeBackTap(at now: Date = Date()) -> Bool {
        if let last = backButtonClickTimestamp, now.timeIntervalSince(last) < 1.5 {
            backButtonClickCount += 1
        } else {
            backButtonClickCount = 1
        }
        backButtonClickTimestamp = now
        guard backButtonClickCount >= 2 else { return false }
        resetBackTaps()
        return true
    }

    /// Forgets the back taps counted so far: the next one is a lone tap again.
    private func resetBackTaps() {
        backButtonClickCount = 0
        backButtonClickTimestamp = nil
    }

    /// Seeks what is playing back to its start and keeps it playing. The resume stands down when a
    /// new player has replaced this one meanwhile (a second back tap landed during the seek), or when
    /// its queue has moved off the item that was restarted.
    ///
    /// Through `seek(toSeconds:)`, never a bare `seek(to:)`: a bare one put a second seek on the item
    /// beside a +/-10 s or scrubber seek still in flight (the shape of the 15-minute MediaToolbox hang),
    /// and that seek's completion then issued its own pending target, undoing the restart. There the
    /// restart is the later target and wins; the completion runs on main, and only for this player.
    private func restartCurrentItem() {
        guard let current = player else { return }
        let item = current.currentItem
        pause()
        seek(toSeconds: 0) { [weak self, weak current, weak item] in
            guard let self, let current, self.player === current, current.currentItem === item else { return }
            self.resume()
        }
        updateNowPlayingInfo()
    }

    /// The previous ayah, with the running scope, its original bound and the repeat count kept.
    private func ayahGoToPreviousAndPlay() {
        guard let s = currentSurahNumber, let a = currentAyahNumber else { return }
        let repeatCountToKeep = carriedAyahRepeatCount(continueRecitation: continueRecitationFromAyah)
        if a > 1 {
            // Keeps the running scope and its original bound (see `ayahSkipBackward`).
            let scope = continueScope
            let bound = continueBound
            playAyah(
                surahNumber: s,
                ayahNumber: a - 1,
                continueRecitation: continueRecitationFromAyah,
                continueScope: scope,
                repeatCount: repeatCountToKeep,
                surahPasses: surahPassesLeft
            )
            if continueRecitationFromAyah { continueBound = bound }
        }
    }
    
    // MARK: - Recitation speed (RecitationSpeed.swift)

    /// The listener's speed as a player rate. The watch always recites at 1×: its card has no
    /// control to show or change the speed with.
    var recitationRate: Float {
        #if os(iOS)
        return Float(RecitationSpeed.nearest(to: settings.recitationSpeed))
        #else
        return 1
        #endif
    }

    /// Changes the speed of this recitation and of every later one (the Speed menu on the Now
    /// Playing bar). A player that is running, or waiting on the network to run, takes the new rate
    /// at once. One that is paused or still loading is left alone, because writing `rate` to it IS
    /// a play: it starts at the new speed when it starts (`playAtSpeed`, and the fast starts).
    func setRecitationSpeed(_ speed: Double) {
        let speed = RecitationSpeed.nearest(to: speed)
        if settings.recitationSpeed != speed { settings.recitationSpeed = speed }
        guard let p = player else { return }
        let rate = recitationRate
        if p.defaultRate != rate { p.defaultRate = rate }
        if p.rate != 0, p.rate != rate { p.rate = rate }
        // The lock screen draws its bar from the rate it was last told.
        updateNowPlayingInfo()
    }

    /// `play()` at the listener's speed. `play()` starts at the player's `defaultRate`, which is
    /// brought up to date first: the speed may have changed while this player sat paused, or
    /// under it (a restore, a reset).
    private func playAtSpeed(_ p: AVPlayer?) {
        guard let p else { return }
        let rate = recitationRate
        if p.defaultRate != rate { p.defaultRate = rate }
        p.play()
    }

    /// How long before a surah's end the next one is readied, in seconds of AUDIO. The lead is
    /// meant in clock time, and at 2× ten seconds of audio pass in five, so a faster recitation
    /// starts sooner. Never later than at normal speed: a slow one only gains time.
    static func prewarmLead(_ base: TimeInterval, rate: Float) -> TimeInterval {
        base * Double(max(1, rate))
    }

    func pause(saveInfo: Bool = true) {
        if saveInfo { saveLastListenedSurah(); saveLastListenedAyah(immediate: true) }
        player?.pause()
        // Nothing is loaded yet while a repeat's first file downloads: remember the pause for the
        // item that is about to arrive (see `pausedDuringRepeatFetch`). The same while the item itself is
        // loading: a surah's Pause between a tap on Next and its first sound was forgotten, and it began
        // playing anyway (2026-12-25).
        if isAwaitingFirstSound { pausedDuringRepeatFetch = true }
        // No withAnimation: the now-playing inset animates its own appearance via `.animation(value:)`, and
        // isPlaying||isPaused stays true across pause/resume so nothing should move. A global withAnimation
        // here also sweeps the player's follow-up KVO/time updates into the same transaction (the weird
        // resume glitch) and animates the whole List that observes play state.
        isPlaying = false; isPaused = true
        updateNowPlayingInfo()
        idleTimerSet(false)
    }
    func resume() {
        installAudioInfrastructureIfNeeded()
        pausedDuringRepeatFetch = false
        #if os(iOS)
        // On a session set up for playback, whoever last had it. Play tapped while the in-app adhan sounded
        // stopped the adhan and went on under the adhan's `.ambient`: muted by the ringer switch and stopped
        // when the phone locked, with the bar still saying playing (2026-12-25). `resumeAfterAdhan` always
        // did this; a tap did not. On the serial lane, so the start below queues behind it.
        setupAudioSession()
        #endif
        // The flags first: on the watch a session already up runs the start at once, inside this call, and
        // it used to find `isPlaying` still false from the pause and give up. Pause, then Play, showed
        // playing over silence (2026-12-25).
        isPlaying = true; isPaused = false
        whenAudioSessionReady { [weak self] in
            // On iOS the start lands a lane round trip later: a pause or a stop that got in first wins, or
            // the bar would read paused over audio.
            guard let self, self.isPlaying else { return }
            self.playAtSpeed(self.player)
        }
        updateNowPlayingInfo()
        idleTimerSet(true)
    }

    #if os(iOS)
    /// The foreground adhan handing the recitation back (`ForegroundAdhanPlayer.resumeRecitation`).
    /// It used to be a bare `resume()` (2026-10-04), which was wrong twice:
    ///   * a recitation the listener STOPPED during the adhan came back as a playing bar over
    ///     silence, because `resume()` flips `isPlaying` whether or not anything is loaded;
    ///   * the adhan leaves the shared session on `.ambient` unless "Play In-App Adhan in Silent
    ///     Mode" is on, and nothing put `.playback` back, so the resumed recitation was muted by the
    ///     ringer switch and stopped when the phone locked, with the bar still saying playing.
    /// Only what the adhan paused is resumed (still paused, and either loaded or still fetching a
    /// repeat's first file), on a session set up for playback again.
    private func resumeAfterAdhan() {
        guard isPaused, player != nil || pendingRepeatFetch != nil else { return }
        setupAudioSession()
        resume()
    }
    #endif

    func seek(by seconds: Double) {
        guard player != nil else { return }
        let current = lastKnownSeconds   // never `currentTime()` on main (see `lastKnownSeconds`)
        guard current.isFinite else { return }
        seek(toSeconds: current + seconds)
    }

    /// Seeks the playing item to `seconds`, clamped to [0, duration] so a skip near either end can't seek
    /// negative or past the item. The ±10 s buttons come through here, and so does the big player's
    /// scrubber, which passes `completion` (run on main once the seek lands) to let go of the position
    /// it was showing without the bar jumping back for a tick.
    func seek(toSeconds seconds: Double, completion: (() -> Void)? = nil) {
        guard let p = player, seconds.isFinite else { completion?(); return }
        // One seek at a time on the item. Two in flight (a double tap on the position slider) had the
        // first's completion read `currentTime()` under the item's MediaToolbox lock while the second
        // seek held it, and the main thread sat in that mutex for 15 minutes (sampled on the iPad
        // stress walk, 2026-10-13; the unexplained 15-minute Mac freeze of 10-12 had an ayah playing
        // too). The later target waits for the one in flight and then wins; its completion runs then.
        if seekInFlight {
            pendingSeek?.completion?()
            pendingSeek = (seconds, completion)
            return
        }
        var target = seconds
        if let item = p.currentItem {
            let dur = CMTimeGetSeconds(item.duration)
            if dur.isFinite, dur > 0 { target = min(target, dur) }
        }
        target = max(0, target)
        // Timescale 600, not 1: a timescale of 1 quantizes the seek to whole seconds.
        seekInFlight = true
        let sought = target
        lastKnownSeconds = target   // the scrubber lands at once; the observer confirms when the seek does
        p.seek(to: CMTime(seconds: target, preferredTimescale: 600)) { _ in
            // AVPlayer invokes seek completions on an internal queue - hop before touching
            // published/persisted state (same as the Control Center scrub handler does).
            DispatchQueue.main.async {
                guard self.player === p else { return }   // the player was replaced meanwhile
                self.seekInFlight = false
                // The time asked for, never `currentTime()` here: that read takes the item's lock.
                self.updateNowPlayingInfo(elapsed: sought); self.saveLastListenedSurah(); self.saveLastListenedAyah()
                completion?()
                if let next = self.pendingSeek {
                    self.pendingSeek = nil
                    self.seek(toSeconds: next.seconds, completion: next.completion)
                }
            }
        }
    }
    
    /// Ends a custom range's bookkeeping: its token (so its late fetches are ignored, R4), its
    /// prefetch chain (R6), the flag and every published range field. Only `stop()` used to do this
    /// (2026-10-04), so a surah or an ayah started over a running range, with no stop in between,
    /// kept `isPlayingCustomRange`: the bar went on drawing the range's "Ayahs 1-5" lines under the
    /// new playback, and Next or Previous (bar, lock screen, CarPlay, headphones) went to
    /// `customRangeSkipAyah`, which threw the new playback away and restarted the OLD range.
    /// `playSurah` and `beginAyahPlayback` call it too. A no-op, with no publish, when no range is set.
    private func resetCustomRangeState() {
        PlaybackAudioCache.shared.cancelPrefetch()
        customRangeToken = UUID()
        setIfChanged(\.isPlayingCustomRange, false)
        customRangeSequence = []
        customRangeSurahNumber = 0
        customRangeSurahName = ""
        setIfChanged(\.customRangeStartAyah, nil)
        setIfChanged(\.customRangeEndAyah, nil)
        setIfChanged(\.customRangeStartSurahNumber, nil)
        setIfChanged(\.customRangeEndSurahNumber, nil)
        customRangeAyahCount = 1
        setIfChanged(\.customRangeRepeatPerAyah, 1)
        setIfChanged(\.customRangeRepeatSection, 1)
        setIfChanged(\.customRangeCurrentIndex, nil)
        setIfChanged(\.customRangeTotalItems, nil)
        setIfChanged(\.customRangeCurrentRepeatWithinAyah, nil)
        setIfChanged(\.customRangeRepeatSectionIndex, nil)
        customRangeLoops = false
        customRangeFetchesFirst = false
        customRangeItemPositions = [:]
        customRangeItemFailureObservers = [:]
        customRangeAwaitedPosition = nil
        customRangeLastPosition = nil
        customRangeRecoveries = [:]
    }

    func stop() {
        pendingRepeatFetch = nil
        pausedDuringRepeatFetch = false
        withWordTracker { $0.stop() }
        cancelSurahCopy()
        didHandleSingleAyahEnd = false
        repeatCount = 1
        repeatRemaining = 1
        ayahRepeatCount = 1
        ayahRepeatRemaining = 1
        continueAyahItemNumbers.removeAll()
        // Cleared here too, not only in playSurah/playCustomRange (Abu, 2026-10-05: "play ayah was
        // acting a little glitched"). skipForward/skipBackward feed this flag straight back into a
        // fresh playAyah, so a value left over from a finished recitation decided how the NEXT one
        // behaved: a Play This Ayah after a Play From Ayah could keep going, and vice versa.
        continueRecitationFromAyah = false
        // The scope goes with the flag, for exactly the same reason: a `.forever` or `.juz` left over
        // from a finished recitation would otherwise decide how the next Play From Ayah ends.
        continueScope = .surah
        continueBound = nil
        surahPassesLeft = 0
        // A next-ayah download still in flight belongs to the recitation being stopped.
        continueToken = UUID()
        continueAwaitedPosition = nil
        continueItemFailureObservers.removeAll()
        continueFailedOnce.removeAll()
        // A back tap on the recitation being stopped is not the first of a pair for the next one.
        resetBackTaps()
        // A recitation stopped DURING a call is not resumed when the call ends: the flag is armed at
        // `.began` and only `.ended` cleared it, so the bar came back "playing" over no player (R2,
        // through the stop door).
        resumeAfterInterruption = false

        // Persist position OUTSIDE withAnimation: these write @AppStorage-backed settings, which republish
        // observing screens (e.g. SurahView). Animating that republish mid-scroll makes the reading view
        // visibly "jump"/scroll a little when playback ends, so keep the save un-animated.
        saveLastListenedSurah()
        saveLastListenedAyah(immediate: true)
        // After the save it guards, not before: the save above must still see a Bismillah as one.
        isPlayingBismillah = false

        // No withAnimation here (or anywhere in the player). All animation is view-driven: the now-playing
        // views carry their own `.animation(value:)` so transitions are scoped and never animate the List.
        isLoading = false

        player?.currentItem?.cancelPendingSeeks()
        player?.currentItem?.asset.cancelLoading()

        player?.pause()
        removeAllObservers()
        discardPrewarm()

        // Retire the players through locals: releasing the last reference inside the stored-property
        // write would run AVPlayer's dealloc while the exclusive access is still open (the shape of
        // the achievement-banner exclusivity crash). With observers already removed the dealloc calls
        // no app code today; the locals keep that true even if a future observer slips past
        // `removeAllObservers()`. They release when this scope ends, after every access has closed.
        let retiringPlayer = player
        let retiringQueue = queuePlayer
        player = nil
        queuePlayer = nil
        // Each of these is a `@Published` write, and a publish each (Phase 10.6): a stop from an
        // already-idle state (the item-ended KVO, a second tap) used to fire fourteen publishes for
        // no change. Assign only what differs; the end state is identical.
        setIfChanged(\.currentSurahNumber, nil)
        setIfChanged(\.currentAyahNumber, nil)
        setIfChanged(\.isPlayingSurah, false)
        setIfChanged(\.isPlaying, false)
        setIfChanged(\.isPaused, false)
        // A stopped range's ayahs stop downloading, and its late fetches are ignored (R4, R6).
        resetCustomRangeState()
        surahRepeatSwapPending = false

        updateNowPlayingInfo(clear: true)

        #if os(watchOS)
        // On main, BEFORE the background hop: these are also mutated by main-thread activation
        // callbacks, so resetting them from the global queue was a data race.
        audioSessionActivated = false
        pendingSessionStarts = []
        #endif

        deactivateAudioSession()   // hops to AudioSessionLane itself

        self.idleTimerSet(false)
        _ = retiringPlayer
        _ = retiringQueue
    }
    
    private func removeAllObservers() {
        withWordTracker { $0.stop() }
        notificationObservers.forEach(NotificationCenter.default.removeObserver)
        notificationObservers.removeAll()
        queuePlayerItemObserver = nil
        statusObserver = nil
        bufferingObserver = nil
        bufferingReasonObserver = nil
        bufferingSpinnerWork?.cancel()
        bufferingSpinnerWork = nil
        bufferingRaisedLoading = false
        bufferingWasWaiting = false
        // The time observer was added to the current `player`; always removed here before `player` is
        // reassigned/nilled, so it's removed from the same instance it was added to (never crashes).
        if let obs = surahTimeObserver {
            player?.removeTimeObserver(obs)
            surahTimeObserver = nil
        }
    }
    
    private var repeatCount: Int = 1
    private var repeatRemaining: Int = 1
    private var playbackReciter: Reciter?

    /// "Repeat forever" for an ayah, a surah or a custom range's whole section (Abu, 2026-09-26: "have
    /// an infinite option"). The countdowns below simply never reach the last pass; a custom range
    /// builds ONE pass and wraps (never an expanded sequence).
    static let infiniteRepeat = Int.max

    /// How far a "Play From Ayah" carries (Abu, 2026-10-07: "it becomes a menu and then theres play til
    /// end of page, or end of surah or end of juz or end of infinitely"). Before this the continue path
    /// had exactly one shape - run to the surah's last ayah and stop - so `.surah` is the old behaviour
    /// and stays the default everywhere a caller does not choose.
    ///
    /// `.page` and `.juz` resolve their LAST ayah once, when playback begins (`resolveContinueBound`),
    /// rather than being re-derived per advance: the bound is a property of where you started, and a
    /// page/juz lookup on every ayah hand-off would re-scan the pack mid-recitation.
    ///
    /// `.juz` and `.forever` CROSS SURAHS (Abu's explicit choice): a juz spans surahs, and "forever" that
    /// stopped at a surah end would be indistinguishable from `.surah`. `.forever` ends at the end of
    /// An-Nas rather than wrapping to Al-Fatihah - it is "finish the Quran from here", not a loop.
    enum ContinueScope: String, Equatable {
        case page, surah, juz, forever
    }

    /// The scope of the running continue-from-ayah recitation, and the ayah it ends on.
    ///
    /// Held apart from `continueRecitationFromAyah` (which only says WHETHER to carry on) because the
    /// three advance sites all need to ask the same question - "is this ayah the last one?" - and a
    /// resolved `(surah, ayah)` bound answers it without re-reading page/juz tables. `nil` bound means
    /// unbounded within the scope's own rule (`.surah` stops at `numberOfAyahs`, `.forever` at 114).
    private var continueScope: ContinueScope = .surah
    private var continueBound: (surahNumber: Int, ayahNumber: Int)?

    /// A download started for a repeat that playback is waiting on. Any new playback, or stop, clears
    /// it, so a fetch that lands late cannot start audio the user has already moved on from.
    private var pendingRepeatFetch: UUID?

    /// Pause was asked for while `pendingRepeatFetch` was still downloading: the item then loads
    /// and waits for Play. Its ready callback used to start it over the pause (2026-10-04). Set by
    /// `pause()`, cleared by `resume()`, by `stop()` and by any new play, read once by the ready
    /// callback (`takePauseRequestedWhileFetching`).
    private var pausedDuringRepeatFetch = false

    /// A recitation was asked for and nothing of it can sound yet: its file is being fetched, or its item
    /// is loading. Not a stall, which raises `isLoading` too, over an item that is ready.
    fileprivate var isAwaitingFirstSound: Bool {
        pendingRepeatFetch != nil || (isLoading && player?.currentItem.map { $0.status != .readyToPlay } ?? false)
    }

    private func takePauseRequestedWhileFetching() -> Bool {
        guard pausedDuringRepeatFetch else { return false }
        pausedDuringRepeatFetch = false
        return true
    }

    /// Silences and releases what was sounding while a repeat's first file downloads (2026-10-04).
    /// Both fetch-first starts used to return with the old player still playing, the ayah one with
    /// its observers already removed: a surah went on under the new ayah's spinner for as long as
    /// the download took, and nothing handled it when it ended. The start that follows the fetch
    /// builds its own player, so nothing is lost by letting this one go now.
    private func retirePlayersForPendingFetch() {
        player?.pause()
        removeAllObservers()
        discardPrewarm()
        // Through locals, as in `stop()`.
        let retiringPlayer = player
        let retiringQueue = queuePlayer
        player = nil
        queuePlayer = nil
        _ = retiringPlayer
        _ = retiringQueue
    }

    /// The copy of a repeating surah still downloading behind its first pass.
    private var surahCopyFetch: URL?

    /// Cancels that copy unless it is `keeping` (the same surah starting again), so leaving a long
    /// surah early does not go on to download all of it.
    private func cancelSurahCopy(keeping remote: URL? = nil) {
        guard let inFlight = surahCopyFetch, inFlight != remote else { return }
        surahCopyFetch = nil
        PlaybackAudioCache.shared.cancel(inFlight)
    }

    private func repeatSuffix(total: Int, remaining: Int) -> String {
        guard total > 1 else { return "" }
        let index = max(1, total - remaining + 1)
        return total == Self.infiniteRepeat ? " (x\(index)/\u{221E})" : " (x\(index)/\(total))"
    }

    /// Who is heard: the reciter, the voice reading the meaning ("Urdu: Shamshad Ali Khan"), or both.
    private func ayahNowPlayingReciterName(for reciter: Reciter) -> String {
        guard !isPlayingBismillah, let voice = meaningVoice else { return recitationReciterName(for: reciter) }
        return settings.translationVoiceArabicFirst
            ? recitationReciterName(for: reciter) + " + " + voice.languageName
            : "\(voice.languageName): \(voice.reader ?? voice.translation)"
    }

    private func recitationReciterName(for reciter: Reciter) -> String {
        if reciter.defaultToMinshawi {
            return Reciter.minshawiAyahFallbackName.markedName
        }
        // Mujawwad/Muallim variants with no per-ayah recording in that style play the reciter's Murattal - 
        // show that during ayah/range playback so the label matches what's actually heard.
        if let note = reciter.ayahMurattalStyleNote {
            return note.markedName
        }
        return reciter.displayNameForNowPlaying
    }

    /// `surah`, when known, narrows a Random Reciter pick to reciters who recorded it.
    private func resolvedSelectedReciter(forSurah surah: Int? = nil) -> Reciter? {
        if settings.reciter == Settings.randomReciterName {
            return Self.randomReciter(recording: surah, displayQiraah: settings.displayQiraahForArabic)
        }

        // A saved reciter the catalog no longer carries reverts to the default instead of failing.
        settings.revertToDefaultReciterIfMissing()
        return settings.resolvedSelectedReciterIgnoringRandom()
    }

    /// False when a check failed on the spot (the failure is then on its way to the alert, which is
    /// raised a main-queue turn later, so a caller cannot read it yet); true when playback started.
    /// CarPlay branches on it (2026-10-04): it read `showInternetAlert` straight after the call, which
    /// was never set yet, so a failed Sunnah recitation still queued its next surahs.
    @discardableResult
    func playSurah(
        surahNumber: Int,
        surahName: String,
        certainReciter: Bool = false,
        skipSurah: Bool = false,
        repeatCount: Int = 1,
        fromHistory: Bool = false
    ) -> Bool {
        installAudioInfrastructureIfNeeded()
        pendingRepeatFetch = nil
        pausedDuringRepeatFetch = false
        guard (1...114).contains(surahNumber) else {
            presentPlaybackFailure(String(localized: "This surah could not be found. Please select a valid surah and try again."))
            return false
        }

        // With a voice reading the meaning, the surah plays ayah by ayah. Not a resumed surah: its place is a
        // time in the reciter's own file of it.
        if !certainReciter, playSurahWithMeaning(surahNumber: surahNumber, repeatCount: repeatCount) { return true }

        // Every guard BEFORE any state changes: the state used to be switched to the new surah first,
        // so a failed Play (a reciter who never recorded it, offline with nothing on disk) left the
        // previous recitation playing while the bar said stopped, and when that surah ended playback
        // continued from the FAILED surah plus one (Quality Guide R1). A failure now stops the old
        // player too (`presentPlaybackFailure`).
        guard let reciterPref = resolvedSelectedReciter(forSurah: surahNumber) else {
            presentPlaybackFailure(String(localized: "The selected reciter could not be found. Please choose another reciter in settings."))
            return false
        }
        let reciter: Reciter
        if certainReciter, let lastReciter = settings.lastListenedSurah?.reciter {
            reciter = lastReciter
        } else {
            reciter = reciterPref
        }

        guard reciter.carriesSurah(surahNumber) else {
            presentPlaybackFailure(String(localized: "\(reciter.displayName) has not recorded this surah. Please choose another reciter for it."))
            return false
        }

        let remoteURLString = "\(reciter.surahLink)\(String(format: "%03d", surahNumber)).mp3"
        guard let remoteURL = URL(string: remoteURLString) else {
            presentPlaybackFailure(String(localized: "The recitation link appears invalid. Please try another reciter."))
            return false
        }

        // A downloaded surah first, then a copy an earlier REPEAT fetched (see `PlaybackAudioCache`).
        let localURL = reciterDownloadManager.localSurahURL(reciter: reciter, surahNumber: surahNumber)
            ?? PlaybackAudioCache.shared.localURL(for: remoteURL)
        let url = localURL ?? remoteURL

        // Offline with nothing on disk for this reciter: streaming can only end in the generic timeout
        // alert, so short-circuit to the "switch to a downloaded reciter" offer when one exists. If none
        // exists the stream is still attempted: reachability can be stale, and the reactive .failed
        // path below catches the honest outcome.
        if localURL == nil, !Self.isNetworkReachable,
           presentOfflineReciterOptions(surahNumber: surahNumber, surahName: surahName, failedReciter: reciter) {
            return false
        }

        // Not over a resume, where Last Listened is the place being resumed; unless it is the very surah that is
        // playing, whose place there is as old as its last pause: Play Last Listened took it back to its start.
        let last = settings.lastListenedSurah
        let resumesWhatPlays = !fromHistory && last?.surahNumber == currentSurahNumber && last?.reciter.id == playbackReciter?.id
        if !certainReciter || skipSurah || resumesWhatPlays { keepPlaceBeforeReplacing() }

        self.repeatCount = max(1, repeatCount)
        self.repeatRemaining = self.repeatCount

        settings.recordSurahPlayed(surahNumber)

        // Synchronous @Published writes coalesce into one view update on their own; no withAnimation needed
        // (it would animate the whole observing List, not just the now-playing inset).
        currentSurahNumber = surahNumber
        currentAyahNumber = nil
        surahPassesLeft = 0
        isPlayingSurah = true
        resumedReciterChoice = certainReciter ? settings.reciter : nil
        isPlayingBismillah = false
        // A range this surah replaces is over (see `resetCustomRangeState`).
        resetCustomRangeState()
        continueRecitationFromAyah = false
        continueScope = .surah
        continueBound = nil
        backButtonClickCount = 0
        playbackReciter = reciter
        cancelSurahCopy(keeping: remoteURL)

        // A surah that will REPEAT streams its first pass while one copy downloads behind it; every
        // later pass plays that copy instead of streaming the file again (Abu, 2026-09-26: "any time
        // it repeats it downloads only once and just replays it").
        if self.repeatCount > 1, localURL == nil, surahCopyFetch != remoteURL {
            surahCopyFetch = remoteURL
            PlaybackAudioCache.shared.fetch(remoteURL) { [weak self] _ in
                if self?.surahCopyFetch == remoteURL { self?.surahCopyFetch = nil }
            }
        }

        setupAudioSession()
        isLoading = true
        player?.pause(); removeAllObservers()

        // Retire the outgoing player via a local (see stop()) so its dealloc runs after the
        // `player = ...` write below closes, never inside it.
        let retiringPlayer = player
        // The queue an ayah-by-ayah recitation or a range ran on goes with it (2026-10-04). It
        // stayed set after a surah took over, so a range's late fetch still passed its
        // `queuePlayer === q` check, and the play and interruption guards counted it as loaded.
        let retiringQueue = queuePlayer
        queuePlayer = nil

        let startupBuffer: TimeInterval = localURL != nil ? localSurahStartupBuffer : remoteSurahStartupBuffer

        // Adopt a matching prewarmed (already-buffering) player for a gapless hand-off; otherwise build fresh.
        let item: AVPlayerItem
        // Not one that failed while it waited (the connection dropped near the end of the last surah): its
        // failure is never announced again, so the surah sat under the spinner for good.
        if let pre = prewarmedSurah, pre.surahNumber == surahNumber, pre.url == url, pre.item.status != .failed {
            prewarmedSurah = nil
            item = pre.item
            configureFastStartPlayer(pre.player, bufferDuration: startupBuffer)
            player = pre.player
        } else {
            discardPrewarm()
            let fresh = makeFastStartItem(url: url, bufferDuration: startupBuffer)
            let avPlayer = AVPlayer(playerItem: fresh)
            configureFastStartPlayer(avPlayer, bufferDuration: startupBuffer)
            item = fresh
            player = avPlayer
        }

        wireSurahPlayback(
            item: item,
            surahNumber: surahNumber,
            surahName: surahName,
            reciter: reciter,
            certainReciter: certainReciter,
            skipSurah: skipSurah,
            wasLocal: localURL != nil,
            remoteURL: remoteURL
        )
        _ = retiringPlayer
        _ = retiringQueue
        return true
    }

    /// Applies the "ready to play" transition for a surah item (used by the status observer and, when a
    /// prewarmed item is already ready, invoked directly since KVO doesn't fire for the current value).
    private func onSurahItemReady(surahNumber: Int, surahName: String, reciter: Reciter, certainReciter: Bool, skipSurah: Bool) {
        // Paused while it loaded: ready, and waiting for Play.
        let held = takePauseRequestedWhileFetching()
        if !held {
            whenAudioSessionReady(ifStillPlaying: true) { [weak self] in
                guard let self else { return }
                self.player?.playImmediately(atRate: self.recitationRate)
            }
        }
        // A repeat that moved onto its downloaded copy: the same playback continuing, so no second
        // history entry, no last-listened save and no resume seek.
        if surahRepeatSwapPending {
            surahRepeatSwapPending = false
            isLoading = false
            isPlaying = !held
            isPaused = held
            updateNowPlayingInfo()
            return
        }
        // Flip isLoading off in the SAME update that turns isPlaying on, otherwise there's a frame where all
        // of isLoading/isPlaying/isPaused are false and the control briefly flashes the play icon. Synchronous
        // @Published writes already coalesce into one view update, so no withAnimation is needed (it animated
        // the whole observing List); the inset's own `.animation(value:)` handles its appearance.
        isLoading = false
        isPlaying = !held
        isPaused = held
        // Words follow only a downloaded quran.com file (the tracker checks the item's URL).
        if let p = player, let item = p.currentItem {
            withWordTracker { $0.trackSurah(player: p, item: item, surah: surahNumber, reciter: reciter) }
        }
        nowPlayingTitle = String(localized: "Surah \(surahNumber): \(Surah.displayName(id: surahNumber, stored: surahName))") +
            repeatSuffix(total: repeatCount, remaining: repeatRemaining)
        nowPlayingReciter = reciter.displayNameForNowPlaying
        updateNowPlayingInfo()
        recordListeningHistory(surahNumber: surahNumber, surahName: surahName, reciter: reciter.displayNameWithEnglishQiraah)

        idleTimerSet(!held)

        var didResume = false
        // Not within a second of the end: a position an earlier build saved at the surah's full
        // length (see `saveLastListenedSurah`) plays from the start instead of ending at once.
        // Only a resume the listener asked for. A surah reached by the queue or by itself (`skipSurah`)
        // starts at its start: one queued behind itself began at the place the first copy was resumed
        // from, or, after Next, exactly where it had been (2026-12-26).
        if certainReciter, !skipSurah,
           let last = settings.lastListenedSurah,
           last.surahNumber == surahNumber,
           last.currentDuration > 1,
           !(last.fullDuration > 0 && last.currentDuration >= last.fullDuration - 1) {
            // Through `seek(toSeconds:)` (main-thread completion, one seek at a time): a +/-10 s tapped
            // as the resume began put a second seek on the item beside this one.
            seek(toSeconds: last.currentDuration)
            didResume = true
        }

        if !didResume && (!certainReciter || !skipSurah) {
            saveLastListenedSurah()
        }
    }

    /// Wires the status observer (+ already-ready fast path), end-of-item handler, and the prewarm timer for
    /// a surah player. Shared by fresh playback and prewarm adoption so behavior never diverges.
    private func wireSurahPlayback(item: AVPlayerItem, surahNumber: Int, surahName: String, reciter: Reciter, certainReciter: Bool, skipSurah: Bool, wasLocal: Bool = false, remoteURL: URL? = nil) {
        if let p = player { observeBuffering(of: p) }
        statusObserver = item.observe(\.status) { [weak self] itm, _ in
            guard let self = self else { return }
            DispatchQueue.main.async {
                // A callback queued for the surah that was playing when another started: it retitled
                // Now Playing, entered history and was saved as last listened (Quality Guide R5).
                guard itm === self.player?.currentItem else { return }
                switch itm.status {
                case .readyToPlay:
                    self.onSurahItemReady(surahNumber: surahNumber, surahName: surahName, reciter: reciter, certainReciter: certainReciter, skipSurah: skipSurah)
                case .failed:
                    // A cached copy that cannot play goes, so the next play fetches afresh.
                    PlaybackAudioCache.shared.discardCopies(of: itm)
                    // Only a CONNECTIVITY-shaped failure is the reactive offline signal (the reachability
                    // flag can miss captive/portal states, so those still offer downloaded reciters). A
                    // missing file (404) on a healthy connection must say so instead - the old blanket
                    // "check your internet" is exactly how a partial-mushaf reciter read as broken.
                    let kind = Self.classifyPlaybackError(itm.error)
                    let offlineShaped = kind == .offline || kind == .timeout || kind == .unknown
                    if wasLocal || !offlineShaped
                        || !self.presentOfflineReciterOptions(surahNumber: surahNumber, surahName: surahName, failedReciter: reciter) {
                        let details = self.playbackFailureDetails(for: itm.error, reciter: reciter,
                                                                  what: String(localized: "surah"), wasLocal: wasLocal)
                        self.presentPlaybackFailure(details.message, title: details.title)
                    }
                default:
                    break   // .unknown / still loading - wait for the next status change
                }
            }
        }
        // A prewarmed item may already be ready; KVO won't fire for the current value, so kick it now.
        if item.status == .readyToPlay {
            onSurahItemReady(surahNumber: surahNumber, surahName: surahName, reciter: reciter, certainReciter: certainReciter, skipSurah: skipSurah)
        }

        let obs = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item, queue: .main
        ) { [weak self] _ in
            guard let self = self, self.player?.currentItem === item else { return }

            if self.repeatRemaining > 1 {
                self.repeatRemaining -= 1

                if let n = self.currentSurahNumber, n == surahNumber {
                    self.nowPlayingTitle = String(localized: "Surah \(surahNumber): \(Surah.displayName(id: surahNumber, stored: surahName))") +
                        self.repeatSuffix(total: self.repeatCount, remaining: self.repeatRemaining)
                    self.updateNowPlayingInfo()
                }

                // The copy fetched during the first pass is on disk: loop on it, not the stream.
                if !wasLocal, let remoteURL, let cached = PlaybackAudioCache.shared.localURL(for: remoteURL) {
                    self.loopSurahOnCachedCopy(cached, surahNumber: surahNumber, surahName: surahName,
                                               reciter: reciter, certainReciter: certainReciter, skipSurah: skipSurah)
                    return
                }

                // Through `seek(toSeconds:)`, as the ayah repeat: one seek at a time, and a completion
                // on main that stands down once another player has taken over.
                self.seek(toSeconds: 0) {
                    // A pause that landed during the seek holds.
                    guard !self.isPaused else { return }
                    self.playAtSpeed(self.player)
                    self.isPlaying = true
                    self.updateNowPlayingInfo()
                }
                return
            }

            self.moveOn(fromSurah: self.currentSurahNumber, certainReciter: certainReciter)
        }
        notificationObservers.append(obs)

        // Prewarm the upcoming surah as the current one nears its end (gapless, like the next-ayah prefetch).
        if let p = player {
            let interval = CMTime(seconds: 1, preferredTimescale: 1)
            surahTimeObserver = p.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] _ in
                self?.maybePrewarmNextSurah(certainReciter: certainReciter)
            }
        }
    }

    /// What follows a surah that has played its last pass: the queue, then `reciteType`.
    private func moveOn(fromSurah number: Int?, certainReciter: Bool) {
        if playNextQueuedSurahIfAvailable(certainReciter: certainReciter) { return }

        // At the ends of the mushaf (surah 114 going forward, surah 1 going backward) there is nothing
        // to continue to. playNext/PreviousSurah just return there, which left the player sitting at
        // the end of the item with `isPlaying` still true - a stuck now-playing bar and a disabled idle
        // timer. Recitation is over: stop properly.
        let next: Surah?
        switch settings.reciteType {
        case "Continue to Previous": next = number.flatMap { recordedSurah(from: $0, step: -1, certainReciter: certainReciter) }
        case "End Recitation": next = nil
        default: next = number.flatMap { recordedSurah(from: $0, step: 1, certainReciter: certainReciter) }
        }
        guard let next else {
            stop()
            return
        }
        playSurah(surahNumber: next.id, surahName: next.nameTransliteration, certainReciter: certainReciter, skipSurah: true)
    }

    /// The surah a recitation goes on to by itself: the nearest one ahead (`step` 1) or behind (-1) that
    /// the reciter recorded, nil past the last. A partial reciter's surah used to end in "has not recorded
    /// this surah" with nobody having asked for one (2026-12-25).
    private func recordedSurah(from number: Int, step: Int, certainReciter: Bool) -> Surah? {
        let reciter = certainReciter ? settings.lastListenedSurah?.reciter
            : settings.reciter == Settings.randomReciterName ? nil : settings.resolvedSelectedReciterIgnoringRandom()
        return Self.recordedSurah(from: number, step: step) { reciter?.carriesSurah($0) ?? true }.flatMap(quranData.surah)
    }

    static func recordedSurah(from number: Int, step: Int, carries: (Int) -> Bool) -> Int? {
        var next = number + step
        while (1...114).contains(next) {
            if carries(next) { return next }
            next += step
        }
        return nil
    }

    /// True between swapping a repeating surah onto its cached copy and that item becoming ready.
    private var surahRepeatSwapPending = false

    /// Moves a repeating surah from its stream to the copy `PlaybackAudioCache` downloaded during the
    /// first pass: the same player, a local item, and the same end-of-item wiring, so every later pass
    /// is a replay from disk.
    private func loopSurahOnCachedCopy(_ local: URL, surahNumber: Int, surahName: String, reciter: Reciter,
                                       certainReciter: Bool, skipSurah: Bool) {
        guard let current = player else { return }
        let item = makeFastStartItem(url: local, bufferDuration: localSurahStartupBuffer)
        removeAllObservers()
        surahRepeatSwapPending = true
        current.replaceCurrentItem(with: item)
        wireSurahPlayback(item: item, surahNumber: surahNumber, surahName: surahName, reciter: reciter,
                          certainReciter: certainReciter, skipSurah: skipSurah, wasLocal: true)
    }

    /// The surah that will play after the current one ends - mirrors the end-of-item branch (queue first,
    /// then `reciteType`), excluding the repeat case (which replays the same surah).
    private func nextSurahDescriptor(certainReciter: Bool) -> (number: Int, name: String)? {
        if let queued = surahQueue.first {
            return (queued.surahNumber, queued.surahName)
        }
        guard let n = currentSurahNumber, settings.reciteType != "End Recitation",
              let s = recordedSurah(from: n, step: settings.reciteType == "Continue to Previous" ? -1 : 1,
                                    certainReciter: certainReciter) else { return nil }
        return (s.id, s.nameTransliteration)
    }

    /// Called from the surah time observer: once the current surah is within `surahPrewarmLeadTime` of the
    /// end (and not mid-repeat), build and start buffering the next surah's player so the hand-off is gapless.
    private func maybePrewarmNextSurah(certainReciter: Bool) {
        guard repeatRemaining <= 1 else { return }   // a repeat replays the same surah; nothing to prewarm
        guard let p = player, let item = p.currentItem else { return }
        let dur = CMTimeGetSeconds(item.duration)
        let cur = lastKnownSeconds   // never `currentTime()` on main (see `lastKnownSeconds`)
        guard dur.isFinite, dur > 0, cur.isFinite else { return }
        let remaining = dur - cur
        guard remaining > 0, remaining <= Self.prewarmLead(surahPrewarmLeadTime, rate: recitationRate) else { return }

        guard let next = nextSurahDescriptor(certainReciter: certainReciter) else { return }
        if prewarmedSurah?.surahNumber == next.number { return }   // already prewarmed
        prewarmNextSurah(number: next.number, name: next.name)
    }

    private func prewarmNextSurah(number: Int, name: String) {
        discardPrewarm()
        // A second AVPlayer buffering a whole surah is memory a 3 GB device does not have to spare
        // (Phase 5 step 13); the hand-off there is a plain load, a beat of silence at worst.
        guard !PerformanceProfile.isLowEndDevice else { return }
        guard let reciter = playbackReciter ?? resolvedSelectedReciter() else { return }
        let localURL = reciterDownloadManager.localSurahURL(reciter: reciter, surahNumber: number)
        let remote = URL(string: "\(reciter.surahLink)\(String(format: "%03d", number)).mp3")
        guard let url = localURL ?? remote else { return }

        let buffer = localURL != nil ? localSurahStartupBuffer : remoteSurahStartupBuffer
        let item = makeFastStartItem(url: url, bufferDuration: buffer)
        let pre = AVPlayer(playerItem: item)
        // Stall recovery on, like every recitation player (`configureFastStartPlayer`, which also runs
        // again when this player is adopted).
        pre.automaticallyWaitsToMinimizeStalling = true
        pre.pause()   // attaching the item to a player starts buffering even while paused
        prewarmedSurah = PrewarmedSurah(
            surahNumber: number,
            surahName: name,
            reciterSurahLink: reciter.surahLink,
            url: url,
            player: pre,
            item: item
        )
    }

    /// Tears down any prewarmed (but not yet promoted) surah player.
    private func discardPrewarm() {
        prewarmedSurah?.player.pause()
        prewarmedSurah?.item.asset.cancelLoading()
        prewarmedSurah = nil
    }

    func addSurahToQueue(surahNumber: Int, surahName: String) {
        guard (1...114).contains(surahNumber) else { return }
        let resolvedName = quranData.surah(surahNumber)?.nameTransliteration ?? surahName
        surahQueue.append(SurahQueueItem(surahNumber: surahNumber, surahName: resolvedName))
    }

    /// Puts surahs at the head of the queue, ahead of anything already waiting: the rest of a recitation
    /// that spans several surahs (CarPlay's Sunnah Recitations: al-Insan after as-Sajdah). A copy of one
    /// already queued moves up rather than playing twice.
    func queueSurahsNext(_ surahNumbers: [Int]) {
        let numbers = surahNumbers.filter { (1...114).contains($0) }
        guard !numbers.isEmpty else { return }
        let items = numbers.map {
            SurahQueueItem(surahNumber: $0, surahName: quranData.surah($0)?.nameTransliteration ?? "Surah \($0)")
        }
        surahQueue = items + surahQueue.filter { !numbers.contains($0.surahNumber) }
    }

    func removeQueuedSurah(id: UUID) {
        surahQueue.removeAll { $0.id == id }
    }

    func clearSurahQueue() {
        surahQueue.removeAll()
    }

    @discardableResult
    private func playNextQueuedSurahIfAvailable(certainReciter: Bool) -> Bool {
        guard !surahQueue.isEmpty else { return false }
        let next = surahQueue.removeFirst()
        playSurah(
            surahNumber: next.surahNumber,
            surahName: next.surahName,
            certainReciter: certainReciter,
            skipSurah: true
        )
        return true
    }
    
    // The surah's repeat ends with the surah (`playSurah` sets the next one's), so Next on An-Nas and Back
    // on Al-Fatihah, which go nowhere, leave it: they used to cancel it and do nothing else.
    //
    // To the nearest surah the reciter recorded, as a surah that ends by itself goes (`moveOn`): Next
    // during Ya-Sin under a reciter with no 37 stopped the recitation with "has not recorded this surah"
    // (2026-12-26).
    private func playNextSurah(certainReciter: Bool = false) {
        guard let n = currentSurahNumber, n < 114, let next = recordedSurah(from: n, step: 1, certainReciter: certainReciter)
        else { return }
        playSurah(surahNumber: next.id,
                  surahName: next.nameTransliteration,
                  certainReciter: certainReciter,
                  skipSurah: true)
    }
    
    private func playPreviousSurah(certainReciter: Bool = false) {
        guard let n = currentSurahNumber, n > 1, let prev = recordedSurah(from: n, step: -1, certainReciter: certainReciter)
        else { return }
        playSurah(surahNumber: prev.id,
                  surahName: prev.nameTransliteration,
                  certainReciter: certainReciter,
                  skipSurah: true)
    }
    
    /// Back in a surah: a lone tap restarts it, a second within the window plays the previous surah
    /// (`consumeBackTap`).
    private func surahSkipBackward() {
        guard currentSurahNumber != nil else { return }
        if consumeBackTap() {
            playPreviousSurah(certainReciter: keepsResumedReciter)
        } else {
            restartCurrentItem()
        }
    }
    /// Next plays what would have played next: a surah waiting in the queue first, as at the end of this one.
    private func surahSkipForward() {
        let keepsReciter = keepsResumedReciter
        if playNextQueuedSurahIfAvailable(certainReciter: keepsReciter) { return }
        playNextSurah(certainReciter: keepsReciter)
    }

    /// The reciter chosen in Settings when this surah was resumed in the voice it was left in; nil for any
    /// other play. Next and Back stay with that voice, as the end of the surah does, until the listener
    /// chooses another.
    private var resumedReciterChoice: String?
    private var keepsResumedReciter: Bool { resumedReciterChoice != nil && resumedReciterChoice == settings.reciter }
    
    private var ayahRepeatCount: Int = 1
    private var ayahRepeatRemaining: Int = 1
    private var lastAyahParams: (surahNumber: Int, ayahNumber: Int, isBismillah: Bool, continueRecitation: Bool)?
    /// True while a surah header's Bismillah is what is playing (it is 1:1's audio, played for any
    /// surah). `beginAyahPlayback` already skipped the save for it, but `stop()`, `pause()` and the
    /// scene-phase flush saved anyway, so every Bismillah left Last Listened Ayah on "Al-Fatihah 1"
    /// and pushed the real last ayah down into history (2026-10-04). `saveLastListenedAyah` checks it.
    private var isPlayingBismillah = false

    /// Every play of the range in order, each with its surah: a range may cross into later surahs
    /// (a juz, 2026-10-31), so an ayah number alone no longer names an item.
    private var customRangeSequence: [(surahNumber: Int, ayahNumber: Int, isBismillah: Bool)] = []
    /// The range's first surah and its stored name (`Surah.displayName(id:stored:)`); the ayahs of
    /// later surahs take their names from `quranData`.
    private var customRangeSurahNumber: Int = 0
    private var customRangeSurahName: String = ""
    /// Distinct ayahs in one pass of the range, across its surahs: the items of a section are this
    /// many times the per-ayah repeats.
    private var customRangeAyahCount: Int = 1

    /// False when a check failed on the spot (the failure is then on its way to the alert, which is
    /// raised a main-queue turn later); true when playback started or is fetching.
    @discardableResult
    func playAyah(
        surahNumber: Int,
        ayahNumber: Int,
        isBismillah: Bool = false,
        continueRecitation: Bool = false,
        continueScope: ContinueScope = .surah,
        repeatCount: Int = 1,
        surahPasses: Int = 0
    ) -> Bool {
        installAudioInfrastructureIfNeeded()
        pendingRepeatFetch = nil
        pausedDuringRepeatFetch = false
        cancelSurahCopy()
        guard let surah = quranData.quran.first(where: { $0.id == surahNumber }) else {
            presentPlaybackFailure(String(localized: "This surah could not be found. Please try again."))
            return false
        }
        // Not `(1...count).contains(...)`: constructing the range itself traps when a corrupt pack
        // decodes a surah with 0 ayahs (QuranPackReader returns 0 past end-of-data by design).
        guard ayahNumber >= 1, ayahNumber <= surah.numberOfAyahs else {
            presentPlaybackFailure(String(localized: "This ayah is outside the valid range for the selected surah."))
            return false
        }
        guard let resolvedReciter = resolvedSelectedReciter() else {
            presentPlaybackFailure(String(localized: "The selected reciter could not be found. Please choose another reciter in settings."))
            return false
        }

        // A whole surah only where the caller says so: an ayah played after one is an ayah.
        surahPassesLeft = surahPasses

        // Playback is unconditional: the Minshawi-substitution heads-up is a SELECTION-time notice
        // (`needsMinshawiFallbackNotice(for:)`), so pressing play never opens a dialog.
        beginAyahPlayback(
            surahNumber: surahNumber,
            ayahNumber: ayahNumber,
            isBismillah: isBismillah,
            continueRecitation: continueRecitation,
            continueScope: continueScope,
            repeatCount: repeatCount,
            reciter: resolvedReciter
        )
        return true
    }

    /// The tail of `playAyah` once a reciter is settled - split out so the Minshawi confirmation can
    /// resume the EXACT held playback (same reciter: re-resolving would re-roll "Random Reciter").
    private func beginAyahPlayback(
        surahNumber: Int,
        ayahNumber: Int,
        isBismillah: Bool,
        continueRecitation: Bool,
        continueScope: ContinueScope = .surah,
        repeatCount: Int,
        reciter: Reciter
    ) {
        keepPlaceBeforeReplacing()
        playbackReciter = reciter

        self.ayahRepeatCount      = max(1, repeatCount)
        self.ayahRepeatRemaining  = self.ayahRepeatCount
        self.lastAyahParams       = (surahNumber, ayahNumber, isBismillah, continueRecitation)

        currentSurahNumber = surahNumber
        currentAyahNumber  = ayahNumber
        isPlayingSurah     = false
        // A range this ayah replaces is over (see `resetCustomRangeState`).
        resetCustomRangeState()

        continueRecitationFromAyah = continueRecitation
        // Resolved HERE, once, from the ayah the user started on - not per advance. A scope only means
        // anything while continuing, so a plain Play Ayah leaves it at the default and clears the bound.
        self.continueScope = continueRecitation ? continueScope : .surah
        self.continueBound = continueRecitation
            ? resolveContinueBound(scope: continueScope, surahNumber: surahNumber, ayahNumber: ayahNumber)
            : nil
        didHandleSingleAyahEnd = false
        isPlayingBismillah = isBismillah
        if !isBismillah { saveLastListenedAyah() }
        startAyahPlayback(
            surahNumber: surahNumber,
            ayahNumber: ayahNumber,
            isBismillah: isBismillah,
            continueRecitation: continueRecitation
        )
    }

    // MARK: - Minshawi ayah-fallback notice (selection time)
    //
    // Reciters with no verse-by-verse feed of their own silently borrow Al-Minshawi's Murattal for
    // single ayahs and custom ranges. The user is told about that ONCE, at the moment they pick such a
    // reciter - never again, and never by interrupting a play. The reciter picker owns the dialog; this
    // player owns the memory of who has already been told.

    /// True when choosing `reciter` should first surface the substitution notice. False once the user
    /// has acknowledged it for that reciter, on this or any later launch.
    func needsMinshawiFallbackNotice(for reciter: Reciter) -> Bool {
        reciter.defaultToMinshawi && !isMinshawiAyahFallbackConfirmed(reciter)
    }

    /// The picker's "select anyway" tap: record that this reciter's notice has been shown, so the
    /// dialog never appears for them again.
    func confirmMinshawiFallbackNotice(for reciter: Reciter) {
        rememberMinshawiAyahFallbackConfirmed(reciter)
    }

    /// The notice's body text, kept here so every presenter words the substitution identically.
    func minshawiFallbackNoticeMessage(for reciter: Reciter?) -> String {
        String(localized: "\(reciter?.displayName ?? String(localized: "This reciter")) has no verse-by-verse recordings. Individual ayahs and custom ranges will play in \(Reciter.minshawiAyahFallbackName.markedName). This won't be asked again for this reciter.")
    }

    private func isMinshawiAyahFallbackConfirmed(_ reciter: Reciter) -> Bool {
        confirmedMinshawiAyahFallbackReciterIDsRaw
            .components(separatedBy: Self.minshawiConfirmationSeparator)
            .contains(reciter.id)
    }

    private func rememberMinshawiAyahFallbackConfirmed(_ reciter: Reciter) {
        guard !isMinshawiAyahFallbackConfirmed(reciter) else { return }
        var ids = confirmedMinshawiAyahFallbackReciterIDsRaw
            .components(separatedBy: Self.minshawiConfirmationSeparator)
            .filter { !$0.isEmpty }
        ids.append(reciter.id)
        confirmedMinshawiAyahFallbackReciterIDsRaw = ids.joined(separator: Self.minshawiConfirmationSeparator)
    }

    /// `endSurahNumber` lets the range end in a LATER surah than it starts in (2026-10-31, Abu: "allow
    /// me to go beyond the surah so if I want to review a juz"): one pass then runs from
    /// `surahNumber:startAyah` through every ayah of the surahs between to `endSurahNumber:endAyah`.
    /// nil (the default) keeps the range inside `surahNumber`.
    func playCustomRange(
        surahNumber: Int,
        surahName: String,
        startAyah: Int,
        endAyah: Int,
        endSurahNumber: Int? = nil,
        repeatPerAyah: Int,
        repeatSection: Int,
        initialSequenceIndex: Int = 0,
        initialPass: Int = 0,
        streamIfUncached: Bool = false,
        reciter settled: Reciter? = nil
    ) {
        installAudioInfrastructureIfNeeded()
        pendingRepeatFetch = nil
        pausedDuringRepeatFetch = false
        cancelSurahCopy()
        guard let surah = quranData.quran.first(where: { $0.id == surahNumber }) else {
            presentPlaybackFailure(String(localized: "This surah could not be found. Please try again."))
            return
        }
        let endSurah = endSurahNumber ?? surahNumber
        guard endSurah >= surahNumber, let lastSurah = quranData.quran.first(where: { $0.id == endSurah }) else {
            presentPlaybackFailure(String(localized: "This surah could not be found. Please try again."))
            return
        }
        guard startAyah >= 1, startAyah <= surah.numberOfAyahs,
              endAyah >= 1, endAyah <= lastSurah.numberOfAyahs else {
            presentPlaybackFailure(String(localized: "The selected ayah range is not valid for this surah."))
            return
        }
        guard endSurah > surahNumber || startAyah <= endAyah else {
            presentPlaybackFailure(String(localized: "The range start cannot be after the range end."))
            return
        }
        // `settled`: the voice this range already has (its own re-entry once the first file is down, a
        // skip, a restart, a jump). Under Random Reciter each of those drew a new one: a repeating range
        // fetched its first ayah for one reciter, came back here, drew another whose file was not on
        // disk, and fetched again, a long spinner and files downloaded for nothing; and Next or Back
        // inside any range changed the voice (2026-12-26).
        guard let reciter = settled ?? resolvedSelectedReciter() else {
            presentPlaybackFailure(String(localized: "The selected reciter could not be found. Please choose another reciter in settings."))
            return
        }
        keepPlaceBeforeReplacing()
        playbackReciter = reciter
        surahPassesLeft = 0

        let perAyah = max(1, repeatPerAyah)
        // "Forever" builds ONE pass and wraps round it (never a sequence of Int.max passes).
        let loops = repeatSection == Self.infiniteRepeat
        let section = loops ? 1 : max(1, repeatSection)
        let repeats = perAyah > 1 || section > 1 || loops

        // One pass of the range: every ayah from its start to its end, surah by surah.
        let passAyahs = Self.customRangePassAyahs(startSurah: surahNumber, startAyah: startAyah,
                                                  endSurah: endSurah, endAyah: endAyah) { number in
            number == surahNumber ? surah.numberOfAyahs
                : number == endSurah ? lastSurah.numberOfAyahs
                : (quranData.quran.first(where: { $0.id == number })?.numberOfAyahs ?? 0)
        }
        var sequence: [(surahNumber: Int, ayahNumber: Int, isBismillah: Bool)] = []
        for _ in 1...section {
            for ayah in passAyahs {
                for _ in 1...perAyah {
                    sequence.append((ayah.surahNumber, ayah.ayahNumber, false))
                }
            }
        }

        guard !sequence.isEmpty
        else { return }
        let initialIndex = min(max(0, initialSequenceIndex), sequence.count - 1)
        // The loop a forever range starts in: a rebuild of the playing range (a skip, a jump, a restart
        // at a later play, a reciter switch) carries the pass it was on, so Sec 6/∞ is not read back
        // as Sec 1/∞ and the recovery count stays keyed to the same places. A range that stops has no
        // loop to carry: its section is in the index.
        let initialPass = loops ? max(0, initialPass) : 0
        let first = sequence[initialIndex]
        // The ayah the range starts (or resumes) on may sit in a later surah of the range.
        guard let firstSurah = first.surahNumber == surahNumber ? surah : quranData.quran.first(where: { $0.id == first.surahNumber })
        else { return }

        // A range that REPEATS plays every ayah from a file downloaded once (Abu, 2026-09-26): the
        // first ayah is fetched before playback starts, the rest in order behind it, and each item of
        // the queue is built from the local copy. The old queue made a fresh streamed item for every
        // repetition, which downloaded the same ayah again each time.
        // So does an ayah joined to its meaning (`ayahParts`): both files have to be on disk to join them.
        let firstFiles = ayahFilesToFetch(forSurah: firstSurah, reciter: reciter, ayahNumber: first.ayahNumber, isBismillah: first.isBismillah)
        if repeats || joinsMeaning, !streamIfUncached, !firstFiles.isEmpty {
            setupAudioSession()
            isLoading = true
            // A DIFFERENT range that was playing is over now, not once this download lands: its state
            // stayed live under the spinner, so Next, Back, a row in the range sheet or a reciter
            // switch rebuilt it from its own numbers, and that rebuild dropped this range's download
            // (`pendingRepeatFetch`). A rebuild of the playing range (a skip, a jump, a restart at a
            // later pass) keeps its state, as before.
            let rebuildsPlayingRange = isPlayingCustomRange
                && customRangeSurahNumber == surahNumber
                && customRangeStartAyah == startAyah && customRangeEndAyah == endAyah
                && customRangeEndSurahNumber == endSurah
                && customRangeRepeatPerAyah == perAyah
                && customRangeRepeatSection == (loops ? Self.infiniteRepeat : section)
            if !rebuildsPlayingRange {
                resetCustomRangeState()
                // Named from the press, as a single ayah is, so the bar can say what it is loading.
                setIfChanged(\.isPlayingSurah, false)
                setIfChanged(\.currentSurahNumber, first.surahNumber)
                setIfChanged(\.currentAyahNumber, first.ayahNumber)
            }
            // What was playing goes quiet for the download (see `retirePlayersForPendingFetch`).
            // With its queue released, a range this one replaces cannot refill it under the spinner.
            retirePlayersForPendingFetch()
            let token = UUID()
            pendingRepeatFetch = token
            fetchAyahFiles(firstFiles) { [weak self] arrived in
                guard let self, self.pendingRepeatFetch == token else { return }
                self.pendingRepeatFetch = nil
                // The call below starts like any new play and clears a Pause asked for during the
                // download; this is that play continuing, so the request is carried across it.
                let pauseRequested = self.pausedDuringRepeatFetch
                self.playCustomRange(surahNumber: surahNumber, surahName: surahName, startAyah: startAyah,
                                     endAyah: endAyah, endSurahNumber: endSurah, repeatPerAyah: perAyah, repeatSection: repeatSection,
                                     initialSequenceIndex: initialIndex, initialPass: initialPass,
                                     streamIfUncached: !arrived, reciter: reciter)
                self.pausedDuringRepeatFetch = pauseRequested
            }
            return
        }

        removeAllObservers()
        discardPrewarm()
        // The range before this one stops downloading: a play-once range started over a repeating one
        // never went through `resetCustomRangeState`, and the first went on fetching every ayah it had
        // left (2026-12-26). A repeating range starts its own chain below.
        PlaybackAudioCache.shared.cancelPrefetch()
        customRangeToken = UUID()
        // Another range starts its recovery count afresh; a rebuild of this one (a skip, a jump, a
        // recovery, the fetch-first re-entry) keeps it.
        if customRangeSurahNumber != surahNumber || customRangeStartAyah != startAyah || customRangeEndAyah != endAyah
            || customRangeEndSurahNumber != endSurah {
            customRangeRecoveries = [:]
        }
        customRangeSequence = sequence
        customRangeSurahNumber = surahNumber
        customRangeSurahName = surahName
        customRangeStartAyah = startAyah
        customRangeEndAyah = endAyah
        customRangeStartSurahNumber = surahNumber
        customRangeEndSurahNumber = endSurah
        customRangeAyahCount = passAyahs.count
        customRangeRepeatPerAyah = perAyah
        customRangeRepeatSection = loops ? Self.infiniteRepeat : section
        customRangeLoops = loops
        customRangeFetchesFirst = repeats && !streamIfUncached
        customRangeItemPositions = [:]
        customRangeItemFailureObservers = [:]
        customRangeAwaitedPosition = nil
        customRangeLastPosition = (initialIndex, initialPass)
        customRangeCurrentIndex = initialIndex + 1
        customRangeTotalItems = sequence.count
        customRangeCurrentRepeatWithinAyah = ((initialIndex % perAyah) + 1)
        let itemsPerSection = max(1, passAyahs.count * perAyah)
        customRangeRepeatSectionIndex = loops ? initialPass + 1 : (initialIndex / itemsPerSection) + 1

        currentSurahNumber = first.surahNumber
        currentAyahNumber = first.ayahNumber
        isPlayingSurah = false
        isPlayingBismillah = false
        isPlayingCustomRange = true
        continueRecitationFromAyah = false
        continueScope = .surah
        continueBound = nil

        setupAudioSession()
        isLoading = true

        guard let firstItem = makeItem(forSurah: firstSurah, reciter: reciter, ayahNumber: first.ayahNumber, isBismillah: first.isBismillah) else {
            isLoading = false
            presentPlaybackFailure(String(localized: "Unable to prepare the first ayah for this range."), title: String(localized: "Range Playback Failed"))
            customRangeSequence = []
            customRangeStartAyah = nil
            customRangeEndAyah = nil
            customRangeStartSurahNumber = nil
            customRangeEndSurahNumber = nil
            return
        }
        firstItem.preferredForwardBufferDuration = ayahStartupBuffer
        customRangeItemPositions[ObjectIdentifier(firstItem)] = (initialIndex, initialPass)

        let q = AVQueuePlayer()
        q.actionAtItemEnd = .advance
        q.insert(firstItem, after: nil)
        configureFastStartPlayer(q, bufferDuration: ayahStartupBuffer)

        // Retire the outgoing players via locals (see stop()) so their dealloc runs after the
        // writes below close, never inside them.
        let retiringPlayer = player
        let retiringQueue = queuePlayer
        queuePlayer = q
        player = q
        _ = retiringPlayer; _ = retiringQueue
        observeBuffering(of: q)

        if let next = nextCustomRangePosition(after: (initialIndex, initialPass)) {
            enqueueCustomRangeItem(at: next, in: q, reciter: reciter)
        }
        // Every other ayah of the range, fetched in order while the first plays.
        if customRangeFetchesFirst {
            let rest = passAyahs.flatMap { ayah -> [URL] in
                guard let ayahSurah = quranData.surah(ayah.surahNumber) else { return [] }
                return ayahFilesToFetch(forSurah: ayahSurah, reciter: reciter, ayahNumber: ayah.ayahNumber, isBismillah: false)
            }
            PlaybackAudioCache.shared.prefetch(rest)
        }

        statusObserver = firstItem.observe(\.status) { [weak self] itm, _ in
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                // Only for the range this item belongs to (R5).
                guard self.queuePlayer?.items().contains(where: { $0 === itm }) ?? false else { return }
                self.isLoading = false
                self.idleTimerSet(true)
                if itm.status == .readyToPlay {
                    guard initialIndex >= 0, initialIndex < self.customRangeSequence.count else { return }
                    // Paused while its first file downloaded: loaded, and waiting for Play.
                    let held = self.takePauseRequestedWhileFetching()
                    if !held {
                        self.whenAudioSessionReady(ifStillPlaying: true) {
                            self.queuePlayer?.playImmediately(atRate: self.recitationRate)
                        }
                    }
                    self.isPlaying = !held
                    self.isPaused = held
                    self.nowPlayingTitle = self.customRangeTitle(at: initialIndex, pass: initialPass)
                    self.nowPlayingReciter = self.ayahNowPlayingReciterName(for: reciter)
                    self.updateNowPlayingInfo()
                    self.trackWords(player: q, item: itm, surah: first.surahNumber, ayah: first.ayahNumber, reciter: reciter)
                } else if itm.status == .failed {
                    PlaybackAudioCache.shared.discardCopies(of: itm)
                    let details = self.playbackFailureDetails(for: itm.error, reciter: reciter, what: String(localized: "custom range"))
                    self.presentPlaybackFailure(details.message, title: details.title)
                }
            }
        }

        queuePlayerItemObserver = q.observe(\.currentItem, options: [.old, .new]) { [weak self] qPlayer, _ in
            guard let self = self else { return }
            DispatchQueue.main.async {
                guard self.isPlayingCustomRange, self.queuePlayer === qPlayer else { return }

                guard let currentItem = qPlayer.currentItem else {
                    // The next ayah is still downloading: wait for it rather than end the range.
                    if self.customRangeAwaitedPosition != nil {
                        self.isLoading = true
                        return
                    }
                    // Dry with the range unfinished (2026-10-20): the ayah due next was DROPPED.
                    // AVQueuePlayer skips an item whose file will not open (an unplayable cached
                    // copy, a dead stream) without a word, so the range ended here in silence, and
                    // at the same ayah every time, since the copy stayed on disk and was served
                    // first. Only a range that has reached its end stops.
                    if let last = self.customRangeLastPosition,
                       let next = self.nextCustomRangePosition(after: last) {
                        self.recoverCustomRangeItem(at: next, in: qPlayer, reciter: reciter)
                        return
                    }
                    self.stop()
                    return
                }

                // Where this item sits in the sequence, recorded when it was queued, never counted
                // from advances, so an item that waited on its download cannot throw the count off.
                guard let position = self.customRangeItemPositions[ObjectIdentifier(currentItem)],
                      position.index >= 0, position.index < self.customRangeSequence.count else { return }
                let zeroBasedIndex = position.index

                let entry = self.customRangeSequence[zeroBasedIndex]
                let perAyah = max(1, self.customRangeRepeatPerAyah)
                let itemsPerSection = max(1, self.customRangeAyahCount) * perAyah

                self.customRangeLastPosition = position
                // The range may have crossed into its next surah with this item.
                if self.currentSurahNumber != entry.surahNumber { self.currentSurahNumber = entry.surahNumber }
                self.currentAyahNumber = entry.ayahNumber
                self.customRangeCurrentIndex = zeroBasedIndex + 1
                self.customRangeCurrentRepeatWithinAyah = (zeroBasedIndex % perAyah) + 1
                self.customRangeRepeatSectionIndex = self.customRangeLoops
                    ? position.pass + 1
                    : (zeroBasedIndex / max(1, itemsPerSection)) + 1
                self.nowPlayingTitle = self.customRangeTitle(at: zeroBasedIndex, pass: position.pass)
                self.nowPlayingReciter = self.ayahNowPlayingReciterName(for: reciter)
                self.updateNowPlayingInfo()
                self.saveLastListenedAyah()
                self.trackWords(player: qPlayer, item: currentItem, surah: entry.surahNumber, ayah: entry.ayahNumber, reciter: reciter)

                // Forget the items that have left the queue (an endless loop would otherwise grow this).
                let queued = Set(qPlayer.items().map(ObjectIdentifier.init))
                self.customRangeItemPositions = self.customRangeItemPositions.filter { queued.contains($0.key) }
                self.customRangeItemFailureObservers = self.customRangeItemFailureObservers.filter { queued.contains($0.key) }

                // Keep only a lightweight queue (current + next) to prevent large-memory lag spikes.
                if qPlayer.items().count < 2, self.customRangeAwaitedPosition == nil,
                   let next = self.nextCustomRangePosition(after: position) {
                    self.enqueueCustomRangeItem(at: next, in: qPlayer, reciter: reciter)
                }
            }
        }
    }

    /// True while a custom range repeats forever: the sequence is one pass and wraps.
    private var customRangeLoops = false
    /// True when this range repeats: its first ayah waits for its download, and every ayah of the range is
    /// prefetched behind it. Any range downloads each QUEUED ayah before queueing it (see
    /// `enqueueCustomRangeItem`); only the first ayah of a range that plays once streams.
    private var customRangeFetchesFirst = false
    /// Each queued item's place: its index in the one-pass-or-full sequence, and which loop it is in.
    private var customRangeItemPositions: [ObjectIdentifier: (index: Int, pass: Int)] = [:]
    /// Each queued item's `status` watch (`enqueueCustomRangeItem`): a queued item that FAILS is
    /// recovered, where the first item's failure raises the alert. Pruned with the positions.
    private var customRangeItemFailureObservers: [ObjectIdentifier: NSKeyValueObservation] = [:]
    /// The place waiting on its download, while the queue may run dry under it.
    private var customRangeAwaitedPosition: (index: Int, pass: Int)?
    /// The place last heard playing: a queue that runs dry before the place after it has played
    /// lost that ayah to a failed item, and is not a finished range.
    private var customRangeLastPosition: (index: Int, pass: Int)?
    /// Recovery attempts per place ("index-pass"), so an ayah whose file is bad at the source is
    /// tried once more from the network and then reported, not fetched for ever.
    private var customRangeRecoveries: [String: Int] = [:]
    /// Which range a download belongs to: renewed by every range (and by `stop`). A fetch from the
    /// previous range landing late cleared the new range's awaited position, and the queue-ran-dry
    /// branch then ended the new range early on a slow network (Quality Guide R4).
    private var customRangeToken = UUID()

    /// The place after `position`: the next in the sequence, round to the start while looping, nil at
    /// the end of a range that stops.
    private func nextCustomRangePosition(after position: (index: Int, pass: Int)) -> (index: Int, pass: Int)? {
        let next = position.index + 1
        if next < customRangeSequence.count { return (next, position.pass) }
        return customRangeLoops && !customRangeSequence.isEmpty ? (0, position.pass + 1) : nil
    }

    /// Appends the item for `position` to the queue: at once when its audio is on disk, else once its one
    /// download lands. If the queue ran dry meanwhile, playback resumes.
    ///
    /// Every range waits for the download now, not only one that repeats (2026-10-11): a queued STREAM
    /// whose first bytes were late at the hand-off froze AVQueuePlayer at 0:00 while it reported playing,
    /// or skipped the ayah's first seconds (see `enqueueContinueItem`, which Play From Ayah shares this
    /// rule with). A failed download still streams that one ayah.
    private func enqueueCustomRangeItem(at position: (index: Int, pass: Int), in q: AVQueuePlayer, reciter: Reciter) {
        guard position.index < customRangeSequence.count else { return }
        let entry = customRangeSequence[position.index]
        // The entry's own surah: a range that runs past its first surah queues the next one's ayahs.
        guard let surah = quranData.surah(entry.surahNumber) else { return }
        let token = customRangeToken
        let insert = { [weak self, weak q] in
            guard let self, let q, self.queuePlayer === q, self.isPlayingCustomRange, self.customRangeToken == token else { return }
            guard let item = self.makeItem(forSurah: surah, reciter: reciter, ayahNumber: entry.ayahNumber,
                                           isBismillah: entry.isBismillah) else { return }
            item.preferredForwardBufferDuration = self.ayahStartupBuffer
            self.customRangeItemPositions[ObjectIdentifier(item)] = position
            // A queued item that fails to open is replaced (2026-10-20), where the queue used to
            // drop it in silence: the bad copy goes, the ayah comes down afresh, and the fresh item
            // takes the failed one's place behind whatever is playing (`recoverCustomRangeItem`).
            self.customRangeItemFailureObservers[ObjectIdentifier(item)] = item.observe(\.status, options: [.new]) { [weak self, weak q] itm, _ in
                guard itm.status == .failed else { return }
                DispatchQueue.main.async { [weak self] in
                    guard let self, let q, self.queuePlayer === q, self.isPlayingCustomRange,
                          self.customRangeToken == token else { return }
                    // The dry-queue branch may have reached it first.
                    if let awaited = self.customRangeAwaitedPosition, awaited == position { return }
                    self.customRangeItemFailureObservers[ObjectIdentifier(itm)] = nil
                    self.recoverCustomRangeItem(at: position, in: q, reciter: reciter,
                                                failedItem: itm, error: itm.error)
                }
            }
            let ranDry = q.items().isEmpty
            q.insert(item, after: nil)
            if ranDry {
                self.isLoading = false
                // Not over a pause: a range paused while its next ayah was loading resumed by itself (R4).
                if !self.isPaused { self.playAtSpeed(q) }
            }
            // The ayah after it starts downloading now, as in Play From Ayah (`warmContinueFile`), so a
            // short ayah followed by a long one is not left waiting at the hand-off. A repeating range
            // has already asked for every file; the cache joins the two requests.
            if let after = self.nextCustomRangePosition(after: position),
               after.index < self.customRangeSequence.count {
                let upcoming = self.customRangeSequence[after.index]
                if let upcomingSurah = self.quranData.surah(upcoming.surahNumber) {
                    self.fetchAyahFiles(
                        self.ayahFilesToFetch(forSurah: upcomingSurah, reciter: reciter, ayahNumber: upcoming.ayahNumber,
                                              isBismillah: upcoming.isBismillah)) { _ in }
                }
            }
        }
        customRangeAwaitedPosition = position
        fetchAyah(forSurah: surah, reciter: reciter, ayahNumber: entry.ayahNumber, isBismillah: entry.isBismillah) { [weak self] in
            guard let self, self.customRangeToken == token else { return }
            self.customRangeAwaitedPosition = nil
            // A failed fetch streams this one item: `makeItem` falls back to the remote URL.
            insert()
        }
    }

    /// Queues `position` again after its item failed. The cached copy of its ayah is discarded first
    /// (the one unplayable file otherwise failed every later range through the ayah, since a copy
    /// is served before the network), the failed item leaves the queue, and `enqueueCustomRangeItem`
    /// fetches the ayah afresh and slots the new item in behind whatever is playing, so the ayah
    /// before it finishes (a rebuild from the failed place cut that ayah short: the queue loads the
    /// next item while the current one plays, so the failure lands mid-ayah). A second failure at
    /// the same place means the file is bad at its source or the network is gone: that one raises
    /// the alert, as the first item of a range always did.
    private func recoverCustomRangeItem(at position: (index: Int, pass: Int), in q: AVQueuePlayer,
                                        reciter: Reciter, failedItem: AVPlayerItem? = nil, error: Error? = nil) {
        guard isPlayingCustomRange, queuePlayer === q, position.index < customRangeSequence.count else {
            stop()
            return
        }
        let entry = customRangeSequence[position.index]
        guard let surah = quranData.surah(entry.surahNumber) else {
            stop()
            return
        }
        let key = "\(position.index)-\(position.pass)"
        let attempts = (customRangeRecoveries[key] ?? 0) + 1
        customRangeRecoveries[key] = attempts
        for part in ayahParts(forSurah: surah, reciter: reciter, ayahNumber: entry.ayahNumber, isBismillah: entry.isBismillah) {
            guard case .remote(let remote) = part, let copy = PlaybackAudioCache.shared.localURL(for: remote) else { continue }
            PlaybackAudioCache.shared.discardCopy(at: copy)
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-playbackProbe") {
            NSLog("RANGEPROBE recover %ld:%ld index=%ld pass=%ld attempt=%ld error=%@",
                  surah.id, entry.ayahNumber, position.index, position.pass, attempts, String(describing: error))
        }
        #endif
        guard attempts <= 1 else {
            let details = playbackFailureDetails(for: error, reciter: reciter, what: String(localized: "custom range"))
            presentPlaybackFailure(details.message, title: details.title)
            return
        }
        // Out of the queue BEFORE the fresh fetch is asked for: a failed current item leaving the
        // queue runs it dry, and the dry-queue branch then finds the awaited place and waits.
        if let failedItem, q.items().contains(where: { $0 === failedItem }) {
            q.remove(failedItem)
        }
        enqueueCustomRangeItem(at: position, in: q, reciter: reciter)
    }

    private func customRangeSkipAyah(by delta: Int) {
        guard isPlayingCustomRange,
              delta != 0,
              let currentIndex = customRangeCurrentIndex,
              let startAyah = customRangeStartAyah,
              let endAyah = customRangeEndAyah,
              customRangeSurahNumber > 0,
              !customRangeSurahName.isEmpty else {
            return
        }

        let perAyah = max(1, customRangeRepeatPerAyah)
        let ayahCount = max(1, customRangeAyahCount)
        let itemsPerSection = ayahCount * perAyah
        let currentZeroBased = max(0, currentIndex - 1)
        let sectionStartIndex = (currentZeroBased / itemsPerSection) * itemsPerSection
        let ayahOffsetInSection = min(ayahCount - 1, max(0, (currentZeroBased - sectionStartIndex) / perAyah))
        let targetAyahOffset = min(ayahCount - 1, max(0, ayahOffsetInSection + delta))
        guard targetAyahOffset != ayahOffsetInSection else { return }

        let targetSequenceIndex = sectionStartIndex + (targetAyahOffset * perAyah)
        playCustomRange(
            surahNumber: customRangeSurahNumber,
            surahName: customRangeSurahName,
            startAyah: startAyah,
            endAyah: endAyah,
            endSurahNumber: customRangeEndSurahNumber,
            repeatPerAyah: perAyah,
            repeatSection: customRangeRepeatSection,
            initialSequenceIndex: targetSequenceIndex,
            initialPass: customRangeCurrentPass,
            reciter: playbackReciter
        )
    }

    /// The loop a forever range is on (0 for the first), for a rebuild of it to carry.
    private var customRangeCurrentPass: Int { customRangeLastPosition?.pass ?? 0 }

    /// Back in a range: a lone tap restarts the current ayah at its first pass, a second within the
    /// window plays the previous ayah of the range (`consumeBackTap`). Back used to jump straight to
    /// the previous ayah here, unlike the surah and ayah modes.
    private func customRangeSkipBackward() {
        if consumeBackTap() {
            customRangeSkipAyah(by: -1)
        } else {
            customRangeRestartAyah()
        }
    }

    /// The current range ayah from its first pass: on pass 1 the item just seeks to its start; on a
    /// later pass the queue is rebuilt at the ayah's first play, the same rebuild as a skip, so the
    /// reciter, the repeats and the section are all kept.
    private func customRangeRestartAyah() {
        guard isPlayingCustomRange,
              let currentIndex = customRangeCurrentIndex,
              let startAyah = customRangeStartAyah,
              let endAyah = customRangeEndAyah,
              customRangeSurahNumber > 0,
              !customRangeSurahName.isEmpty else {
            return
        }
        let perAyah = max(1, customRangeRepeatPerAyah)
        let currentZeroBased = max(0, currentIndex - 1)
        // A section is a whole number of ayahs, each `perAyah` items long, so the pass within the
        // ayah is the index modulo `perAyah` whichever section is playing.
        let firstPlayIndex = currentZeroBased - currentZeroBased % perAyah
        guard firstPlayIndex != currentZeroBased else {
            restartCurrentItem()
            return
        }
        playCustomRange(
            surahNumber: customRangeSurahNumber,
            surahName: customRangeSurahName,
            startAyah: startAyah,
            endAyah: endAyah,
            endSurahNumber: customRangeEndSurahNumber,
            repeatPerAyah: perAyah,
            repeatSection: customRangeRepeatSection,
            initialSequenceIndex: firstPlayIndex,
            initialPass: customRangeCurrentPass,
            reciter: playbackReciter
        )
    }

    /// Moves the playing range to `ayah`'s first play in the current section: a row tapped in the
    /// range sheet (`CustomRangeAyahsSheet`). The same rebuild as a skip (`customRangeSkipAyah`), so
    /// the reciter, the repeats and the section are all kept; an ayah outside the range, or the one
    /// already playing, is left alone.
    func customRangeJump(toSurah surahNumber: Int, ayah: Int) {
        guard isPlayingCustomRange,
              let currentIndex = customRangeCurrentIndex,
              let startAyah = customRangeStartAyah,
              let endAyah = customRangeEndAyah,
              customRangeSurahNumber > 0,
              !customRangeSurahName.isEmpty else {
            return
        }

        let perAyah = max(1, customRangeRepeatPerAyah)
        let itemsPerSection = max(1, customRangeAyahCount * perAyah)
        // The ayah's first play within a section: every section repeats the first one's order, so
        // the first section says where it sits.
        guard let offset = customRangeSequence.prefix(itemsPerSection)
            .firstIndex(where: { $0.surahNumber == surahNumber && $0.ayahNumber == ayah }) else { return }
        let currentZeroBased = max(0, currentIndex - 1)
        let sectionStartIndex = (currentZeroBased / itemsPerSection) * itemsPerSection
        let targetSequenceIndex = sectionStartIndex + offset
        guard targetSequenceIndex != currentZeroBased else { return }

        playCustomRange(
            surahNumber: customRangeSurahNumber,
            surahName: customRangeSurahName,
            startAyah: startAyah,
            endAyah: endAyah,
            endSurahNumber: customRangeEndSurahNumber,
            repeatPerAyah: perAyah,
            repeatSection: customRangeRepeatSection,
            initialSequenceIndex: targetSequenceIndex,
            initialPass: customRangeCurrentPass,
            reciter: playbackReciter
        )
    }

    /// Restart the in-progress custom range from the current ayah using the currently selected reciter,
    /// so the user can switch reciter mid-range without losing their place. `playCustomRange` re-resolves
    /// the selected reciter, so this just rebuilds the queue from the current position.
    func reloadCustomRangeWithCurrentReciter() {
        guard isPlayingCustomRange,
              let currentIndex = customRangeCurrentIndex,
              let startAyah = customRangeStartAyah,
              let endAyah = customRangeEndAyah,
              customRangeSurahNumber > 0,
              !customRangeSurahName.isEmpty else {
            return
        }
        playCustomRange(
            surahNumber: customRangeSurahNumber,
            surahName: customRangeSurahName,
            startAyah: startAyah,
            endAyah: endAyah,
            endSurahNumber: customRangeEndSurahNumber,
            repeatPerAyah: max(1, customRangeRepeatPerAyah),
            repeatSection: customRangeRepeatSection,
            initialSequenceIndex: max(0, currentIndex - 1),
            initialPass: customRangeCurrentPass
        )
    }

    /// The Control Center / lock screen title of the range item at `index`: "Al-Kahf 18:3 (1–6)
    /// (Ayah 1/2) (Sec 1/3)", with only the parts that say something (2026-10-31, Abu: "if ayahs are
    /// repeated just once hide ayah x, if section is played only once hide that, and if we're only
    /// playing one ayah hide (x–y)"). See `customRangeTitleText`.
    private func customRangeTitle(at index: Int, pass: Int = 0) -> String {
        guard customRangeSequence.indices.contains(index) else { return "" }
        let entry = customRangeSequence[index]
        let perAyah = max(1, customRangeRepeatPerAyah)
        let itemsPerSection = max(1, customRangeAyahCount * perAyah)
        let sectionIndex = customRangeLoops ? pass + 1 : (index / itemsPerSection) + 1
        return Self.customRangeTitleText(
            surahName: customRangeSurahDisplayName(entry.surahNumber),
            surahNumber: entry.surahNumber, ayahNumber: entry.ayahNumber,
            startSurah: customRangeSurahNumber, startAyah: customRangeStartAyah ?? entry.ayahNumber,
            endSurah: customRangeEndSurahNumber ?? customRangeSurahNumber, endAyah: customRangeEndAyah ?? entry.ayahNumber,
            repeatWithinAyah: (index % perAyah) + 1, perAyah: perAyah,
            sectionIndex: sectionIndex, sectionTotal: max(1, customRangeRepeatSection), loops: customRangeLoops
        )
    }

    /// The display name of a surah of the playing range: the first surah's stored name, the others'
    /// from the data.
    private func customRangeSurahDisplayName(_ number: Int) -> String {
        if number == customRangeSurahNumber { return Surah.displayName(id: number, stored: customRangeSurahName) }
        return quranData.surah(number)?.displayName ?? String(localized: "Surah \(number)")
    }

    /// "Name S:A", then the range's span when it is more than one ayah ("(1–6)", or "(18:75–19:98)"
    /// across surahs), then "(Ayah i/n)" when each ayah plays more than once, then "(Sec i/n)" when
    /// the range repeats ("(Sec i/∞)" for ever). A range of one ayah played once says just "Name S:A".
    static func customRangeTitleText(surahName: String, surahNumber: Int, ayahNumber: Int,
                                     startSurah: Int, startAyah: Int, endSurah: Int, endAyah: Int,
                                     repeatWithinAyah: Int, perAyah: Int,
                                     sectionIndex: Int, sectionTotal: Int, loops: Bool) -> String {
        var title = "\(surahName) \(surahNumber):\(ayahNumber)"
        if startSurah != endSurah {
            title += " (\(startSurah):\(startAyah)\u{2013}\(endSurah):\(endAyah))"
        } else if startAyah != endAyah {
            title += " (\(startAyah)\u{2013}\(endAyah))"
        }
        if perAyah > 1 {
            title += String(localized: " (Ayah \(repeatWithinAyah)/\(perAyah))")
        }
        if loops {
            title += String(localized: " (Sec \(sectionIndex)/\u{221E})")
        } else if sectionTotal > 1 {
            title += String(localized: " (Sec \(sectionIndex)/\(sectionTotal))")
        }
        return title
    }

    /// The ayahs of one pass of a range, in order: `startSurah:startAyah` through `endSurah:endAyah`,
    /// every ayah of the surahs between them included. `ayahCount` answers how many ayahs a surah has.
    static func customRangePassAyahs(startSurah: Int, startAyah: Int, endSurah: Int, endAyah: Int,
                                     ayahCount: (Int) -> Int) -> [(surahNumber: Int, ayahNumber: Int)] {
        guard endSurah >= startSurah else { return [] }
        var ayahs: [(surahNumber: Int, ayahNumber: Int)] = []
        for number in startSurah...endSurah {
            let from = number == startSurah ? startAyah : 1
            let to = number == endSurah ? endAyah : ayahCount(number)
            guard from <= to else { continue }
            for ayah in from...to { ayahs.append((number, ayah)) }
        }
        return ayahs
    }

    private func startAyahPlayback(
        surahNumber: Int,
        ayahNumber: Int,
        isBismillah: Bool,
        continueRecitation: Bool,
        streamIfUncached: Bool = false
    ) {
        removeAllObservers()
        discardPrewarm()
        // Whatever the last recitation was still downloading for its queue is not this one's.
        continueToken = UUID()
        continueAwaitedPosition = nil
        continueItemFailureObservers.removeAll()
        continueFailedOnce.removeAll()

        guard
            let surah  = quranData.quran.first(where: { $0.id == surahNumber }),
            ayahNumber >= 1, ayahNumber <= surah.numberOfAyahs,
            let reciter = playbackReciter ?? resolvedSelectedReciter()
        else {
            presentPlaybackFailure(String(localized: "Could not prepare this ayah for playback. Please verify surah, ayah, and reciter settings."))
            return
        }

        setupAudioSession()
        isLoading = true

        // A REPEATED ayah is downloaded once, before it plays, and every pass then replays the file:
        // a streamed item re-fetches on each seek back to the start (Abu, 2026-09-26).
        // So is an ayah joined to its meaning (`ayahParts`): both files have to be on disk to join them.
        let files = ayahFilesToFetch(forSurah: surah, reciter: reciter, ayahNumber: ayahNumber, isBismillah: isBismillah)
        let joins = joinsMeaning || (meaningVoice != nil && opensWithBasmalah(surah: surahNumber, ayah: ayahNumber))
        if ayahRepeatCount > 1 || (joins && !isBismillah), !streamIfUncached, !files.isEmpty {
            // What was playing goes quiet for the download (see `retirePlayersForPendingFetch`).
            retirePlayersForPendingFetch()
            let token = UUID()
            pendingRepeatFetch = token
            fetchAyahFiles(files) { [weak self] arrived in
                guard let self, self.pendingRepeatFetch == token else { return }
                self.pendingRepeatFetch = nil
                if !arrived {
                    // The download failed: stream as before rather than play nothing.
                    self.startAyahPlayback(surahNumber: surahNumber, ayahNumber: ayahNumber,
                                           isBismillah: isBismillah, continueRecitation: continueRecitation,
                                           streamIfUncached: true)
                } else {
                    self.startAyahPlayback(surahNumber: surahNumber, ayahNumber: ayahNumber,
                                           isBismillah: isBismillah, continueRecitation: continueRecitation)
                }
            }
            return
        }

        // The SINGLE-AYAH engine (one AVPlayer parked at the item's end) is for a lone ayah and for
        // a repeat; the queue engine below is for carrying on through the surah.
        //
        // `continueRecitation` wins the tie (Abu, 2026-10-05: "play ayah was acting a little
        // glitched"). This used to be `ayahRepeatCount > 1 || !continueRecitation`, which let a
        // REPEAT concern decide a CONTINUE question: the skip handlers carry the repeat count
        // forward, so after a "Repeat Forever" the count stays Int.max, and the next Play From Ayah
        // - or just tapping Next - took the single-ayah branch and repeated ONE ayah forever instead
        // of continuing. Only stop() clears the count, and the repeat-forever path never reaches it.
        //
        // A repeat is still honoured whenever the user did not ask to continue, which is every way
        // the repeat menu is actually invoked (it never passes continueRecitation).
        if !continueRecitation {
            // Retire the outgoing players via locals (see stop()).
            let retiringPlayer = player
            let retiringQueue = queuePlayer
            queuePlayer = nil

            guard let firstItem = makeItem(forSurah: surah, reciter: reciter, ayahNumber: ayahNumber, isBismillah: isBismillah) else {
                isLoading = false
                presentPlaybackFailure(String(localized: "Unable to load this ayah audio. Check your internet connection and try again."))
                return
            }
            firstItem.preferredForwardBufferDuration = ayahStartupBuffer

            let single = AVPlayer(playerItem: firstItem)
            single.actionAtItemEnd = .none
            configureFastStartPlayer(single, bufferDuration: ayahStartupBuffer)
            player = single
            _ = retiringPlayer; _ = retiringQueue
            observeBuffering(of: single)

            statusObserver = firstItem.observe(\.status) { [weak self] itm, _ in
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    guard itm === self.player?.currentItem else { return }   // R5
                    self.idleTimerSet(true)
                    if itm.status == .readyToPlay {
                        // Paused while its file downloaded: loaded, and waiting for Play.
                        let held = self.takePauseRequestedWhileFetching()
                        if !held {
                            self.whenAudioSessionReady(ifStillPlaying: true) {
                                self.player?.playImmediately(atRate: self.recitationRate)
                            }
                        }
                        // Clear isLoading in the same update that sets isPlaying to avoid a one-frame
                        // play-icon flash before the stop button appears (synchronous writes coalesce).
                        self.isLoading = false
                        self.isPlaying = !held
                        self.isPaused  = held
                        let base = "\(surah.displayName) \(surahNumber):\(ayahNumber)"
                        self.nowPlayingTitle = base + self.repeatSuffix(total: self.ayahRepeatCount, remaining: self.ayahRepeatRemaining)
                        self.nowPlayingReciter = self.ayahNowPlayingReciterName(for: reciter)
                        self.updateNowPlayingInfo()
                        self.trackWords(player: single, item: itm, surah: surahNumber, ayah: ayahNumber,
                                        reciter: reciter, isBismillah: isBismillah)
                    } else if itm.status == .failed {
                        self.isLoading = false
                        PlaybackAudioCache.shared.discardCopies(of: itm)
                        let details = self.playbackFailureDetails(for: itm.error, reciter: reciter, what: String(localized: "ayah"))
                        self.presentPlaybackFailure(details.message, title: details.title)
                    }
                }
            }

            let endObs = NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: nil,
                queue: .main
            ) { [weak self] note in
                guard let self = self else { return }
                
                guard let finishedItem = note.object as? AVPlayerItem,
                      finishedItem == self.player?.currentItem else { return }

                guard !self.didHandleSingleAyahEnd else { return }
                self.didHandleSingleAyahEnd = true

                if self.ayahRepeatRemaining > 1 {
                    self.ayahRepeatRemaining -= 1
                    // Through `seek(toSeconds:)`: one seek at a time, and a completion on main that runs
                    // only while this player is still the one playing (a Next or a stop landing during
                    // the seek used to have it retitle the new ayah as this one and set the flags).
                    self.seek(toSeconds: 0) {
                        self.didHandleSingleAyahEnd = false
                        self.nowPlayingTitle =
                            "\(surah.displayName) \(surahNumber):\(ayahNumber)" +
                            self.repeatSuffix(total: self.ayahRepeatCount,
                                              remaining: self.ayahRepeatRemaining)
                        // A pause that landed during the seek holds: the next pass waits for Play.
                        if !self.isPaused {
                            self.playAtSpeed(self.player)
                            self.isPlaying = true
                        }
                        self.updateNowPlayingInfo()
                    }
                } else {
                    self.stop()
                }
            }

            notificationObservers.append(endObs)
            return
        }

        guard let firstItem = makeItem(forSurah: surah, reciter: reciter, ayahNumber: ayahNumber, isBismillah: isBismillah) else {
            isLoading = false
            presentPlaybackFailure(String(localized: "Unable to load this ayah audio. Check your internet connection and try again."))
            return
        }
        firstItem.preferredForwardBufferDuration = ayahStartupBuffer

        let q = AVQueuePlayer()
        q.actionAtItemEnd = .advance
        q.insert(firstItem, after: nil)
        configureFastStartPlayer(q, bufferDuration: ayahStartupBuffer)
        continueAyahItemNumbers = [
            ObjectIdentifier(firstItem): (surahNumber: surahNumber, ayahNumber: ayahNumber)
        ]

        // Retire the outgoing players via locals (see stop()).
        let retiringPlayer = player
        let retiringQueue = queuePlayer
        queuePlayer = q
        player = q
        _ = retiringPlayer; _ = retiringQueue
        observeBuffering(of: q)

        // The second ayah comes from the SCOPE rule, not from `ayahNumber < surah.numberOfAyahs`: a
        // `.page` recitation must not prime an ayah past its page, and a `.juz` / `.forever` one has to
        // be able to prime the next SURAH's first ayah (2026-10-07). It joins the queue from disk
        // (`enqueueContinueItem`); only this first ayah streams, for the fast start.
        if let next = nextContinuePosition(afterSurah: surahNumber, ayah: ayahNumber) {
            enqueueContinueItem(at: next, in: q, reciter: reciter)
        }

        statusObserver = firstItem.observe(\.status) { [weak self] itm, _ in
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                guard self.queuePlayer?.items().contains(where: { $0 === itm }) ?? false else { return }   // R5
                self.idleTimerSet(true)
                if itm.status == .readyToPlay {
                    // Paused while the ayah and its meaning downloaded: loaded, and waiting for Play.
                    let held = self.takePauseRequestedWhileFetching()
                    if !held {
                        self.whenAudioSessionReady(ifStillPlaying: true) {
                            self.queuePlayer?.playImmediately(atRate: self.recitationRate)
                        }
                    }
                    let base = "\(surah.displayName) \(surahNumber):\(ayahNumber)"
                    // Clear isLoading together with isPlaying so the control never flashes the play
                    // icon during the loading -> playing transition (synchronous writes coalesce).
                    self.isLoading = false
                    self.isPlaying = !held
                    self.isPaused  = held
                    self.nowPlayingTitle = base
                    self.nowPlayingReciter = self.ayahNowPlayingReciterName(for: reciter)
                    self.updateNowPlayingInfo()
                    self.trackWords(player: q, item: itm, surah: surahNumber, ayah: ayahNumber, reciter: reciter)
                } else if itm.status == .failed {
                    self.isLoading = false
                    PlaybackAudioCache.shared.discardCopies(of: itm)
                    let details = self.playbackFailureDetails(for: itm.error, reciter: reciter, what: String(localized: "ayah"))
                    self.presentPlaybackFailure(details.message, title: details.title)
                }
            }
        }

        queuePlayerItemObserver = q.observe(\.currentItem, options: [.old, .new]) { [weak self] qPlayer, change in
            guard let self = self else { return }
            
            if qPlayer.currentItem == nil || qPlayer.items().isEmpty {
                DispatchQueue.main.async {
                    // Only while this queue is still the one playing (2026-10-04): a play started
                    // between the KVO delivery and this block was stopped by the old queue's end.
                    guard self.queuePlayer === qPlayer else { return }
                    // Still dry: the next ayah's download can land between the KVO delivery and this
                    // block, and its insert already resumed the queue. Queueing it again here would
                    // recite that ayah twice.
                    guard qPlayer.items().isEmpty else { return }

                    // A dry queue is the END of the recitation only when the ayah that just played
                    // was the surah's last one. Mid-surah it means the next item is not ready yet
                    // (its file is still downloading), and ending there is what made "Play From
                    // Ayah" stop dead after an ayah or two on a poor connection. Hold on the loading
                    // gear instead: the download's insert resumes it, the same way the custom-range
                    // twin waits on `customRangeAwaitedPosition`.
                    // "Is there a next ayah?" is now the SCOPE's question (`nextContinuePosition`), so a
                    // dry queue at a page's or juz's last ayah ends the recitation while one mid-scope
                    // still holds and resumes - including across a surah boundary for `.juz`/`.forever`.
                    if self.continueRecitationFromAyah,
                       let s = self.currentSurahNumber,
                       let a = self.currentAyahNumber,
                       let next = self.nextContinuePosition(afterSurah: s, ayah: a),
                       let rec = self.playbackReciter ?? self.resolvedSelectedReciter() {
                        self.isLoading = true
                        // Nothing in flight for it (it was never asked for, or `makeItem` failed):
                        // ask now. Holding without this would leave the recitation with no path back.
                        if self.continueAwaitedPosition.map({ $0 != next }) ?? true {
                            self.enqueueContinueItem(at: next, in: qPlayer, reciter: rec)
                        }
                        return
                    }

                    // The last ayah of a surah read with its meaning: on to whatever a surah goes on to.
                    if self.surahPassesLeft > 0 {
                        self.moveOnFromSurahWithMeaning()
                        return
                    }
                    self.stop()
                }
                return
            }

            guard let newItem = change.newValue as? AVPlayerItem else { return }

            // KVO for `currentItem` can fire on a non-main thread; marshal all @Published
            // mutations to main and avoid force-unwrapping state another path may have reset.
            DispatchQueue.main.async {
                // The same check as the custom-range twin (2026-10-04): without it an advance
                // queued for the previous recitation moved the NEW one's ayah on by one, so the
                // highlight and the title ran an ayah ahead of the audio.
                guard self.queuePlayer === qPlayer else { return }
                guard self.currentSurahNumber != nil else { return }

                // The POSITION this item IS, not one more than the last one we published: a repeated
                // KVO for the same item now resolves to the same number instead of advancing twice.
                // It carries the surah too, so a `.juz` / `.forever` hand-off into the next surah
                // republishes the surah rather than numbering the new surah's ayahs as the old one's.
                guard let pos = self.continueAyahItemNumbers[ObjectIdentifier(newItem)] else { return }
                guard let posSurah = self.quranData.quran.first(where: { $0.id == pos.surahNumber })
                else { return }

                // Already published (a duplicate delivery for the item that is still current).
                guard pos.surahNumber != self.currentSurahNumber
                        || pos.ayahNumber != self.currentAyahNumber else { return }

                guard pos.ayahNumber <= posSurah.numberOfAyahs else {
                    self.stop()
                    return
                }

                // The surah can change mid-recitation now; publishing it keeps the reader's highlight,
                // the Now Playing title and Last Listened Ayah on the surah actually being recited.
                if self.currentSurahNumber != pos.surahNumber {
                    self.currentSurahNumber = pos.surahNumber
                }
                self.currentAyahNumber = pos.ayahNumber
                self.saveLastListenedAyah()
                // The items left behind can never come back, so their entries go with them.
                let live = Set(qPlayer.items().map { ObjectIdentifier($0) })
                self.continueAyahItemNumbers = self.continueAyahItemNumbers.filter { live.contains($0.key) }
                self.continueItemFailureObservers = self.continueItemFailureObservers.filter { live.contains($0.key) }
                if let recNow = self.playbackReciter ?? self.resolvedSelectedReciter() {
                    self.nowPlayingTitle = "\(posSurah.displayName) \(pos.surahNumber):\(pos.ayahNumber)"
                    self.nowPlayingReciter = self.ayahNowPlayingReciterName(for: recNow)
                    self.trackWords(player: qPlayer, item: newItem, surah: pos.surahNumber, ayah: pos.ayahNumber, reciter: recNow)
                    // The item that just became current starts at zero; `lastKnownSeconds` may still
                    // hold the previous item's last tick (the queue's rate never changes across an
                    // advance, so the `.playing` refresh in `bufferingStateChanged` does not fire here).
                    self.updateNowPlayingInfo(elapsed: 0)
                }

                // The scope decides whether there IS a next ayah, and which surah it is in; it joins the
                // queue once its file is on disk. (It is appended, not inserted after `newItem`: the
                // queue may have advanced past `newItem` by the time the download lands.)
                if self.continueRecitationFromAyah,
                   qPlayer.items().count < 2,
                   self.continueAwaitedPosition == nil,
                   let next = self.nextContinuePosition(afterSurah: pos.surahNumber, ayah: pos.ayahNumber),
                   let rec = self.playbackReciter ?? self.resolvedSelectedReciter() {
                    self.enqueueContinueItem(at: next, in: qPlayer, reciter: rec)
                }
            }
        }
    }

    /// Queues the ayah at `position` behind the one playing, once its file is ON DISK (2026-10-11).
    ///
    /// The queue used to take the next ayah as a fresh STREAM. AVQueuePlayer reads only a few kilobytes
    /// of a queued item ahead, so the hand-off fetched the rest just in time, and when those bytes were
    /// late the queue froze at 0:00 while it reported playing (no seek and no pause/play revived it, only
    /// a new player) or skipped the ayah's first seconds. Reproduced against a stalling local server, in
    /// a harness and in the app (`-ayahAudioBase`, `-playbackProbe`): Abu's "stops at the end of the ayah
    /// and doesn't keep going". A file on disk hands over cleanly, so the next ayah now waits for its
    /// `PlaybackAudioCache` download (custom ranges share the rule, `enqueueCustomRangeItem`); a failed
    /// download streams that one ayah as before. If the playing ayah ends first, the dry queue holds on
    /// the loading gear and this insert carries the recitation on.
    ///
    /// Inserting also starts the download of the ayah after this one (`warmContinueFile`), so a run of
    /// short ayahs is not left waiting on the network at every hand-off.
    private func enqueueContinueItem(at position: (surahNumber: Int, ayahNumber: Int), in q: AVQueuePlayer,
                                     reciter: Reciter) {
        guard let surah = quranData.quran.first(where: { $0.id == position.surahNumber }) else { return }
        let token = continueToken
        let insert = { [weak self, weak q] in
            guard let self, let q, self.queuePlayer === q, self.continueRecitationFromAyah,
                  self.continueToken == token else { return }
            guard let item = self.makeItem(forSurah: surah, reciter: reciter, ayahNumber: position.ayahNumber)
            else { return }
            item.preferredForwardBufferDuration = self.ayahStartupBuffer
            self.continueAyahItemNumbers[ObjectIdentifier(item)] = position
            // A queued ayah that fails loses its unplayable copy, so it is fetched afresh. Failing while
            // still queued behind the ayah playing, the first time, it leaves the queue and that ayah is
            // left to finish: the dry queue above asks for it again. Failing as the current ayah, or a
            // second time, it ends the recitation with the alert, as the first ayah's failure always
            // did (tolerated as the current one too, offline each ayah would fail once in turn). Unwatched, offline (the fetch
            // fails at once, so the ayah streams and fails at once) ran the highlight, the page turns
            // and Last Listened through every remaining ayah of the scope in seconds and stopped
            // silently at its end; a bad cached copy was served and failed each time.
            let failureKey = position.surahNumber * 1000 + position.ayahNumber
            self.continueItemFailureObservers[ObjectIdentifier(item)] = item.observe(\.status, options: [.new]) { [weak self, weak q] itm, _ in
                guard itm.status == .failed else { return }
                DispatchQueue.main.async { [weak self] in
                    guard let self, let q, self.queuePlayer === q, self.continueRecitationFromAyah,
                          self.continueToken == token else { return }
                    PlaybackAudioCache.shared.discardCopies(of: itm)
                    let isCurrent = self.currentSurahNumber == position.surahNumber
                        && self.currentAyahNumber == position.ayahNumber
                    if !isCurrent, self.continueFailedOnce.insert(failureKey).inserted {
                        if q.items().contains(where: { $0 === itm }) { q.remove(itm) }
                        return
                    }
                    let details = self.playbackFailureDetails(for: itm.error, reciter: reciter, what: String(localized: "ayah"))
                    self.presentPlaybackFailure(details.message, title: details.title)
                }
            }
            let ranDry = q.items().isEmpty
            q.insert(item, after: nil)
            if ranDry {
                // The ayah before it ended while this one downloaded: carry on, unless the listener
                // paused meanwhile (then `resume()` plays it).
                self.isLoading = false
                if !self.isPaused { self.playAtSpeed(q) }
            }
            self.warmContinueFile(after: position, reciter: reciter)
        }
        continueAwaitedPosition = position
        fetchAyah(forSurah: surah, reciter: reciter, ayahNumber: position.ayahNumber, isBismillah: false) { [weak self] in
            guard let self, self.continueToken == token else { return }
            self.continueAwaitedPosition = nil
            // A failed fetch streams this one ayah: `makeItem` falls back to the remote URL.
            insert()
        }
    }

    /// Starts downloading the ayah after `position` when it would stream, so it is already on disk when
    /// `enqueueContinueItem` asks for it. `PlaybackAudioCache` joins the two requests if it is not.
    private func warmContinueFile(after position: (surahNumber: Int, ayahNumber: Int), reciter: Reciter) {
        guard let next = nextContinuePosition(afterSurah: position.surahNumber, ayah: position.ayahNumber),
              let surah = quranData.quran.first(where: { $0.id == next.surahNumber })
        else { return }
        fetchAyahFiles(ayahFilesToFetch(forSurah: surah, reciter: reciter, ayahNumber: next.ayahNumber,
                                        isBismillah: false)) { _ in }
    }
    
    // MARK: - The meaning read aloud (TranslationVoice.swift)

    /// The voice that reads the meaning, while one is chosen. Read afresh for every ayah, so a change of voice
    /// is heard from the next ayah on.
    private var meaningVoice: TranslationVoice? { TranslationVoice.find(settings.translationVoiceID) }

    /// Each ayah is its recitation AND its meaning, one item made of two files.
    private var joinsMeaning: Bool { meaningVoice != nil && settings.translationVoiceArabicFirst }

    /// The passes left of a surah played ayah by ayah because its meaning is read with it (`playSurah`): 0 when
    /// what is playing is not a whole surah. There is no file of a surah with its meaning, so the ayah queue
    /// recites it, and this is what it remembers to do what a surah does at its end.
    private var surahPassesLeft = 0

    /// One stretch of audio of an ayah.
    private enum AyahPart {
        /// A slice of a surah on this device.
        case slice(file: URL, fromMs: Int, toMs: Int)
        /// A file of its own, streamed or from `PlaybackAudioCache`.
        case remote(URL)
    }

    /// What is heard for an ayah, in order: the recitation, then the meaning, or either alone. A surah played
    /// whole opens with the basmalah, as a reciter's own file of it does (At-Tawbah has none, and Al-Fatihah's
    /// is its first ayah).
    private func ayahParts(forSurah surah: Surah, reciter: Reciter, ayahNumber: Int, isBismillah: Bool) -> [AyahPart] {
        func recitation(_ surah: Surah, _ ayah: Int) -> AyahPart? {
            if !isBismillah,
               let file = reciterDownloadManager.localSurahURL(reciter: reciter, surahNumber: surah.id),
               let window = AyahTimingStore.shared.validatedWindow(reciter: reciter, surahNumber: surah.id, ayahNumber: ayah) {
                return .slice(file: file, fromMs: window.fromMs, toMs: window.toMs)
            }
            return ayahRemoteURL(forSurah: surah, reciter: reciter, ayahNumber: ayah).map(AyahPart.remote)
        }
        guard !isBismillah, let voice = meaningVoice else { return [recitation(surah, ayahNumber)].compactMap { $0 } }
        let arabic = settings.translationVoiceArabicFirst
        var parts: [AyahPart?] = []
        if opensWithBasmalah(surah: surah.id, ayah: ayahNumber) {
            parts.append(arabic ? quranData.surah(1).flatMap { recitation($0, 1) } : voice.url(surah: 1, ayah: 1).map(AyahPart.remote))
        }
        if arabic { parts.append(recitation(surah, ayahNumber)) }
        parts.append(voice.url(surah: surah.id, ayah: ayahNumber).map(AyahPart.remote))
        return parts.compactMap { $0 }
    }

    private func opensWithBasmalah(surah: Int, ayah: Int) -> Bool {
        surahPassesLeft > 0 && ayah == 1 && surah != 1 && surah != 9
    }

    /// The item of an ayah with its meaning, from files on disk; nil when it is recitation alone, or when a file
    /// is not there (the meaning could not be fetched: the ayah then plays without it).
    private func makeMeaningItem(forSurah surah: Surah, reciter: Reciter, ayahNumber: Int) -> AVPlayerItem? {
        guard let voice = meaningVoice else { return nil }
        /// The ayah's meaning by itself, streamed where it is not on disk; nil where the recitation comes first.
        func meaningAlone() -> AVPlayerItem? {
            guard !settings.translationVoiceArabicFirst, let url = voice.url(surah: surah.id, ayah: ayahNumber) else { return nil }
            return makeFastStartItem(url: PlaybackAudioCache.shared.localURL(for: url) ?? url, bufferDuration: ayahStartupBuffer)
        }
        let parts = ayahParts(forSurah: surah, reciter: reciter, ayahNumber: ayahNumber, isBismillah: false)
        if parts.count == 1 { return meaningAlone() }
        var files: [JoinedAudio.Part] = []
        for part in parts {
            switch part {
            case .slice(let file, let fromMs, let toMs): files.append(.init(file: file, window: (fromMs, toMs)))
            case .remote(let url):
                // The basmalah that opens a surah could not be fetched: the ayah's meaning still plays.
                guard let file = PlaybackAudioCache.shared.localURL(for: url) else { return meaningAlone() }
                files.append(.init(file: file))
            }
        }
        var broken: URL?
        guard let joined = JoinedAudio.compose(files, broken: &broken) else {
            PlaybackAudioCache.shared.discardCopy(at: broken)
            return meaningAlone()
        }
        let item = AVPlayerItem(asset: joined.asset)
        item.preferredForwardBufferDuration = ayahStartupBuffer
        RecitationSpeed.keepPitch(of: item)
        return item
    }

    /// Plays a whole surah with its meaning, ayah by ayah. False where that cannot be, and the surah then plays
    /// as it always did: no voice is chosen; the reciter recites another riwayah and only whole surahs (the ayahs
    /// would be Al-Minshawi's, in Hafs); or the phone is offline without every file of it, which leaves the reciter's
    /// own copy, or the offer of a downloaded one, to `playSurah`.
    private func playSurahWithMeaning(surahNumber: Int, repeatCount: Int) -> Bool {
        guard meaningVoice != nil, let reciter = resolvedSelectedReciter(forSurah: surahNumber) else { return false }
        if joinsMeaning, reciter.defaultToMinshawi, !(reciter.qiraah ?? "").isEmpty { return false }
        if !Self.isNetworkReachable {
            guard let surah = quranData.surah(surahNumber), (1...max(1, surah.numberOfAyahs)).allSatisfy({
                ayahFilesToFetch(forSurah: surah, reciter: reciter, ayahNumber: $0, isBismillah: false).isEmpty
            }) else { return false }
        }
        settings.recordSurahPlayed(surahNumber)
        return playAyah(surahNumber: surahNumber, ayahNumber: 1, continueRecitation: true, continueScope: .surah,
                        surahPasses: max(1, repeatCount))
    }

    /// The end of a surah read with its meaning: its next pass, else what follows any surah.
    private func moveOnFromSurahWithMeaning() {
        guard let number = currentSurahNumber else { return stop() }
        if surahPassesLeft > 1 {
            playAyah(surahNumber: number, ayahNumber: 1, continueRecitation: true, continueScope: .surah,
                     surahPasses: surahPassesLeft - 1)
        } else {
            moveOn(fromSurah: number, certainReciter: false)
        }
    }

    /// The recited words light up while they are heard (WordHighlight.swift): not over a meaning read by itself,
    /// nor over an ayah that opens with the basmalah, whose words start later than the timings say.
    private func trackWords(player: AVPlayer, item: AVPlayerItem, surah: Int, ayah: Int, reciter: Reciter, isBismillah: Bool = false) {
        withWordTracker {
            if !isBismillah, self.meaningVoice != nil, !self.joinsMeaning || self.opensWithBasmalah(surah: surah, ayah: ayah) {
                $0.stop()
            } else {
                // Joined to its meaning, the recitation is the item's first track.
                let recitation = (item.asset as? AVComposition).flatMap { $0.tracks.count > 1 ? $0.tracks.first : nil }
                $0.trackAyah(player: player, item: item, surah: surah, ayah: ayah, reciter: reciter, isBismillah: isBismillah,
                             recitedMs: recitation.map { $0.timeRange.duration.seconds * 1000 })
            }
        }
    }

    private func makeItem(
        forSurah surah: Surah,
        reciter: Reciter,
        ayahNumber: Int,
        isBismillah: Bool = false
    ) -> AVPlayerItem? {
        if !isBismillah, let item = makeMeaningItem(forSurah: surah, reciter: reciter, ayahNumber: ayahNumber) { return item }
        // Offline-first: a downloaded surah with a VALIDATED timing table plays this ayah as a slice of the
        // local file - the reciter's own voice, no network. Everything about the item (duration, end
        // notification, repeats) matches a standalone ayah file, so the paths below stay authoritative for
        // every other case. Bismillah inserts keep the streaming path: timing tables don't carry them.
        if !isBismillah,
           let localURL = reciterDownloadManager.localSurahURL(reciter: reciter, surahNumber: surah.id) {
            if let window = AyahTimingStore.shared.validatedWindow(reciter: reciter, surahNumber: surah.id, ayahNumber: ayahNumber),
               let item = AyahTimingStore.makeSegmentItem(localURL: localURL, fromMs: window.fromMs, toMs: window.toMs) {
                return item
            }
            // Downloaded but no table yet: kick a background fetch so the NEXT playback is offline-capable.
            AyahTimingStore.shared.fetchTimingsIfNeeded(reciter: reciter, surahNumber: surah.id)
        }

        guard let url = ayahRemoteURL(forSurah: surah, reciter: reciter, ayahNumber: ayahNumber) else {
            presentPlaybackFailure(String(localized: "A valid audio link could not be created for this ayah."))
            return nil
        }
        // A copy fetched for an earlier repeat plays from disk, with no network at all.
        if let cached = PlaybackAudioCache.shared.localURL(for: url) {
            return makeFastStartItem(url: cached, bufferDuration: ayahStartupBuffer)
        }
        return makeFastStartItem(url: url, bufferDuration: ayahStartupBuffer)
    }

    #if DEBUG
    /// `-ayahAudioBase <url>`: every streamed ayah comes from `<url>SSSAAA.mp3` instead of the reciter's
    /// host, so a local server can throttle or stall it (the network-stall repro for Play From Ayah).
    private static let debugAyahAudioBase: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-ayahAudioBase"), args.indices.contains(idx + 1) else { return nil }
        return args[idx + 1]
    }()

    /// One `-playbackProbe` line: where the recitation is, what the player says it is doing, and how long the
    /// item is and of how many files (an ayah joined to its meaning is two, `ayahParts`).
    ///
    /// `-playbackSkipSound` with it turns each item's sound off as it starts, so it runs to its end at once: the
    /// order of a whole surah, its repeats and what follows it in seconds, and on a Mac whose sound is stuck.
    func logPlaybackProbe() {
        guard let p = player else { return }
        if ProcessInfo.processInfo.arguments.contains("-playbackSkipSound") {
            p.currentItem?.tracks.forEach { $0.isEnabled = false }
        }
        let length = p.currentItem?.duration.seconds ?? -1
        let seconds = lastKnownSeconds
        let reason = p.reasonForWaitingToPlay?.rawValue ?? "-"
        NSLog("PLAYBACKPROBE %ld:%ld t=%.2f rate=%.1f tcs=%ld reason=%@ playing=%d loading=%d queued=%ld length=%.2f files=%ld",
              currentSurahNumber ?? 0, currentAyahNumber ?? 0, seconds.isFinite ? seconds : -1,
              p.rate, p.timeControlStatus.rawValue, reason, isPlaying ? 1 : 0, isLoading ? 1 : 0,
              queuePlayer?.items().count ?? -1, length.isFinite ? length : -1, p.currentItem?.tracks.count ?? 0)
    }
    #endif

    /// The streamed file of one ayah. Nil only for a malformed link.
    private func ayahRemoteURL(forSurah surah: Surah, reciter: Reciter, ayahNumber: Int) -> URL? {
        #if DEBUG
        if let base = Self.debugAyahAudioBase {
            return URL(string: base + String(format: "%03d%03d.mp3", surah.id, ayahNumber))
        }
        #endif
        let urlStr: String
        if let folder = reciter.everyayahFolder {
            // everyayah.com uses a surah+ayah filename scheme. Used for editions whose cdn.islamic.network
            // feed is unreliable - Minshawi Mujawwad's islamic.network ayahs are the Murattal recording for
            // ~1 in 5 verses (same md5), which is what audibly dropped playback to Murattal mid-surah.
            urlStr = "https://everyayah.com/data/\(folder)/\(String(format: "%03d%03d", surah.id, ayahNumber)).mp3"
        } else {
            let globalId = quranData.quran.prefix(surah.id - 1).reduce(0) { $0 + $1.numberOfAyahs } + ayahNumber
            urlStr = "https://cdn.islamic.network/quran/audio/\(reciter.ayahBitrate)/\(reciter.ayahIdentifier)/\(globalId).mp3"
        }
        return URL(string: urlStr)
    }

    /// The remote files an ayah would STREAM from right now: none when it already plays from disk (a
    /// downloaded surah's validated slice, or a cached copy), one for a recitation, two with its meaning
    /// (`ayahParts`). The downloads a repeat must wait for.
    private func ayahFilesToFetch(forSurah surah: Surah, reciter: Reciter, ayahNumber: Int, isBismillah: Bool) -> [URL] {
        let goesOnAlone = joinsMeaning && Date() < meaningUnansweredUntil
        return ayahParts(forSurah: surah, reciter: reciter, ayahNumber: ayahNumber, isBismillah: isBismillah).compactMap { part in
            guard case .remote(let url) = part, PlaybackAudioCache.shared.localURL(for: url) == nil,
                  !(goesOnAlone && TranslationVoice.reads(url)) else { return nil }
            return url
        }
    }

    /// Until when an ayah is recited without waiting for its meaning: the voice's server let one time out, and
    /// every ayah after it would have had the same silence before it.
    private var meaningUnansweredUntil = Date.distantPast

    /// `PlaybackAudioCache.fetch` for an ayah's files, remembering a voice whose server does not answer.
    private func fetchAyahFiles(_ files: [URL], completion: @escaping (Bool) -> Void) {
        let asked = Date()
        PlaybackAudioCache.shared.fetch(files) { [weak self] arrived in
            // A file that is not there is refused at once; only a silent server is worth going around.
            if !arrived, Date().timeIntervalSince(asked) > 8,
               files.contains(where: { TranslationVoice.reads($0) && PlaybackAudioCache.shared.localURL(for: $0) == nil }) {
                self?.meaningUnansweredUntil = Date().addingTimeInterval(60)
            }
            completion(arrived)
        }
    }

    /// Calls `ready` once the ayah's files are on disk or will not come: at once when nothing is missing. Asked
    /// again after each download, because the voice or its order may have been changed while it ran, and the
    /// ayah then needs another file (it was heard without its meaning).
    private func fetchAyah(forSurah surah: Surah, reciter: Reciter, ayahNumber: Int, isBismillah: Bool,
                           tried: Set<URL> = [], ready: @escaping () -> Void) {
        let files = ayahFilesToFetch(forSurah: surah, reciter: reciter, ayahNumber: ayahNumber, isBismillah: isBismillah)
            .filter { !tried.contains($0) }
        guard !files.isEmpty else { return ready() }
        fetchAyahFiles(files) { [weak self] _ in
            self?.fetchAyah(forSurah: surah, reciter: reciter, ayahNumber: ayahNumber, isBismillah: isBismillah,
                            tried: tried.union(files), ready: ready)
        }
    }
    
    private func incrementAyahIfNeeded() {
        guard
            let s = currentSurahNumber,
            let a = currentAyahNumber,
            let sur = quranData.quran.first(where: { $0.id == s }),
            a < sur.numberOfAyahs
        else { return }
        currentAyahNumber = a + 1
    }
    
    func playBismillah() { playAyah(surahNumber: 1, ayahNumber: 1, isBismillah: true) }
    
    /// Back in an ayah mode (one ayah, a repeat, or Play From Ayah): a lone tap restarts the ayah at
    /// its first repeat, a second within the window plays the previous ayah (`consumeBackTap`).
    private func ayahSkipBackward() {
        guard currentSurahNumber != nil, currentAyahNumber != nil else { return }
        if consumeBackTap() {
            ayahGoToPreviousAndPlay()
        } else {
            restartCurrentAyah()
        }
    }

    /// The current ayah from its start AND from its first repeat: "(x3/5)" goes back to "(x1/5)" in
    /// the title (Abu, 2026-10-23: back "resets to the beginning 1/X"). A Play From Ayah queue is
    /// untouched: only its current item seeks.
    private func restartCurrentAyah() {
        ayahRepeatRemaining = ayahRepeatCount
        if ayahRepeatCount > 1,
           let s = currentSurahNumber, let a = currentAyahNumber,
           let surah = quranData.quran.first(where: { $0.id == s }) {
            nowPlayingTitle = "\(surah.displayName) \(s):\(a)"
                + repeatSuffix(total: ayahRepeatCount, remaining: ayahRepeatRemaining)
        }
        restartCurrentItem()
    }
    
    /// The repeat count a skip should carry into the next ayah.
    ///
    /// Repeating N times then tapping Next should keep repeating N times - but NOT when the user is
    /// in "continue through the surah" mode, where a carried repeat would stall the recitation on
    /// the ayah it just advanced to (with Repeat Forever, permanently). In continue mode the skip
    /// resets to a single pass and the queue engine takes it from there.
    private func carriedAyahRepeatCount(continueRecitation: Bool) -> Int {
        continueRecitation ? 1 : ayahRepeatCount
    }

    // MARK: - Continue-from-ayah scope (end of page / surah / juz / forever)

    /// The last ayah a `.page` or `.juz` recitation plays, resolved ONCE at the start.
    ///
    /// `.page` reads `Ayah.page` and walks to the last ayah carrying the same page number, crossing a
    /// surah boundary when the printed page does (the mushaf's last page of a surah usually also holds
    /// the next surah's opening). It deliberately does NOT use `CustomRangeSheet.pageGroups`, which is
    /// surah-scoped and would truncate such a page.
    ///
    /// `.juz` takes the boundary straight from `QuranData.juzList`, the same static table the juz
    /// headers and the audit flag use, so a scope boundary can never disagree with the displayed juz.
    ///
    /// Returns nil when the data cannot answer (an ayah with no `page`, a juz not in the table): the
    /// caller then falls back to the surah's end, which is the pre-2026-10-07 behaviour.
    private func resolveContinueBound(
        scope: ContinueScope,
        surahNumber: Int,
        ayahNumber: Int
    ) -> (surahNumber: Int, ayahNumber: Int)? {
        switch scope {
        case .surah, .forever:
            // Both are rule-based rather than bounded: `.surah` stops at `numberOfAyahs`, `.forever`
            // at the end of An-Nas. Nothing to resolve.
            return nil

        case .page:
            guard
                let surah = quranData.quran.first(where: { $0.id == surahNumber }),
                let startAyah = surah.ayahs.first(where: { $0.id == ayahNumber }),
                let page = startAyah.page
            else { return nil }

            // Walk forward from where we are, taking every ayah still printed on this page. The scan
            // stops at the first ayah on a later page, so it costs the page's length, not the pack's.
            var bound = (surahNumber: surahNumber, ayahNumber: ayahNumber)
            var s = surahNumber
            var a = ayahNumber
            while let next = nextPosition(afterSurah: s, ayah: a, crossingSurahs: true) {
                guard
                    let nextSurah = quranData.quran.first(where: { $0.id == next.surahNumber }),
                    let nextAyah = nextSurah.ayahs.first(where: { $0.id == next.ayahNumber }),
                    nextAyah.page == page
                else { break }
                bound = next
                s = next.surahNumber
                a = next.ayahNumber
            }
            return bound

        case .juz:
            guard
                let surah = quranData.quran.first(where: { $0.id == surahNumber }),
                let startAyah = surah.ayahs.first(where: { $0.id == ayahNumber }),
                let juz = startAyah.juz,
                let entry = QuranData.juzList.first(where: { $0.id == juz })
            else { return nil }
            return (surahNumber: entry.endSurah, ayahNumber: entry.endAyah)
        }
    }

    /// The ayah after `(surah, ayah)`, stepping into the next surah when `crossingSurahs` allows it.
    /// Nil at the end of the surah (when not crossing) and at the end of An-Nas (always) - the two
    /// places a continue recitation runs out of Quran.
    private func nextPosition(
        afterSurah surahNumber: Int,
        ayah ayahNumber: Int,
        crossingSurahs: Bool
    ) -> (surahNumber: Int, ayahNumber: Int)? {
        guard let surah = quranData.quran.first(where: { $0.id == surahNumber }) else { return nil }
        if ayahNumber < surah.numberOfAyahs {
            return (surahNumber: surahNumber, ayahNumber: ayahNumber + 1)
        }
        guard crossingSurahs, surahNumber < 114,
              let next = quranData.quran.first(where: { $0.id == surahNumber + 1 }),
              next.numberOfAyahs >= 1
        else { return nil }
        return (surahNumber: next.id, ayahNumber: 1)
    }

    /// The next ayah the RUNNING continue recitation should play, or nil when it has reached its end.
    /// The single place the scope rule is applied, so the queue priming, the dry-queue resume and the
    /// prefetch can never disagree about where a recitation stops.
    private func nextContinuePosition(afterSurah surahNumber: Int, ayah ayahNumber: Int)
        -> (surahNumber: Int, ayahNumber: Int)? {
        // At or past an explicit bound, this recitation is done.
        if let bound = continueBound {
            if surahNumber == bound.surahNumber, ayahNumber >= bound.ayahNumber { return nil }
            // Past the bound's surah entirely: a bound that data drift put behind us.
            if surahNumber > bound.surahNumber { return nil }
        }

        // `.juz` and `.forever` cross by definition. `.page` crosses only as far as its own bound: a
        // printed page routinely straddles a surah end (the next surah opens halfway down it), and
        // `resolveContinueBound` already walked across that boundary to find the page's last ayah, so
        // refusing to cross here would stop the recitation at the surah end and never reach the bound
        // the user asked for. The bound checks above and below are what still stop it on time.
        let crosses = (continueScope == .juz || continueScope == .forever)
            || (continueScope == .page && continueBound != nil)
        guard let next = nextPosition(afterSurah: surahNumber, ayah: ayahNumber, crossingSurahs: crosses)
        else { return nil }

        // A bound can sit mid-surah, so the step itself has to be re-checked against it.
        if let bound = continueBound {
            if next.surahNumber > bound.surahNumber { return nil }
            if next.surahNumber == bound.surahNumber, next.ayahNumber > bound.ayahNumber { return nil }
        }
        return next
    }

    private func ayahSkipForward(continueRecitation: Bool) {
        guard
            let s = currentSurahNumber,
            let a = currentAyahNumber,
            let sur = quranData.quran.first(where: { $0.id == s })
        else { return }
        let repeatCountToKeep = carriedAyahRepeatCount(continueRecitation: continueRecitation)

        // In continue mode the SCOPE decides where Next may go: it must not step past the page or juz
        // the user asked for, and for `.juz` / `.forever` it must be able to step into the next surah.
        // `playAyah` re-resolves the bound from the ayah it is handed, so the scope is re-stated and
        // the surviving bound is restored underneath it (2026-10-07).
        if continueRecitation {
            let scope = continueScope
            let bound = continueBound
            guard let next = nextContinuePosition(afterSurah: s, ayah: a) else { return }
            playAyah(
                surahNumber: next.surahNumber,
                ayahNumber: next.ayahNumber,
                continueRecitation: true,
                continueScope: scope,
                repeatCount: repeatCountToKeep,
                surahPasses: surahPassesLeft
            )
            // A `.page` / `.juz` bound belongs to where the recitation STARTED, so keep the original
            // rather than the one just re-derived from the ayah we skipped to.
            continueBound = bound
            return
        }

        if (a + 1) <= sur.numberOfAyahs {
            playAyah(
                surahNumber: s,
                ayahNumber: a + 1,
                continueRecitation: continueRecitation,
                repeatCount: repeatCountToKeep
            )
        }
    }
    
    /// - Parameter elapsed: the position to report when the caller already knows it (a seek's target):
    ///   `currentTime()` takes the item's lock, which a seek in flight holds (see `seek`).
    private func updateNowPlayingInfo(clear: Bool = false, elapsed: Double? = nil) {
        let cmd = MPRemoteCommandCenter.shared()
        if clear {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            cmd.skipBackwardCommand.preferredIntervals = []
            cmd.skipForwardCommand.preferredIntervals = []
            cmd.skipBackwardCommand.isEnabled = false
            cmd.skipForwardCommand.isEnabled = false
            return
        }
        // The previous/next-only command set is configured once in `setupRemoteTransportControls`;
        // the `clear` branch above re-asserts the skip flags it also owns.
        var info = [String: Any]()
        info[MPMediaItemPropertyTitle] = nowPlayingTitle?.localizedDigits
        info[MPMediaItemPropertyArtist] = nowPlayingReciter
        // Only a known, finite duration: an item still loading answers `.indefinite`, and
        // `CMTimeGetSeconds` of that is NaN, which the lock screen cannot draw a bar for.
        if let dur = player?.currentItem?.duration, dur.isNumeric {
            let seconds = CMTimeGetSeconds(dur)
            if seconds.isFinite, seconds > 0 {
                info[MPMediaItemPropertyPlaybackDuration] = seconds
            }
        }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed ?? lastKnownSeconds
        info[MPNowPlayingInfoPropertyPlaybackRate] = player?.rate
        // The listener's speed is this recitation's normal rate, not a fast-forward.
        info[MPNowPlayingInfoPropertyDefaultPlaybackRate] = recitationRate
        if let artwork = Self.nowPlayingArtwork {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        #if DEBUG
        // Every write, for the unified log (`log show --predicate 'process == "iPhone"'`): the only
        // headless way to watch the lock screen's numbers across a surah hand-off.
        NSLog("NOWPLAYING title=%@ rate=%.2f elapsed=%.2f duration=%@",
              nowPlayingTitle ?? "", player?.rate ?? -1, elapsed ?? lastKnownSeconds,
              (info[MPMediaItemPropertyPlaybackDuration] as? Double).map { String(format: "%.2f", $0) } ?? "none")
        #endif
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// Decoded once: `updateNowPlayingInfo` runs on every transition and every seek, and it was
    /// re-reading the app icon from the asset catalog and wrapping it each time.
    private static let nowPlayingArtwork: MPMediaItemArtwork? = {
        guard let img = UIImage(named: AppIdentifiers.appName) else { return nil }
        return MPMediaItemArtwork(boundsSize: img.size) { _ in img }
    }()

    /// Saves where a surah was left when another recitation takes over from it. Only a pause, a stop, a seek
    /// and leaving the app saved the place, so an hour into al-Baqarah a tap on another surah filed it in the
    /// history at its first second (2026-12-25). Not at the surah's end, where `saveLastListenedSurah` names
    /// what comes next, and not over one that has not sounded yet.
    private func keepPlaceBeforeReplacing() {
        guard isPlayingSurah, !isAwaitingFirstSound, lastKnownSeconds > 1, let player else { return }
        let length = CMTimeGetSeconds(player.currentItem?.duration ?? .zero)
        guard !(length > 0 && length - lastKnownSeconds < 1.5) else { return }
        saveLastListenedSurah()
    }

    func saveLastListenedSurah() {
        guard settings.saveLastListenedSurah else { return }
        guard
            nowPlayingTitle != nil,
            let num = currentSurahNumber,
            let p = player
        else { return }
        let rec = playbackReciter ?? settings.resolvedSelectedReciterIgnoringRandom()
        guard let rec else { return }

        let currDur = lastKnownSeconds   // never `currentTime()` on main (see `lastKnownSeconds`)
        // A stream whose length is not known yet answers "indefinite", which is not a number in seconds,
        // and a place holding one cannot be written down (JSON has no such number): the save failed and the
        // place a surah was left at in its first second or two was lost (2026-12-25). 0 means "not known
        // yet" everywhere this is read, and it is filled in once the length arrives.
        let rawFullDur = CMTimeGetSeconds(p.currentItem?.duration ?? .zero)
        let fullDur = rawFullDur.isFinite ? rawFullDur : 0

        if isPlayingSurah, let sur = quranData.quran.first(where: { $0.id == num }) {
            let previous = settings.lastListenedSurah
            defer {
                // The Last Listened widget names the surah and reciter; the position inside it reaches the
                // widget on the backgrounding flush. Reloading on the periodic duration patch too would
                // spend the widget's WidgetKit budget on a single listening session.
                if let now = settings.lastListenedSurah,
                   previous?.surahNumber != now.surahNumber || previous?.reciter.name != now.reciter.name {
                    settings.refreshQuranWidgets(.lastListenedSurah)
                }
            }
            // Tolerance, not ==: currentTime() and the item duration are Doubles from different clocks and
            // are almost never bit-identical, so exact equality made the "advance to the next surah" record
            // essentially unreachable.
            let endReached = fullDur > 0 && fullDur.isFinite && (fullDur - currDur) < 0.5
            // The next one this reciter recorded: a partial reciter's last surah left a place that could
            // only say "has not recorded this surah".
            let nextSurahNumber: Int? = !endReached || settings.reciteType == "End Recitation" ? nil
                : Self.recordedSurah(from: num, step: settings.reciteType == "Continue to Previous" ? -1 : 1) { rec.carriesSurah($0) }

            if let nxt = nextSurahNumber, let nSur = quranData.quran.first(where: { $0.id == nxt }) {
                // No withAnimation: this republishes observing screens (e.g. SurahView); animating it
                // mid-scroll causes a visible jump when playback ends.
                //
                // fullDuration starts at 0 (every consumer guards `> 0`) and is patched in asynchronously.
                // It used to come from a SYNCHRONOUS `AVURLAsset.duration` on the next surah's REMOTE mp3 -
                // blocking network I/O on the main thread, a multi-second freeze when the next surah wasn't
                // downloaded and the connection was slow.
                settings.lastListenedSurah = LastListenedSurah(
                    surahNumber: nxt,
                    surahName: nSur.nameTransliteration,
                    reciter: rec,
                    currentDuration: 0,
                    fullDuration: 0,
                    savedAt: Date()
                )
                loadSurahDurationAsync(surahNumber: nxt, reciter: rec)
            } else {
                // A surah that finished with nowhere to continue (End Recitation, an-Nas, or
                // al-Fatihah going backward) is saved at its START (2026-10-04). Saved at its full
                // length, every resume (the tile, the widget, Siri, CarPlay's Continue Listening)
                // sought to the last second and stopped at once.
                settings.lastListenedSurah = LastListenedSurah(
                    surahNumber: num,
                    surahName: sur.nameTransliteration,
                    reciter: rec,
                    currentDuration: endReached ? 0 : currDur,
                    fullDuration: fullDur,
                    savedAt: Date()
                )
            }
        }
    }

    /// Persists the current single-ayah / custom-range position as the "Last Listened Ayah". Full-surah
    /// playback is handled by `saveLastListenedSurah()` instead, so this no-ops during surah playback.
    ///
    /// Settled 0.8 s (the `noteLastRead` rule, Phase 5 step 3): the write is a JSON encode, two
    /// defaults writes, a history append and a `Settings` publish that re-runs every reader row, so
    /// a run of skips coalesces into one. The position is snapshotted at the call, so a stop that
    /// clears the player's numbers before the settle still commits the right ayah. `immediate`
    /// flushes now (stop, backgrounding).
    func saveLastListenedAyah(immediate: Bool = false) {
        guard settings.saveLastListenedAyah else { return }
        // A header's Bismillah is not a place in the Quran to come back to (see `isPlayingBismillah`).
        guard !isPlayingBismillah else { return }
        guard !isPlayingSurah,
              let surahNum = currentSurahNumber,
              let ayahNum = currentAyahNumber,
              let surah = quranData.quran.first(where: { $0.id == surahNum })
        else { return }
        let rec = playbackReciter ?? settings.resolvedSelectedReciterIgnoringRandom()
        guard let rec else { return }
        // Another pass of the ayah already saved (one ayah on repeat, a range that repeats each ayah): the
        // place is the same, only its stamp would move, and each pass encoded it and wrote it to both stores
        // again, the phone locked or not. A pause, a stop and leaving the app all save with `immediate` and
        // stamp it afresh (2026-12-26).
        if !immediate, pendingLastListenedAyahWork == nil, let stored = settings.lastListenedAyah,
           stored.surahNumber == surahNum, stored.ayahNumber == ayahNum, stored.reciter == rec { return }
        let record = LastListenedAyah(
            surahNumber: surahNum,
            surahName: surah.nameTransliteration,
            ayahNumber: ayahNum,
            reciter: rec,
            savedAt: Date()
        )
        pendingLastListenedAyahWork?.cancel()
        if immediate {
            commitLastListenedAyah(record, publish: true)
            return
        }
        let work = DispatchWorkItem { [weak self] in self?.commitLastListenedAyah(record, publish: false) }
        pendingLastListenedAyahWork = work
        pendingLastListenedAyahRecord = record
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    private var pendingLastListenedAyahWork: DispatchWorkItem?
    /// The position `pendingLastListenedAyahWork` is about to commit, kept so a flush can commit it
    /// early (a work item cannot be asked what it holds).
    private var pendingLastListenedAyahRecord: LastListenedAyah?
    private var storageObserver: StoredContentObserver?

    /// Commits the position a debounce is still holding (`Settings.flushPendingWritesNotification`).
    /// Playback carries on: this is the write, 0.8 s early, and nothing else.
    private func flushPendingLastListenedAyah() {
        guard let record = pendingLastListenedAyahRecord else { return }
        pendingLastListenedAyahWork?.cancel()
        commitLastListenedAyah(record, publish: false)
    }

    /// The count the reading places are still in, while a move of them waits for the new riwayah's text.
    private var placesCount: String?
    private var placesTask: Task<Void, Never>?

    /// Where the reader left off, the page reader's own place and the reading history are a surah and an ayah
    /// number in the count of the riwayah on screen. When that changes they move to the number the same words have
    /// in the new count: "Last Read 2:255" read in Hafs opened Warsh two ayahs further on. The texts are aligned
    /// off the main thread (a riwayah's first use loads its text), and a place written meanwhile is already in the
    /// new count, so only what still stands as it did is moved.
    private func carryReadingPlaces(from riwayah: String) {
        settings.flushPendingLastRead()
        let from = placesCount ?? Settings.numberingTag(for: riwayah)
        let to = settings.numberingTag
        placesTask?.cancel()
        placesCount = nil
        guard from != to else { return }
        placesCount = from

        let lastRead = (surah: settings.lastReadSurah, ayah: settings.lastReadAyah, stamp: ReadingState.shared.lastReadTimestampRaw)
        #if os(iOS)
        let page = MushafResumePosition.load()
        #else
        let page: (surah: Int, ayah: Int)? = nil
        #endif
        let history = readingHistory
        let quranData = quranData
        placesTask = Task { [weak self] in
            while quranData.quran.count < 114 {
                try? await Task.sleep(nanoseconds: 200_000_000)
                guard !Task.isCancelled else { return }
            }
            let moved = await Task.detached(priority: .userInitiated) { () -> (lastRead: Int, page: Int, history: [UUID: Int]) in
                func number(_ surah: Int, _ ayah: Int) -> Int {
                    guard surah > 0, ayah > 0 else { return ayah }
                    return QiraahComparison.number(ayah, surahID: surah, from: from, to: to, quranData: quranData)
                }
                return (number(lastRead.surah, lastRead.ayah), page.map { number($0.surah, $0.ayah) } ?? 0,
                        Dictionary(history.map { ($0.id, number($0.surahNumber, $0.ayahNumber)) }, uniquingKeysWith: { first, _ in first }))
            }.value
            guard let self, !Task.isCancelled else { return }
            self.placesCount = nil
            self.placesTask = nil
            if self.settings.lastReadSurah == lastRead.surah, self.settings.lastReadAyah == lastRead.ayah,
               ReadingState.shared.lastReadTimestampRaw == lastRead.stamp, moved.lastRead != lastRead.ayah {
                ReadingState.shared.record(surah: lastRead.surah, ayah: moved.lastRead, at: lastRead.stamp)
                self.settings.refreshQuranWidgets(.lastRead)
            }
            #if os(iOS)
            if let page, let now = MushafResumePosition.load(), now == page, moved.page != page.ayah {
                MushafResumePosition.save(surah: page.surah, ayah: moved.page)
            }
            #endif
            guard history.contains(where: { moved.history[$0.id] != $0.ayahNumber }) else { return }
            self.readingHistory = self.normalizeReadingHistory(self.readingHistory.map { item in
                ReadingHistoryItem(id: item.id, surahNumber: item.surahNumber, surahName: item.surahName,
                                   ayahNumber: moved.history[item.id] ?? item.ayahNumber, timestamp: item.timestamp)
            })
            self.lastSavedReadingPosition = self.readingHistory.first.map { ($0.surahNumber, $0.ayahNumber) }
        }
    }

    /// The three histories on disk changed underneath this object (a restore, an erase). Read
    /// FIRST, assign after: each list persists itself on assignment, so emptying one before
    /// reading it would write the empty list over the restored one.
    private func reloadHistoryFromStorage() {
        let defaults = UserDefaults.standard
        let listening = defaults.data(forKey: Self.listeningHistoryKey)
            .flatMap { UserDataRescue.decodeList(ListeningHistoryItem.self, from: $0, key: Self.listeningHistoryKey, decoder: Settings.decoder) } ?? []
        let reading = defaults.data(forKey: Self.readingHistoryKey)
            .flatMap { UserDataRescue.decodeList(ReadingHistoryItem.self, from: $0, key: Self.readingHistoryKey, decoder: Settings.decoder) } ?? []
        let ayahListening = defaults.data(forKey: Self.ayahListeningHistoryKey)
            .flatMap { UserDataRescue.decodeList(AyahListeningHistoryItem.self, from: $0, key: Self.ayahListeningHistoryKey, decoder: Settings.decoder) } ?? []

        listeningHistory = normalizeListeningHistory(listening)
        lastSavedListeningSurahNumber = listeningHistory.first?.surahNumber
        readingHistory = normalizeReadingHistory(reading.map(Self.clampedReadingHistoryItem))
        lastSavedReadingPosition = readingHistory.first.map { ($0.surahNumber, $0.ayahNumber) }
        ayahListeningHistory = normalizeAyahListeningHistory(ayahListening)
    }

    /// `publish: false` is the mid-playback path: the position lands in the defaults silently (the
    /// reader follows the player's own publishes, and the badge on the pill reads the value on its
    /// next pass), and the widget is NOT reloaded per ayah, which spent the WidgetKit budget of a
    /// day on one listening session. Stop, pause and backgrounding commit with `publish: true`,
    /// which publishes Settings once and reloads the Last Listened widget.
    private func commitLastListenedAyah(_ record: LastListenedAyah, publish: Bool) {
        pendingLastListenedAyahWork = nil
        pendingLastListenedAyahRecord = nil
        let previous = settings.lastListenedAyah
        let moved = previous?.surahNumber != record.surahNumber || previous?.ayahNumber != record.ayahNumber
        // When moving to a new ayah, push the previous one into the listening history below the row. Not
        // the ayahs one recitation runs through: a page of them pushed out all ten entries kept
        // (2026-12-25). The last of them goes in when something else is played.
        if let previous, moved,
           !Self.runsOn(from: previous, to: record, recitingOn: continueRecitationFromAyah || isPlayingCustomRange) {
            recordAyahListeningHistory(previous)
        }
        settings.setLastListenedAyah(record, publish: publish)
        if publish {
            settings.refreshQuranWidgets(.lastListenedAyah)
        }
    }

    /// Whether `record` is only the next step of the recitation `previous` belongs to: the same voice, a
    /// moment on (the ayah after, or the first of the surah after).
    static func runsOn(from previous: LastListenedAyah, to record: LastListenedAyah, recitingOn: Bool) -> Bool {
        guard recitingOn, previous.reciter.name == record.reciter.name else { return false }
        if previous.surahNumber == record.surahNumber { return abs(record.ayahNumber - previous.ayahNumber) < 5 }
        return record.surahNumber == previous.surahNumber + 1 && record.ayahNumber <= 1
    }

    /// Adds a previously listened ayah to the history. Deduped by surah:ayah AND reciter: replaying the
    /// same ayah with the same reciter replaces the old entry and moves it to the top with a fresh
    /// timestamp; a different reciter is its own entry. Newest first, capped at 10.
    func recordAyahListeningHistory(_ entry: LastListenedAyah) {
        let item = AyahListeningHistoryItem(
            surahNumber: entry.surahNumber,
            surahName: entry.surahName,
            ayahNumber: entry.ayahNumber,
            reciter: entry.reciter
        )
        var updated = ayahListeningHistory.filter {
            !($0.surahNumber == entry.surahNumber
              && $0.ayahNumber == entry.ayahNumber
              && $0.reciter.name == entry.reciter.name)
        }
        updated.insert(item, at: 0)
        ayahListeningHistory = normalizeAyahListeningHistory(updated)
    }

    private func normalizeAyahListeningHistory(_ items: [AyahListeningHistoryItem]) -> [AyahListeningHistoryItem] {
        var seenKeys = Set<String>()
        var normalized: [AyahListeningHistoryItem] = []
        for item in items {
            let key = "\(item.surahNumber)-\(item.ayahNumber)-\(item.reciter.name)"
            if seenKeys.insert(key).inserted {
                normalized.append(item)
            }
        }
        return Array(normalized.prefix(10))
    }

    private func persistAyahListeningHistory() {
        let normalized = normalizeAyahListeningHistory(ayahListeningHistory)
        let hasChanged = normalized.count != ayahListeningHistory.count ||
            normalized.map { "\($0.surahNumber)-\($0.ayahNumber)" } !=
            ayahListeningHistory.map { "\($0.surahNumber)-\($0.ayahNumber)" }
        if hasChanged {
            ayahListeningHistory = normalized
            return
        }

        if let data = try? Settings.encoder.encode(normalized) {
            UserDefaults.standard.set(data, forKey: Self.ayahListeningHistoryKey)
        }
    }

    /// Records listening history when a new surah starts: the surah being DISPLACED from Last Listened
    /// goes into history, carrying its real Reciter and the position where the user stopped - so each
    /// history row can offer "resume from here" as well as "from the beginning". Deduped by surah AND
    /// reciter: replaying the same pair replaces the old entry at the top with a fresh timestamp; a
    /// different reciter (or surah) is its own entry. Newest first, cap 10.
    func recordListeningHistory(surahNumber: Int, surahName: String, reciter: String) {
        guard let previous = settings.lastListenedSurah else {
            lastSavedListeningSurahNumber = surahNumber
            return
        }
        // Restarting the same surah with the same reciter merely refreshes Last Listened - nothing was
        // displaced, so there is nothing to file into history.
        if previous.surahNumber == surahNumber,
           previous.reciter.displayNameWithEnglishQiraah == reciter {
            lastSavedListeningSurahNumber = surahNumber
            return
        }

        let item = ListeningHistoryItem(
            surahNumber: previous.surahNumber,
            surahName: previous.surahName,
            reciter: previous.reciter,
            currentDuration: previous.currentDuration,
            fullDuration: previous.fullDuration
        )

        var updated = listeningHistory.filter {
            !($0.surahNumber == previous.surahNumber && $0.reciter.name == previous.reciter.name)
        }
        updated.insert(item, at: 0)
        listeningHistory = normalizeListeningHistory(updated)

        lastSavedListeningSurahNumber = surahNumber
    }

    /// Resumes a history entry: it becomes Last Listened again, with its own reciter and position,
    /// and plays through the certain-reciter resume path. What it displaces is filed into history
    /// FIRST (2026-10-04): the play's own filing compares against Last Listened, which by then is
    /// this entry, so the surah it replaced vanished from both lists with its position. One path for
    /// the phone's history rows and CarPlay's Recently Played.
    @discardableResult
    func resumeHistoryItem(_ item: ListeningHistoryItem) -> Bool {
        keepPlaceBeforeReplacing()
        recordListeningHistory(surahNumber: item.surahNumber, surahName: item.surahName,
                               reciter: item.reciter.displayNameWithEnglishQiraah)
        settings.lastListenedSurah = LastListenedSurah(
            surahNumber: item.surahNumber,
            surahName: item.surahName,
            reciter: item.reciter,
            currentDuration: item.currentDuration ?? 0,
            fullDuration: item.fullDuration ?? 0
        )
        return playSurah(surahNumber: item.surahNumber, surahName: item.surahName, certainReciter: true, fromHistory: true)
    }

    /// A surah the chosen reciter recorded, at random (R3: Dibirov carries 24, Minshawi 1387 26); the
    /// Random reciter draws from all 114. The phone, CarPlay and Siri share it (2026-10-04: the last
    /// two drew from all 114, and about four times in five the reciter had not recorded the pick).
    func randomRecordedSurah() -> Surah? {
        let chosen = settings.reciter == Settings.randomReciterName ? nil : settings.resolvedSelectedReciterIgnoringRandom()
        let recorded = quranData.quran.filter { chosen?.carriesSurah($0.id) ?? true }
        return (recorded.isEmpty ? quranData.quran : recorded).randomElement()
    }
    
    /// Records reading history with hybrid deduplication.
    /// Only saves if switching to different Surah OR moving 5+ ayahs away within same Surah.
    /// Also prevents saving if it matches the current last read ayah.
    func recordReadingHistory(surahNumber: Int, surahName: String, ayahNumber: Int) {
        let normalizedAyah = max(1, ayahNumber)

        // A position already in history isn't a duplicate to drop - it moves to the top as the newest
        // entry with a fresh timestamp.
        if readingHistory.contains(where: { $0.surahNumber == surahNumber && $0.ayahNumber == normalizedAyah }) {
            var updated = readingHistory.filter { !($0.surahNumber == surahNumber && $0.ayahNumber == normalizedAyah) }
            updated.insert(ReadingHistoryItem(surahNumber: surahNumber, surahName: surahName, ayahNumber: normalizedAyah), at: 0)
            readingHistory = normalizeReadingHistory(updated)
            lastSavedReadingPosition = (surahNumber, normalizedAyah)
            return
        }
        
        // Don't save if it matches the current last read ayah
        if settings.lastReadSurah == surahNumber && settings.lastReadAyah == normalizedAyah {
            return
        }
        
        let shouldSave: Bool
        
        if let last = lastSavedReadingPosition {
            if last.surahNumber != surahNumber {
                // Different surah - always save
                shouldSave = true
            } else if abs(last.ayahNumber - normalizedAyah) >= 5 {
                // Same surah but 5+ ayahs away - save
                shouldSave = true
            } else {
                // Same surah and within 4 ayahs - don't save
                shouldSave = false
            }
        } else {
            // First time - always save
            shouldSave = true
        }
        
        if shouldSave {
            let item = ReadingHistoryItem(
                surahNumber: surahNumber,
                surahName: surahName,
                ayahNumber: normalizedAyah
            )
            
            readingHistory.insert(item, at: 0)
            readingHistory = normalizeReadingHistory(readingHistory)

            lastSavedReadingPosition = (surahNumber, normalizedAyah)
        }
    }

    /// The place Last Read has just left for another surah (`Settings.lastReadLeftSurahNotification`), put at
    /// the top of the reading history. Not through `recordReadingHistory`: its checks are for a reader being
    /// opened, and would drop a place within four ayahs of the one filed when this surah was opened.
    func fileReadingPlaceLeft(surahNumber: Int, ayahNumber: Int) {
        guard let surah = quranData.surah(surahNumber) else { return }
        let ayah = max(1, ayahNumber)
        var updated = readingHistory.filter { !($0.surahNumber == surahNumber && $0.ayahNumber == ayah) }
        updated.insert(ReadingHistoryItem(surahNumber: surahNumber, surahName: surah.nameTransliteration, ayahNumber: ayah), at: 0)
        readingHistory = normalizeReadingHistory(updated)
        lastSavedReadingPosition = (surahNumber, ayah)
    }

    private func normalizeListeningHistory(_ items: [ListeningHistoryItem]) -> [ListeningHistoryItem] {
        var seenKeys = Set<String>()
        var normalized: [ListeningHistoryItem] = []

        for item in items {
            let key = "\(item.surahNumber)-\(item.reciter.name)"
            if seenKeys.insert(key).inserted {
                normalized.append(item)
            }
        }

        return Array(normalized.prefix(10))
    }

    private func normalizeReadingHistory(_ items: [ReadingHistoryItem]) -> [ReadingHistoryItem] {
        var seenKeys = Set<String>()
        var normalized: [ReadingHistoryItem] = []

        for item in items {
            let key = "\(item.surahNumber)-\(item.ayahNumber)"
            if seenKeys.insert(key).inserted {
                normalized.append(item)
            }
        }

        return Array(normalized.prefix(10))
    }

    private func persistListeningHistory() {
        let normalized = normalizeListeningHistory(listeningHistory)
        let hasChanged = normalized.count != listeningHistory.count ||
            normalized.map(\.surahNumber) != listeningHistory.map(\.surahNumber)
        if hasChanged {
            listeningHistory = normalized
            return
        }

        if let data = try? Settings.encoder.encode(normalized) {
            UserDefaults.standard.set(data, forKey: Self.listeningHistoryKey)
        }
    }

    private func persistReadingHistory() {
        let normalized = normalizeReadingHistory(readingHistory)
        let hasChanged = normalized.count != readingHistory.count ||
            normalized.map { "\($0.surahNumber)-\($0.ayahNumber)" } !=
            readingHistory.map { "\($0.surahNumber)-\($0.ayahNumber)" }
        if hasChanged {
            readingHistory = normalized
            return
        }

        if let data = try? Settings.encoder.encode(normalized) {
            UserDefaults.standard.set(data, forKey: Self.readingHistoryKey)
        }
    }

    /// A stored reading row with its ayah clamped to 1, keeping the row's own id and time. Rebuilding
    /// the row from its three fields gave it a new id and `Date()`, and the load then persisted that, so
    /// every launch and every restore restamped the whole reading history with the moment it was read
    /// back (and changed the iCloud digest, uploading an "edited" backup each time).
    static func clampedReadingHistoryItem(_ item: ReadingHistoryItem) -> ReadingHistoryItem {
        ReadingHistoryItem(id: item.id, surahNumber: item.surahNumber, surahName: item.surahName,
                           ayahNumber: max(1, item.ayahNumber), timestamp: item.timestamp)
    }

    private func loadHistoryFromDefaults() {
        if let listeningData = UserDefaults.standard.data(forKey: Self.listeningHistoryKey),
           let decodedListening = UserDataRescue.decodeList(ListeningHistoryItem.self, from: listeningData, key: Self.listeningHistoryKey, decoder: Settings.decoder) {
            listeningHistory = normalizeListeningHistory(decodedListening)
            if let firstListening = listeningHistory.first {
                lastSavedListeningSurahNumber = firstListening.surahNumber
            }
        }

        if let readingData = UserDefaults.standard.data(forKey: Self.readingHistoryKey),
           let decodedReading = UserDataRescue.decodeList(ReadingHistoryItem.self, from: readingData, key: Self.readingHistoryKey, decoder: Settings.decoder) {
            readingHistory = normalizeReadingHistory(decodedReading.map(Self.clampedReadingHistoryItem))
            if let firstReading = readingHistory.first {
                lastSavedReadingPosition = (firstReading.surahNumber, firstReading.ayahNumber)
            }
        }

        if let ayahListeningData = UserDefaults.standard.data(forKey: Self.ayahListeningHistoryKey),
           let decodedAyahListening = UserDataRescue.decodeList(AyahListeningHistoryItem.self, from: ayahListeningData, key: Self.ayahListeningHistoryKey, decoder: Settings.decoder) {
            ayahListeningHistory = normalizeAyahListeningHistory(decodedAyahListening)
        }
    }

    
    /// Loads the surah's duration off-main (the asset may be a remote mp3 - loading it synchronously
    /// blocked the main thread on the network) and patches it into the just-written "last listened" record,
    /// but only if that record is still the one this load was started for.
    private func loadSurahDurationAsync(surahNumber: Int, reciter: Reciter) {
        #if os(iOS)
        guard let url = URL(string: "\(reciter.surahLink)\(String(format: "%03d", surahNumber)).mp3") else { return }

        Task.detached(priority: .utility) {
            let duration = (try? await AVURLAsset(url: url, options: ReciterAudioHosting.assetOptions(for: url)).load(.duration)) ?? .invalid
            guard duration.isValid, !duration.isIndefinite else { return }
            let seconds = CMTimeGetSeconds(duration)
            guard seconds.isFinite, seconds > 0 else { return }

            await MainActor.run {
                let settings = Settings.shared
                guard let current = settings.lastListenedSurah,
                      current.surahNumber == surahNumber,
                      current.reciter.ayahIdentifier == reciter.ayahIdentifier,
                      current.fullDuration == 0 else { return }
                settings.lastListenedSurah = LastListenedSurah(
                    surahNumber: current.surahNumber,
                    surahName: current.surahName,
                    reciter: current.reciter,
                    currentDuration: current.currentDuration,
                    fullDuration: seconds,
                    // A duration patch, not a new listen - keep the original stamp.
                    savedAt: current.savedAt
                )
            }
        }
        #endif
    }
    
    /// Playback no longer owns the idle timer (Phase 5 step 12). It used to keep the screen awake
    /// while audio played from ANY tab, phone in pocket included; `ScreenWakeLock` now keeps it awake
    /// for the moving highlight and for the Keep Screen On setting. Kept as a no-op so the eleven call
    /// sites stay where they document the playback transitions.
    func idleTimerSet(_ disabled: Bool) {}
}

final class ReciterDownloadManager: NSObject, ObservableObject, URLSessionDownloadDelegate {
    static let shared = ReciterDownloadManager()

    struct DownloadState: Equatable {
        var isDownloading = false
        var completedSurahs = 0
        var totalSurahs = 114
        var totalBytes: Int64 = 0
        var currentSurahNumber: Int?
        var currentSurahProgress: Double = 0
        var errorMessage: String?
        /// Surahs asked for one by one and not here yet, in order. Empty while the whole reciter downloads.
        var singleSurahs: [Int] = []
        /// How far each of those is, 0 to 1. A surah missing here is waiting its turn.
        var progressBySurah: [Int: Double] = [:]
    }

    @Published private(set) var statesByReciterID: [String: DownloadState] = [:]

    private let sessionIdentifier = AppIdentifiers.reciterDownloadsBackgroundSessionIdentifier
    private let fileManager = FileManager.default
    /// In-flight download tasks per reciter, keyed by surah number. Several run at once (see
    /// `maxConcurrentSurahDownloads`): the old one-at-a-time chain needed the app WOKEN after every
    /// single file to enqueue the next, and iOS throttles those wake-ups hard - so a "Download all"
    /// crawled or stalled the moment the app left the foreground. A window of tasks lets the background
    /// session keep transferring on its own between wake-ups.
    private var activeTasks: [String: [Int: URLSessionDownloadTask]] = [:]
    /// Surahs whose task is being CREATED (the timing-mapped reciters resolve their download URL
    /// asynchronously first), so a refill pass does not enqueue the same surah twice.
    private var reservedSurahs: [String: Set<Int>] = [:]
    private let maxConcurrentSurahDownloads = 4
    /// The reciters whose Download All is not finished, kept on this device. iOS may end the app while the
    /// four surahs in flight go on without it; what came after them was known only to the app that was
    /// ended, so the download stopped there for good (2026-12-25). Main thread only.
    private static let runsKey = "reciterDownloadAllRuns"
    private var runs: Set<String> = Set(UserDefaults.standard.stringArray(forKey: ReciterDownloadManager.runsKey) ?? []) {
        didSet {
            guard runs != oldValue else { return }
            if runs.isEmpty {
                UserDefaults.standard.removeObject(forKey: Self.runsKey)
            } else {
                UserDefaults.standard.set(runs.sorted(), forKey: Self.runsKey)
            }
        }
    }
    /// Surahs asked for one at a time (ReciterSurahsView.swift), by reciter, kept on this device like the runs
    /// above and for the same reason. Only these are fetched: a surah that lands never brings on the rest of
    /// the reciter, which is what a run is for. Main thread only.
    private static let singlesKey = "reciterDownloadSurahs"
    private var singles: [String: Set<Int>] = (UserDefaults.standard.dictionary(forKey: ReciterDownloadManager.singlesKey) as? [String: [Int]] ?? [:])
        .mapValues { Set($0) } {
        didSet {
            guard singles != oldValue else { return }
            if singles.isEmpty {
                UserDefaults.standard.removeObject(forKey: Self.singlesKey)
            } else {
                UserDefaults.standard.set(singles.mapValues { $0.sorted() }, forKey: Self.singlesKey)
            }
        }
    }
    /// When each reciter's progress bar last published (`didWriteData`'s throttle).
    private var lastProgressPublish: [String: TimeInterval] = [:]
    private var backgroundCompletionHandler: (() -> Void)?
    private let dedupeQueue = DispatchQueue(label: AppIdentifiers.reciterDownloadDedupeQueueLabel, qos: .utility)

    private lazy var session: URLSession = {
        let configuration = URLSessionConfiguration.background(withIdentifier: sessionIdentifier)
        configuration.isDiscretionary = false
        configuration.sessionSendsLaunchEvents = true
        configuration.waitsForConnectivity = true
        // A stalled transfer must eventually FAIL (and enter the per-surah retry path) rather than sit
        // in the background-session default of 7 days while the UI shows a frozen progress bar.
        // Two hours, not one: a long surah on a slow connection (280 MB at half a megabit is over an
        // hour) reached the cap every time, and each of its three tries began again at zero
        // (2026-12-25). What a broken try had fetched is kept now as well (`resumeDataByKey`).
        configuration.timeoutIntervalForResource = 2 * 60 * 60
        return URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
    }()

    private override init() {
        super.init()
        // The background `URLSession` (a process-wide service, tens of milliseconds to create) and its
        // task query used to run right here, inside `QuranPlayer.init`, inside `AlIslamApp.init`: part
        // of every cold launch's first frame for a download nobody may have. Past the reveal instead;
        // `session` is lazy, so a system relaunch for background events still creates it on demand
        // from the AppDelegate hand-off, and the reciter list shows a resumed download a few seconds
        // after launch instead of at once.
        Task { @MainActor [weak self] in
            await AppReveal.waitUntilRevealed()
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            self?.restoreOngoingDownloads()
        }
        dedupeQueue.async {
            // The folder's keep-out-of-the-backup mark, off the main thread (2026-12-26): it was disk work
            // inside every launch's first frame.
            self.configureBaseDirectory()
            self.deduplicateExistingDownloadsIfNeeded()
            // The shared copies no reciter's folder holds any more: every recitation removed before
            // 2026-12-23 left its audio behind here (see `pruneUnusedSharedAudioFiles`).
            try? self.pruneUnusedSharedAudioFiles()
        }
    }

    func state(for reciter: Reciter) -> DownloadState {
        return statesByReciterID[reciter.id] ?? blankState(for: reciter.id)
    }

    /// Nothing downloaded yet, out of the surahs this reciter recorded: `DownloadState()` alone counts to 114,
    /// and a partial reciter's finished download then stopped short of 100%.
    private func blankState(for reciterID: String) -> DownloadState {
        DownloadState(totalSurahs: reciters.first { $0.id == reciterID }?.carriedSurahCount ?? 114)
    }

    /// Read-only snapshot for SwiftUI rendering. Does not publish any state changes.
    func stateSnapshot(for reciter: Reciter) -> DownloadState {
        if let existing = statesByReciterID[reciter.id] {
            return existing
        }
        let (count, bytes) = downloadedStats(for: reciter)
        return DownloadState(
            isDownloading: false,
            completedSurahs: count,
            // The reciter's CARRIED count, not 114: a partial-mushaf reciter's finished download
            // otherwise reads ~96% forever ("109 of 114").
            totalSurahs: reciter.carriedSurahCount,
            totalBytes: bytes,
            errorMessage: nil
        )
    }

    /// `ensureStateLoaded` for a whole list in ONE publish: the reciter list's appear called it per
    /// reciter, a publish (and a list pass) each (Quality Guide F6).
    func ensureStatesLoaded(for reciters: [Reciter]) {
        var updated = statesByReciterID
        for reciter in reciters where updated[reciter.id] == nil {
            let (count, bytes) = downloadedStats(for: reciter)
            updated[reciter.id] = DownloadState(
                isDownloading: false,
                completedSurahs: count,
                totalSurahs: reciter.carriedSurahCount,
                totalBytes: bytes,
                errorMessage: nil
            )
        }
        if updated != statesByReciterID { statesByReciterID = updated }
    }

    func ensureStateLoaded(for reciter: Reciter) {
        guard statesByReciterID[reciter.id] == nil else { return }
        let (count, bytes) = downloadedStats(for: reciter)
        statesByReciterID[reciter.id] = DownloadState(
            isDownloading: false,
            completedSurahs: count,
            totalSurahs: reciter.carriedSurahCount,
            totalBytes: bytes,
            errorMessage: nil
        )
    }

    /// Where a surah's ayah-timing table lives (or will live) - unlike `localSurahURL`, this does NOT
    /// require the audio file to exist yet, because the table is fetched alongside the download itself.
    func timingsFileURL(reciter: Reciter, surahNumber: Int) -> URL {
        try? ensureReciterDirectoryExists(reciter: reciter)
        return reciterDirectoryURL(reciter: reciter)
            .appendingPathComponent(String(format: "%03d.timings.json", surahNumber), isDirectory: false)
    }

    /// Where a surah's WORD timings live (`AyahWordTimingStore`): beside the ayah table, fetched for
    /// the recited-word highlight whether or not the surah is downloaded.
    func wordTimingsFileURL(reciter: Reciter, surahNumber: Int) -> URL {
        try? ensureReciterDirectoryExists(reciter: reciter)
        return reciterDirectoryURL(reciter: reciter)
            .appendingPathComponent(String(format: "%03d.words.json", surahNumber), isDirectory: false)
    }

    func localSurahURL(reciter: Reciter, surahNumber: Int) -> URL? {
        let url = localSurahFileURL(reciter: reciter, surahNumber: surahNumber)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func beginDownloadAll(for reciter: Reciter) {
        ensureStateLoaded(for: reciter)
        let reciterID = reciter.id

        // Only full-surah reciters can be downloaded; ayah-by-ayah reciters have no surah link, so fail
        // clearly instead of starting tasks against an invalid URL that would silently error out.
        guard !reciter.surahLink.isEmpty else {
            finishWithError(for: reciterID, message: String(localized: "This reciter doesn't offer full-surah downloads."))
            return
        }

        // Single surahs on their way are no reason to refuse: the run takes them in.
        if runs.contains(reciterID), !(activeTasks[reciterID]?.isEmpty ?? true) {
            return
        }

        // A fresh run retries everything still missing, including surahs that exhausted their retry
        // budget last time.
        failedSurahsByReciterID[reciterID] = nil
        lastFailureMessageByReciterID[reciterID] = nil
        retryAttempts = retryAttempts.filter { !$0.key.hasPrefix("\(reciterID)#") }
        runs.insert(reciterID)
        singles[reciterID] = nil

        var nextState = statesByReciterID[reciterID] ?? blankState(for: reciterID)
        nextState.isDownloading = true
        nextState.errorMessage = nil
        nextState.currentSurahProgress = 0
        nextState.singleSurahs = []
        nextState.progressBySurah = [:]
        statesByReciterID[reciterID] = nextState
        scheduleNextDownload(for: reciter)
    }

    // MARK: One surah at a time

    /// Whether the whole reciter is on its way, rather than surahs picked one by one.
    func isDownloadingAll(_ reciter: Reciter) -> Bool { runs.contains(reciter.id) }

    /// What is to be fetched for a reciter: every surah in a run, else the ones picked.
    private func wantedSurahs(for reciterID: String) -> [Int] {
        runs.contains(reciterID) ? Array(1...114) : (singles[reciterID] ?? []).sorted()
    }

    private func wants(_ surahNumber: Int, for reciterID: String) -> Bool {
        runs.contains(reciterID) || singles[reciterID]?.contains(surahNumber) == true
    }

    /// Downloads one surah and nothing else. Up to `maxConcurrentSurahDownloads` go at once; more wait.
    func beginDownload(surah surahNumber: Int, for reciter: Reciter) {
        ensureStateLoaded(for: reciter)
        let reciterID = reciter.id
        guard !reciter.surahLink.isEmpty, reciter.carriesSurah(surahNumber),
              !wants(surahNumber, for: reciterID), localSurahURL(reciter: reciter, surahNumber: surahNumber) == nil else { return }
        failedSurahsByReciterID[reciterID]?.remove(surahNumber)
        retryAttempts[retryKey(reciterID, surahNumber)] = nil
        singles[reciterID, default: []].insert(surahNumber)
        var state = statesByReciterID[reciterID] ?? blankState(for: reciterID)
        state.isDownloading = true
        state.errorMessage = nil
        statesByReciterID[reciterID] = state
        publishSingles(for: reciterID)
        scheduleNextDownload(for: reciter)
    }

    /// Stops one picked surah; the others go on.
    func cancelDownload(surah surahNumber: Int, for reciter: Reciter) {
        let reciterID = reciter.id
        guard singles[reciterID]?.contains(surahNumber) == true else { return }
        forgetSingle(surahNumber, for: reciterID)
        guard singles[reciterID] != nil else {
            cancelDownload(for: reciter)
            return
        }
        activeTasks[reciterID]?.removeValue(forKey: surahNumber)?.cancel()
        reservedSurahs[reciterID]?.remove(surahNumber)
        failedSurahsByReciterID[reciterID]?.remove(surahNumber)
        retryAttempts[retryKey(reciterID, surahNumber)] = nil
        resumeDataByKey[retryKey(reciterID, surahNumber)] = nil
        publishSingles(for: reciterID)
        // Its place goes to the next one waiting.
        scheduleNextDownload(for: reciter)
    }

    /// Removes one downloaded surah and its ayah timings, and gives its room back.
    func deleteDownload(surah surahNumber: Int, for reciter: Reciter) {
        DispatchQueue.main.async {
            AyahTimingStore.shared.forgetTimings(reciter: reciter, surahNumber: surahNumber)
        }
        var failure: String?
        do {
            let file = localSurahFileURL(reciter: reciter, surahNumber: surahNumber)
            if fileManager.fileExists(atPath: file.path) { try fileManager.removeItem(at: file) }
            try pruneUnusedSharedAudioFiles()
        } catch {
            failure = error.localizedDescription
        }
        let left = downloadedStats(for: reciter)
        var state = statesByReciterID[reciter.id] ?? blankState(for: reciter.id)
        state.completedSurahs = left.count
        state.totalBytes = left.bytes
        state.errorMessage = failure
        statesByReciterID[reciter.id] = state
    }

    /// The surahs on this device and the size of each, from one listing of the reciter's folder.
    func downloadedSurahs(for reciter: Reciter) -> [Int: Int64] {
        let files = (try? fileManager.contentsOfDirectory(at: reciterDirectoryURL(reciter: reciter),
                                                          includingPropertiesForKeys: [.fileSizeKey],
                                                          options: [.skipsHiddenFiles])) ?? []
        var sizes: [Int: Int64] = [:]
        for file in files where file.pathExtension.lowercased() == "mp3" {
            guard let number = Int(file.deletingPathExtension().lastPathComponent), (1...114).contains(number) else { continue }
            sizes[number] = Int64((try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        }
        return sizes
    }

    private func forgetSingle(_ surahNumber: Int, for reciterID: String) {
        guard var left = singles[reciterID], left.remove(surahNumber) != nil else { return }
        singles[reciterID] = left.isEmpty ? nil : left
    }

    private func publishSingles(for reciterID: String) {
        guard var state = statesByReciterID[reciterID] else { return }
        let picked = singles[reciterID] ?? []
        state.singleSurahs = picked.sorted()
        state.progressBySurah = state.progressBySurah.filter { picked.contains($0.key) }
        if state != statesByReciterID[reciterID] { statesByReciterID[reciterID] = state }
    }

    func cancelDownload(for reciter: Reciter) {
        let reciterID = reciter.id
        activeTasks[reciterID]?.values.forEach { $0.cancel() }
        activeTasks[reciterID] = nil
        reservedSurahs[reciterID] = nil
        runs.remove(reciterID)
        singles[reciterID] = nil

        // Drop this run's retry bookkeeping; any backoff timer still pending checks `isDownloading`
        // before re-enqueueing and finds it false.
        forgetResumeData(for: reciterID)
        failedSurahsByReciterID[reciterID] = nil
        lastFailureMessageByReciterID[reciterID] = nil
        retryAttempts = retryAttempts.filter { !$0.key.hasPrefix("\(reciterID)#") }

        guard var state = statesByReciterID[reciterID] else { return }
        state.isDownloading = false
        state.currentSurahNumber = nil
        state.currentSurahProgress = 0
        state.singleSurahs = []
        state.progressBySurah = [:]
        statesByReciterID[reciterID] = state
    }

    func deleteDownloads(for reciter: Reciter) {
        cancelDownload(for: reciter)
        // The timing tables live in the reciter directory removed below; drop their memory cache with them
        // so a later re-download re-reads (and re-validates) from disk instead of trusting stale entries.
        DispatchQueue.main.async {
            AyahTimingStore.shared.forgetTimings(reciterID: reciter.id)
        }
        var failure: String?
        do {
            let dir = reciterDirectoryURL(reciter: reciter)
            if fileManager.fileExists(atPath: dir.path) {
                try fileManager.removeItem(at: dir)
            }
            try pruneUnusedSharedAudioFiles()
        } catch {
            failure = error.localizedDescription
        }

        // What is on the disk now: nothing, unless the removal failed, and then what is left and why. (Until
        // 2026-12-23 a blank state was written over the error, and the reciter looked removed.)
        // Fresh state must keep the CARRIED denominator - `DownloadState()` defaults to 114, which
        // resurrected the forever-96% bar on a partial-mushaf reciter's delete-then-redownload.
        let left = downloadedStats(for: reciter)
        statesByReciterID[reciter.id] = DownloadState(completedSurahs: left.count, totalSurahs: reciter.carriedSurahCount,
                                                      totalBytes: left.bytes, errorMessage: failure)
    }

    func deleteAllDownloads() {
        for tasks in activeTasks.values {
            tasks.values.forEach { $0.cancel() }
        }
        activeTasks.removeAll()
        reservedSurahs.removeAll()
        runs.removeAll()
        singles.removeAll()
        resumeDataByKey.removeAll()

        do {
            let root = baseDirectoryURL()
            if fileManager.fileExists(atPath: root.path) {
                try fileManager.removeItem(at: root)
            }
        } catch {
            logger.warning("Failed to delete all reciter downloads: \(error.localizedDescription)")
        }

        statesByReciterID.removeAll()
    }

    /// Reconciles published state with what is actually on disk. This USED to delete any reciter folder
    /// holding fewer than the reciter's full surah package - which defeated resume: a cancelled,
    /// interrupted, or partially-failed "Download all" lost every finished surah the moment the reciter
    /// list reappeared, forcing a from-scratch redownload. Each surah file is only ever installed whole
    /// (the finished background task's temp file is moved into place atomically), so a partial set is
    /// valid, playable, and resumable - keep it and just refresh the counts.
    func purgeIncompleteReciterDownloads() {
        // One publish for the whole list, and none when the disk agrees with what is shown: `refreshState`
        // queued a write of the published table per reciter, about 94 on every opening of the list (2026-12-26).
        var updated = statesByReciterID
        for reciter in reciters {
            guard var state = updated[reciter.id], !state.isDownloading else { continue }
            let (count, bytes) = downloadedStats(for: reciter)
            state.completedSurahs = count
            state.totalBytes = bytes
            updated[reciter.id] = state
        }
        if updated != statesByReciterID { statesByReciterID = updated }
    }

    func storageText(for reciter: Reciter) -> String {
        let state = stateSnapshot(for: reciter)
        return storageText(bytes: state.totalBytes)
    }

    func storageText(bytes: Int64) -> String {
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    func backgroundSessionCompletionHandler(_ completionHandler: @escaping () -> Void) {
        DispatchQueue.main.async {
            self.backgroundCompletionHandler = completionHandler
            self.completeBackgroundEventsIfPossible()
        }
    }

    private func finishSuccess(for reciter: Reciter) {
        runs.remove(reciter.id)
        singles[reciter.id] = nil
        refreshState(for: reciter)
        DispatchQueue.main.async {
            // Asked for between the last file and this line: that download is not over.
            guard self.wantedSurahs(for: reciter.id).isEmpty else { return }
            self.activeTasks[reciter.id] = nil
            var state = self.statesByReciterID[reciter.id] ?? self.blankState(for: reciter.id)
            state.isDownloading = false
            state.currentSurahNumber = nil
            state.currentSurahProgress = 0
            state.singleSurahs = []
            state.progressBySurah = [:]
            state.errorMessage = nil
            self.statesByReciterID[reciter.id] = state
            self.completeBackgroundEventsIfPossible()
        }
    }

    private func finishWithError(for reciterID: String, message: String) {
        DispatchQueue.main.async {
            // The run is over: nothing still in flight for this reciter may keep going and refill.
            self.activeTasks[reciterID]?.values.forEach { $0.cancel() }
            self.activeTasks[reciterID] = nil
            self.reservedSurahs[reciterID] = nil
            self.runs.remove(reciterID)
            self.singles[reciterID] = nil
            self.forgetResumeData(for: reciterID)
            var state = self.statesByReciterID[reciterID] ?? self.blankState(for: reciterID)
            state.isDownloading = false
            state.currentSurahNumber = nil
            state.currentSurahProgress = 0
            state.singleSurahs = []
            state.progressBySurah = [:]
            state.errorMessage = message
            self.statesByReciterID[reciterID] = state
            self.completeBackgroundEventsIfPossible()
            #if os(iOS)
            // A download that failed: no review prompt on its heels (AppReview.swift).
            AppReviewManager.shared.noteSetback(.major)
            #endif
        }
    }

    private func finishCancellation(for reciterID: String) {
        DispatchQueue.main.async {
            self.activeTasks[reciterID] = nil
            self.runs.remove(reciterID)
            self.singles[reciterID] = nil
            var state = self.statesByReciterID[reciterID] ?? self.blankState(for: reciterID)
            state.isDownloading = false
            state.currentSurahNumber = nil
            state.currentSurahProgress = 0
            state.singleSurahs = []
            state.progressBySurah = [:]
            self.statesByReciterID[reciterID] = state
            self.completeBackgroundEventsIfPossible()
        }
    }

    private func refreshState(for reciter: Reciter) {
        let (count, bytes) = downloadedStats(for: reciter)
        DispatchQueue.main.async {
            var state = self.statesByReciterID[reciter.id] ?? self.blankState(for: reciter.id)
            state.completedSurahs = count
            state.totalBytes = bytes
            self.statesByReciterID[reciter.id] = state
        }
    }

    private func restoreOngoingDownloads() {
        session.getAllTasks { tasks in
            for task in tasks {
                guard let downloadTask = task as? URLSessionDownloadTask,
                      let (reciter, surahNumber) = self.taskContext(for: downloadTask) else {
                    task.cancel()
                    continue
                }

                DispatchQueue.main.async {
                    self.activeTasks[reciter.id, default: [:]][surahNumber] = downloadTask

                    let existing = self.statesByReciterID[reciter.id] ?? self.stateSnapshot(for: reciter)
                    var nextState = existing
                    nextState.isDownloading = true
                    nextState.currentSurahNumber = surahNumber
                    nextState.currentSurahProgress = 0
                    nextState.errorMessage = nil
                    self.statesByReciterID[reciter.id] = nextState
                }
            }
            // After the tasks above are known, so nothing already on its way is asked for twice.
            DispatchQueue.main.async { self.resumeRuns() }
        }
    }

    /// Carries on every Download All, and every surah picked on its own, that this device began and has not
    /// finished: the next surahs take the places of the ones that landed while the app was away. Main thread only.
    private func resumeRuns() {
        for reciterID in runs.union(singles.keys) {
            guard let reciter = reciters.first(where: { $0.id == reciterID }), !reciter.surahLink.isEmpty else {
                runs.remove(reciterID)
                singles[reciterID] = nil
                continue
            }
            ensureStateLoaded(for: reciter)
            // The picked surahs that landed while the app was away are done with.
            for surahNumber in singles[reciterID] ?? [] where localSurahURL(reciter: reciter, surahNumber: surahNumber) != nil {
                forgetSingle(surahNumber, for: reciterID)
            }
            var state = statesByReciterID[reciterID] ?? stateSnapshot(for: reciter)
            state.isDownloading = true
            state.errorMessage = nil
            statesByReciterID[reciterID] = state
            publishSingles(for: reciterID)
            refreshState(for: reciter)
            scheduleNextDownload(for: reciter)
        }
    }

    private func scheduleNextDownload(for reciter: Reciter) {
        do {
            try ensureReciterDirectoryExists(reciter: reciter)
        } catch {
            finishWithError(for: reciter.id, message: error.localizedDescription)
            return
        }

        // Top the window up: every missing surah not already in flight (or being created) gets a task
        // until `maxConcurrentSurahDownloads` are running. Called at the start of a run and after each
        // task completes - so once the window is full, completions simply refill it.
        let failedThisRun = failedSurahsByReciterID[reciter.id] ?? []
        let inFlight = Set((activeTasks[reciter.id] ?? [:]).keys).union(reservedSurahs[reciter.id] ?? [])
        var running = inFlight.count
        for surahNumber in wantedSurahs(for: reciter.id) where running < maxConcurrentSurahDownloads {
            // A partial mushaf's absent surahs aren't errors to retry - the file does not exist upstream.
            guard reciter.carriesSurah(surahNumber) else { continue }

            // Exhausted its retry budget this run: move past it so one bad file can't wedge the queue.
            // The final error summary (below) tells the user what is still missing.
            if failedThisRun.contains(surahNumber) { continue }
            if inFlight.contains(surahNumber) { continue }

            let targetURL = localSurahFileURL(reciter: reciter, surahNumber: surahNumber)
            if fileManager.fileExists(atPath: targetURL.path) {
                continue
            }

            reservedSurahs[reciter.id, default: []].insert(surahNumber)
            enqueueSurahDownload(reciter: reciter, surahNumber: surahNumber)
            running += 1
        }
        // Something is still transferring (or was just enqueued): the run is not over.
        if running > 0 { return }

        if failedThisRun.isEmpty {
            finishSuccess(for: reciter)
        } else {
            failedSurahsByReciterID[reciter.id] = nil
            refreshState(for: reciter)
            var message = failedThisRun.count == 1
                ? String(localized: "1 surah failed to download after several attempts. Tap Download to retry just the missing surahs.")
                : String(localized: "\(failedThisRun.count) surahs failed to download after several attempts. Tap Download to retry just the missing surahs.")
            if let lastError = lastFailureMessageByReciterID.removeValue(forKey: reciter.id) {
                message += String(localized: " (Last error: \(lastError))")
            }
            finishWithError(for: reciter.id, message: message)
        }
    }

    /// One surah's download. Timing-mapped reciters download the QDC encode instead of mp3quran's: the
    /// ayah timestamps were cut against QDC's files, and mp3quran's run seconds longer (different edits),
    /// so timings can only ever validate against the file they describe. One API call hands back BOTH the
    /// audio URL and the timing table; if it fails, the mp3quran path below downloads exactly as it always
    /// has (and the timing table simply never validates - nothing new breaks).
    private func enqueueSurahDownload(reciter: Reciter, surahNumber: Int) {
        if reciter.qdcReciterID != nil {
            Task { @MainActor in
                let qdc = await AyahTimingStore.shared.fetchDownloadSource(reciter: reciter, surahNumber: surahNumber)
                // The mp3quran encode is coming instead. A table an earlier attempt saved as validated
                // against the QDC encode does not describe it (the encodes differ by seconds), and it
                // kept `fetchTimingsIfNeeded` from ever checking: offline ayahs cut the wrong slices
                // until the reciter was deleted (2026-10-04). Gone, it is fetched and validated anew.
                if qdc == nil { AyahTimingStore.shared.forgetTimings(reciter: reciter, surahNumber: surahNumber) }
                self.startSurahDownloadTask(reciter: reciter, surahNumber: surahNumber, overrideURL: qdc)
            }
        } else {
            startSurahDownloadTask(reciter: reciter, surahNumber: surahNumber, overrideURL: nil)
        }
    }

    // MARK: Per-surah retry bookkeeping (main thread only)

    /// Failed attempts per surah in the CURRENT run, keyed by `retryKey`.
    private var retryAttempts: [String: Int] = [:]
    /// Surahs that exhausted their retry budget this run; the queue moves past them and the run ends
    /// with an error summary instead of stopping on the first bad file.
    private var failedSurahsByReciterID: [String: Set<Int>] = [:]
    /// The most recent failure's message per reciter, surfaced in the end-of-run summary.
    private var lastFailureMessageByReciterID: [String: String] = [:]
    private let maxAttemptsPerSurah = 3

    /// What iOS kept of a surah whose transfer broke off (the connection dropped, the cap ran out), by
    /// `retryKey`: the next try for that surah carries on from it instead of fetching the file again
    /// from its first byte (2026-12-25). Used once, and dropped when the surah lands or its run ends.
    private var resumeDataByKey: [String: Data] = [:]

    /// "#" never appears in a reciter ID (name|qiraah|surahLink), so the key parses unambiguously.
    private func retryKey(_ reciterID: String, _ surahNumber: Int) -> String { "\(reciterID)#\(surahNumber)" }

    private func forgetResumeData(for reciterID: String) {
        resumeDataByKey = resumeDataByKey.filter { !$0.key.hasPrefix("\(reciterID)#") }
    }

    /// An error that says the device is out of room, or that the file cannot be written at all: every
    /// other surah of the run would end the same way.
    private static func saysNothingCanBeWritten(_ error: NSError) -> Bool {
        var next: NSError? = error
        var depth = 0
        while let current = next, depth < 4 {
            if current.domain == NSCocoaErrorDomain, current.code == NSFileWriteOutOfSpaceError { return true }
            if current.domain == NSPOSIXErrorDomain, current.code == Int(ENOSPC) { return true }
            if current.domain == NSURLErrorDomain,
               current.code == NSURLErrorCannotWriteToFile || current.code == NSURLErrorCannotCreateFile { return true }
            next = current.userInfo[NSUnderlyingErrorKey] as? NSError
            depth += 1
        }
        return false
    }

    /// One surah's task failed: retry it with backoff (up to `maxAttemptsPerSurah` total tries), then
    /// give up on JUST that surah and let the queue continue. Main thread only.
    /// `isFinal`: another try would end the same way, so none is made.
    private func handleSurahFailure(reciter: Reciter, surahNumber: Int, message: String, isFinal: Bool = false) {
        // Nobody is waiting for this one any more: it is not a failure, and the rest carries on.
        guard wants(surahNumber, for: reciter.id) else {
            scheduleNextDownload(for: reciter)
            return
        }
        lastFailureMessageByReciterID[reciter.id] = message

        let key = retryKey(reciter.id, surahNumber)
        let attempts = (retryAttempts[key] ?? 0) + 1
        retryAttempts[key] = attempts

        guard attempts < maxAttemptsPerSurah, !isFinal else {
            retryAttempts[key] = nil
            resumeDataByKey[key] = nil
            failedSurahsByReciterID[reciter.id, default: []].insert(surahNumber)
            scheduleNextDownload(for: reciter)
            return
        }

        let backoff = pow(2.0, Double(attempts)) // 2s after the first failure, 4s after the second
        DispatchQueue.main.asyncAfter(deadline: .now() + backoff) { [weak self] in
            guard let self else { return }
            // The run may have been cancelled (or replaced) while the backoff timer waited, or the
            // surah re-enqueued by a refill pass in the meantime.
            guard self.statesByReciterID[reciter.id]?.isDownloading == true,
                  self.wants(surahNumber, for: reciter.id),
                  self.activeTasks[reciter.id]?[surahNumber] == nil,
                  !(self.reservedSurahs[reciter.id]?.contains(surahNumber) ?? false) else { return }
            self.reservedSurahs[reciter.id, default: []].insert(surahNumber)
            self.enqueueSurahDownload(reciter: reciter, surahNumber: surahNumber)
        }
    }

    /// Enqueue one surah's background download - from `overrideURL` (the QDC encode, for timing-mapped
    /// reciters) or the reciter's mp3quran link.
    private func startSurahDownloadTask(reciter: Reciter, surahNumber: Int, overrideURL: URL?) {
        let remoteURL: URL
        if let overrideURL {
            remoteURL = overrideURL
        } else {
            let remoteString = "\(reciter.surahLink)\(String(format: "%03d", surahNumber)).mp3"
            guard let url = URL(string: remoteString) else {
                DispatchQueue.main.async { self.reservedSurahs[reciter.id]?.remove(surahNumber) }
                finishWithError(for: reciter.id, message: String(localized: "Invalid reciter link."))
                return
            }
            remoteURL = url
        }

        // From where an earlier try broke off, when iOS kept that (`resumeDataByKey`, main thread only).
        let resumeData = Thread.isMainThread ? resumeDataByKey.removeValue(forKey: retryKey(reciter.id, surahNumber)) : nil
        // Request (not bare URL) so islamweb-hosted feeds get their required Referer header.
        let task = resumeData.map { session.downloadTask(withResumeData: $0) }
            ?? session.downloadTask(with: ReciterAudioHosting.request(for: remoteURL))
        task.taskDescription = taskDescription(for: reciter, surahNumber: surahNumber)

        DispatchQueue.main.async {
            self.reservedSurahs[reciter.id]?.remove(surahNumber)
            // Cancelled while the URL was being resolved: do not start a task the run no longer wants.
            guard self.statesByReciterID[reciter.id]?.isDownloading == true, self.wants(surahNumber, for: reciter.id) else {
                task.cancel()
                return
            }
            self.activeTasks[reciter.id, default: [:]][surahNumber] = task
            var state = self.statesByReciterID[reciter.id] ?? self.stateSnapshot(for: reciter)
            state.isDownloading = true
            // The lowest surah in flight is "the current one" - the bar reads as one steady queue.
            let lowest = self.activeTasks[reciter.id]?.keys.min() ?? surahNumber
            if state.currentSurahNumber != lowest {
                state.currentSurahNumber = lowest
                state.currentSurahProgress = 0
            }
            state.errorMessage = nil
            self.statesByReciterID[reciter.id] = state
            task.resume()
        }
    }

    private func taskDescription(for reciter: Reciter, surahNumber: Int) -> String {
        "\(reciter.id)|\(surahNumber)"
    }

    /// Resolves a task to its reciter/surah purely from the task's immutable `taskDescription`.
    /// Intentionally avoids any shared mutable cache so it is safe to call from the background
    /// URLSession delegate queue without racing the main-thread dictionary writers.
    private func taskContext(for task: URLSessionTask) -> (reciter: Reciter, surahNumber: Int)? {
        // `Reciter.id` ITSELF contains "|" separators (it is "name|qiraah|surahLink"), so the surah
        // number is everything after the LAST "|". Splitting at the FIRST one - the old parsing -
        // could never resolve a single task, which silently disabled every delegate callback: no
        // progress, no file install, no next-surah scheduling. The visible symptom was every surah
        // download frozen at "Downloading surah 1 of 114 (0%)" forever.
        guard let description = task.taskDescription,
              let separator = description.lastIndex(of: "|") else { return nil }
        let reciterID = String(description[..<separator])
        guard let surahNumber = Int(description[description.index(after: separator)...]),
              let reciter = reciters.first(where: { $0.id == reciterID }) else {
            return nil
        }
        return (reciter, surahNumber)
    }

    private func completeBackgroundEventsIfPossible() {
        guard backgroundCompletionHandler != nil else { return }
        session.getAllTasks { tasks in
            guard tasks.isEmpty else { return }
            DispatchQueue.main.async {
                // Taken here, on main, not captured above: two calls in a row (a cancel and the run's last
                // surah) each held the same handler and both called it, and iOS ends an app that calls a
                // background handler twice (2026-12-25).
                guard let handler = self.backgroundCompletionHandler else { return }
                self.backgroundCompletionHandler = nil
                handler()
            }
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let context = taskContext(for: downloadTask) else { return }
        let progress: Double
        if totalBytesExpectedToWrite > 0 {
            progress = min(max(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 0), 1)
        } else {
            progress = 0
        }

        DispatchQueue.main.async {
            if self.singles[context.reciter.id]?.contains(context.surahNumber) == true {
                self.noteSingleProgress(progress, surahNumber: context.surahNumber, reciter: context.reciter)
                return
            }
            // Only the lowest in-flight surah drives the bar; the others report silently.
            guard context.surahNumber == (self.activeTasks[context.reciter.id]?.keys.min() ?? context.surahNumber) else { return }
            var state = self.statesByReciterID[context.reciter.id] ?? self.stateSnapshot(for: context.reciter)
            // At most one publish per 1% and a quarter second: this runs for every network chunk, and
            // each publish re-ran the reciter list over every reciter (Quality Guide F6). A new surah,
            // a cleared error, a finished file or a state that was not downloading always publishes.
            let now = ProcessInfo.processInfo.systemUptime
            let sameRun = state.isDownloading && state.errorMessage == nil
                && state.currentSurahNumber == context.surahNumber && progress < 1
            if sameRun {
                let last = self.lastProgressPublish[context.reciter.id] ?? 0
                guard abs(progress - state.currentSurahProgress) >= 0.01, now - last >= 0.25 else { return }
            }
            self.lastProgressPublish[context.reciter.id] = now
            state.isDownloading = true
            state.currentSurahNumber = context.surahNumber
            state.currentSurahProgress = progress
            state.errorMessage = nil
            self.statesByReciterID[context.reciter.id] = state
        }
    }

    /// A picked surah's own progress, published as sparingly as the run's bar is.
    private func noteSingleProgress(_ progress: Double, surahNumber: Int, reciter: Reciter) {
        guard var state = statesByReciterID[reciter.id] else { return }
        let key = retryKey(reciter.id, surahNumber), now = ProcessInfo.processInfo.systemUptime
        if let shown = state.progressBySurah[surahNumber], progress < 1 {
            guard abs(progress - shown) >= 0.01, now - (lastProgressPublish[key] ?? 0) >= 0.25 else { return }
        }
        lastProgressPublish[key] = now
        state.isDownloading = true
        state.progressBySurah[surahNumber] = progress
        statesByReciterID[reciter.id] = state
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let context = taskContext(for: downloadTask) else { return }

        // A non-2xx response is a FAILED download, whatever the transport says: a 404 error page used
        // to be installed as "NNN.mp3", counted as downloaded, and then played as a corrupt local file.
        if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let message = http.statusCode == 404
                ? String(localized: "The server has no audio file for surah \(context.surahNumber) from this reciter.")
                : String(localized: "The server refused surah \(context.surahNumber) (HTTP \(http.statusCode)).")
            // That surah's failure, not the run's: it used to cancel every other transfer and end the
            // download, and a file the server does not have ended it again on every try (2026-12-25).
            refusedTasks[downloadTask.taskIdentifier] = (message, http.statusCode == 404 || http.statusCode == 410)
            return
        }
        // A page answered in place of the audio, with a status that says all is well (a hotel or airport
        // sign-in page, a host's landing page): it was kept as the surah and played as a broken file
        // until the reciter was deleted. The streaming cache already refuses these (2026-12-25).
        if !PlaybackAudioCache.isAudio(downloadTask.response) {
            refusedTasks[downloadTask.taskIdentifier] = (
                String(localized: "The server has no audio file for surah \(context.surahNumber) from this reciter."), false)
            return
        }

        do {
            let targetURL = localSurahFileURL(reciter: context.reciter, surahNumber: context.surahNumber)
            try installDownloadedFile(from: location, to: targetURL, reciter: context.reciter)

            // The surah is on disk: fetch its ayah-timing table too (mapped reciters only; see
            // `AyahTimingStore`), so offline ayah ranges work from the moment the download finishes.
            let reciter = context.reciter
            let surahNumber = context.surahNumber
            DispatchQueue.main.async {
                AyahTimingStore.shared.fetchTimingsIfNeeded(reciter: reciter, surahNumber: surahNumber)
            }
        } catch {
            // Remember the failed INSTALL (disk full, move failure): the task itself "succeeded", so
            // `didCompleteWithError` arrives with error == nil and would otherwise overwrite this
            // error and schedule the SAME surah again - a silent re-download loop on a full disk.
            // Delegate callbacks share one serial queue, so the plain Set is safe here.
            installFailedReciterIDs.insert(context.reciter.id)
            finishWithError(for: context.reciter.id, message: error.localizedDescription)
        }
    }

    /// Reciters whose last finished task failed to INSTALL its file. Touched only on the session's
    /// serial delegate queue.
    private var installFailedReciterIDs: Set<String> = []

    /// Tasks the server answered with an error page, by task: what to say, and whether asking again is
    /// pointless (the file is not there). Touched only on the session's serial delegate queue.
    private var refusedTasks: [Int: (message: String, isFinal: Bool)] = [:]

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let context = taskContext(for: task) else { return }
        // Read on the delegate queue BEFORE hopping to main: didFinishDownloadingTo runs on the same
        // serial queue and has already recorded any install failure for this task.
        let installFailed = error == nil && installFailedReciterIDs.remove(context.reciter.id) != nil
        let refusal = refusedTasks.removeValue(forKey: task.taskIdentifier)

        DispatchQueue.main.async {
            // Only this very task leaves the table. Cancel and then Download right away: the cancelled
            // task reports here AFTER the new run has put its own task in for the same surah, and it used
            // to take that one out (a second download of the surah followed) and, finding the table empty,
            // end the new run on screen while it went on underneath (2026-12-25).
            let registered = self.activeTasks[context.reciter.id]?[context.surahNumber]
            let isFromAnOlderRun = registered.map { $0.taskIdentifier != task.taskIdentifier } ?? false
            if !isFromAnOlderRun { self.activeTasks[context.reciter.id]?[context.surahNumber] = nil }

            if let nsError = error as NSError? {
                // An older run's task that failed or was cancelled: the new run owns this surah now.
                if isFromAnOlderRun { return }
                // A picked surah somebody stopped is off the list before its task is cancelled, so one
                // that is still on it was cancelled by iOS, whether or not it says why.
                let isPicked = self.singles[context.reciter.id]?.contains(context.surahNumber) == true
                if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled,
                   isPicked || (nsError.userInfo[NSURLErrorBackgroundTaskCancelledReasonKey] != nil
                                && self.runs.contains(context.reciter.id)) {
                    // Cancelled by iOS, not by the reader: the app was swiped away, or the system was
                    // short of room. A Download All nobody cancelled is still wanted. It used to end
                    // here like a cancel, so a run under way when the app was closed by hand never came
                    // back (2026-12-25). With the run already going again this is one failed try of that
                    // surah (three tries, so iOS cancelling over and over cannot loop); before that,
                    // `resumeRuns` picks the surah up with the rest.
                    if self.statesByReciterID[context.reciter.id]?.isDownloading == true {
                        self.handleSurahFailure(reciter: context.reciter, surahNumber: context.surahNumber,
                                                message: nsError.localizedDescription)
                    }
                    return
                }
                if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
                    // One cancelled task of several: the others report their own cancellation. A surah
                    // still reserved is a new run looking up its first file: that run is not over.
                    // Nor are picked surahs that wait for another try, when it was one of them that stopped.
                    if self.activeTasks[context.reciter.id]?.isEmpty ?? true,
                       self.reservedSurahs[context.reciter.id]?.isEmpty ?? true,
                       self.singles[context.reciter.id] == nil {
                        self.finishCancellation(for: context.reciter.id)
                    }
                } else if Self.saysNothingCanBeWritten(nsError) {
                    // Out of room: the run ends here and says so. As one surah's failure it was tried
                    // three times, and then so was every other surah of the run, each fetched and thrown
                    // away, before a summary that named a count and not the cause (2026-12-25).
                    self.finishWithError(for: context.reciter.id, message: nsError.localizedDescription)
                } else {
                    // What iOS kept of the broken transfer: the next try carries on from it.
                    if let kept = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
                        self.resumeDataByKey[self.retryKey(context.reciter.id, context.surahNumber)] = kept
                    }
                    // Transient failures (offline, timeout, server hiccup) retry with backoff; a surah
                    // that keeps failing is skipped so the rest of the queue still completes.
                    self.handleSurahFailure(
                        reciter: context.reciter,
                        surahNumber: context.surahNumber,
                        message: nsError.localizedDescription
                    )
                }
                return
            }

            // A failed install already surfaced its error; scheduling the next download would pick the
            // still-missing surah again, forever. Stop the chain - the user retries explicitly.
            if installFailed { return }
            // The run ended (an error summary, a cancel) while this task was finishing: do not refill. A
            // run begun before iOS ended the app is picked up again instead (`resumeRuns`).
            guard self.statesByReciterID[context.reciter.id]?.isDownloading == true else {
                if self.wants(context.surahNumber, for: context.reciter.id) { self.restoreOngoingDownloads() }
                return
            }
            if let refusal {
                self.handleSurahFailure(reciter: context.reciter, surahNumber: context.surahNumber,
                                        message: refusal.message, isFinal: refusal.isFinal)
                return
            }

            self.retryAttempts[self.retryKey(context.reciter.id, context.surahNumber)] = nil
            self.resumeDataByKey[self.retryKey(context.reciter.id, context.surahNumber)] = nil
            self.forgetSingle(context.surahNumber, for: context.reciter.id)
            self.publishSingles(for: context.reciter.id)
            self.refreshState(for: context.reciter)
            self.scheduleNextDownload(for: context.reciter)
        }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        DispatchQueue.main.async {
            guard let handler = self.backgroundCompletionHandler else { return }
            self.backgroundCompletionHandler = nil
            // The app may be suspended as this returns: a run gets a moment to line up its next surahs.
            DispatchQueue.main.asyncAfter(deadline: .now() + (self.runs.isEmpty && self.singles.isEmpty ? 0 : 6)) { handler() }
        }
    }

    private func downloadedStats(for reciter: Reciter) -> (count: Int, bytes: Int64) {
        let dir = reciterDirectoryURL(reciter: reciter)
        guard let urls = try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles]) else {
            return (0, 0)
        }

        var count = 0
        var totalBytes: Int64 = 0

        // Counted from the one listing above: 114 `fileExists` calls per reciter, for every reciter
        // in the list as it opened, was the cost (Quality Guide F6). Same names `localSurahFileURL` builds.
        let names = Set(urls.map(\.lastPathComponent))
        for surahNumber in 1...114 where names.contains(String(format: "%03d.mp3", surahNumber)) {
            count += 1
        }

        for url in urls where url.pathExtension.lowercased() == "mp3" {
            if let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
               let size = values.fileSize {
                totalBytes += Int64(size)
            }
        }

        return (count, totalBytes)
    }

    private func ensureReciterDirectoryExists(reciter: Reciter) throws {
        let dir = reciterDirectoryURL(reciter: reciter)
        if !fileManager.fileExists(atPath: dir.path) {
            try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    func installDownloadedFile(from temporaryURL: URL, to targetURL: URL, reciter: Reciter) throws {
        try ensureReciterDirectoryExists(reciter: reciter)
        try ensureSharedAudioDirectoryExists()

        if fileManager.fileExists(atPath: targetURL.path) {
            try fileManager.removeItem(at: targetURL)
        }

        let sharedURL = try canonicalSharedFileURL(forDownloadedFileAt: temporaryURL)
        // Between the move and the link the shared copy belongs to no reciter, and a prune would take it.
        sharedAudioLock.lock()
        defer { sharedAudioLock.unlock() }
        if fileManager.fileExists(atPath: sharedURL.path) {
            try? fileManager.removeItem(at: temporaryURL)
        } else {
            try fileManager.moveItem(at: temporaryURL, to: sharedURL)
        }

        do {
            try fileManager.linkItem(at: sharedURL, to: targetURL)
        } catch {
            try fileManager.copyItem(at: sharedURL, to: targetURL)
        }
    }

    private func deduplicateExistingDownloadsIfNeeded() {
        let defaults = UserDefaults.standard
        let currentVersion = 1
        guard defaults.integer(forKey: "ReciterDownloadManagerDedupeVersion") < currentVersion else { return }
        try? ensureSharedAudioDirectoryExists()

        let root = baseDirectoryURL()
        guard let reciterDirectories = try? fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        for directory in reciterDirectories where directory.lastPathComponent != "SharedAudio" {
            guard let files = try? fileManager.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }

            for fileURL in files where fileURL.pathExtension.lowercased() == "mp3" {
                do {
                    let sharedURL = try canonicalSharedFileURL(forDownloadedFileAt: fileURL)
                    if fileURL.standardizedFileURL == sharedURL.standardizedFileURL {
                        continue
                    }

                    if !fileManager.fileExists(atPath: sharedURL.path) {
                        try fileManager.moveItem(at: fileURL, to: sharedURL)
                    } else {
                        try fileManager.removeItem(at: fileURL)
                    }

                    do {
                        try fileManager.linkItem(at: sharedURL, to: fileURL)
                    } catch {
                        try fileManager.copyItem(at: sharedURL, to: fileURL)
                    }
                } catch {
                    logger.warning("Failed to deduplicate \(fileURL.lastPathComponent): \(error.localizedDescription)")
                }
            }
        }

        defaults.set(currentVersion, forKey: "ReciterDownloadManagerDedupeVersion")
    }

    private func canonicalSharedFileURL(forDownloadedFileAt fileURL: URL) throws -> URL {
        // Always an mp3, as every surah is: a finished download arrives as a .tmp file, and the shared copy
        // kept that name.
        let hash = try sha256Hash(for: fileURL)
        return sharedAudioDirectoryURL().appendingPathComponent("\(hash).mp3", isDirectory: false)
    }

    private func sha256Hash(for fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 1_048_576) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }

        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func configureBaseDirectory() {
        var root = baseDirectoryURL()
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? root.setResourceValues(values)
    }

    private func ensureSharedAudioDirectoryExists() throws {
        let dir = sharedAudioDirectoryURL()
        if !fileManager.fileExists(atPath: dir.path) {
            try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    private let sharedAudioLock = NSLock()

    /// Deletes the shared copies no reciter's folder links to. Whatever they are called: it once looked at .mp3
    /// files only, the copies were named .tmp, and so removing a reciter never gave back any room.
    private func pruneUnusedSharedAudioFiles() throws {
        let sharedDir = sharedAudioDirectoryURL()
        guard fileManager.fileExists(atPath: sharedDir.path) else { return }
        sharedAudioLock.lock()
        defer { sharedAudioLock.unlock() }

        let sharedFiles = try fileManager.contentsOfDirectory(
            at: sharedDir,
            includingPropertiesForKeys: [.linkCountKey],
            options: [.skipsHiddenFiles]
        )

        for fileURL in sharedFiles {
            let values = try? fileURL.resourceValues(forKeys: [.linkCountKey])
            let linkCount = values?.linkCount ?? 1
            if linkCount <= 1 {
                try? fileManager.removeItem(at: fileURL)
            }
        }
    }

    private func sharedAudioDirectoryURL() -> URL {
        baseDirectoryURL().appendingPathComponent("SharedAudio", isDirectory: true)
    }

    private func reciterDirectoryURL(reciter: Reciter) -> URL {
        let root = baseDirectoryURL()
        return root.appendingPathComponent(safeDirectoryName(for: reciter), isDirectory: true)
    }

    private func localSurahFileURL(reciter: Reciter, surahNumber: Int) -> URL {
        let filename = String(format: "%03d.mp3", surahNumber)
        return reciterDirectoryURL(reciter: reciter).appendingPathComponent(filename, isDirectory: false)
    }

    private func baseDirectoryURL() -> URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let root = appSupport.appendingPathComponent("ReciterDownloads", isDirectory: true)
        if !fileManager.fileExists(atPath: root.path) {
            try? fileManager.createDirectory(at: root, withIntermediateDirectories: true)
            // Kept out of the backup wherever the folder is made. It was marked once, at launch, so after
            // Delete All Downloads the folder made for the next download was backed up to iCloud, gigabytes
            // of recitations that can be fetched again (2026-12-25).
            var made = root
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? made.setResourceValues(values)
        }
        return root
    }

    private static let safeDirectoryNameAllowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
    private func safeDirectoryName(for reciter: Reciter) -> String {
        let allowed = Self.safeDirectoryNameAllowed
        let sanitized = reciter.id.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let joined = String(sanitized)
        return joined.isEmpty ? "reciter" : String(joined.prefix(180))
    }
}

// MARK: - Ayah timings (offline in-surah segment playback)

/// Per-surah ayah timestamps for reciters with a `qdcReciterID`, fetched from the QDC audio API (the service
/// behind quran.com and QUL) and cached next to the reciter's downloaded surah files.
///
/// The timestamps were cut against QDC's own audio encodes, and ours come from mp3quran - usually the same
/// studio recordings, but not guaranteed. So a timing table is only ever USED after validation: the API's
/// total duration must agree with the local file's real duration to within a small tolerance. A table that
/// fails validation is kept (so it isn't refetched) but marked unusable, and playback silently keeps its
/// existing per-ayah streaming behavior. Segment playback is therefore strictly additive: no local file, no
/// mapping, no fetch yet, or a failed validation all mean "exactly what the app did before".
@MainActor
final class AyahTimingStore {
    static let shared = AyahTimingStore()
    private init() {}

    struct SurahTimings: Codable {
        /// True when the API duration matched the LOCAL file's duration - the only state segments play from.
        let validated: Bool
        /// Milliseconds, keyed by ayah number: [from, to] within the surah file.
        let timings: [Int: [Int]]
    }

    /// Memory cache keyed by "\(reciter.id)|\(surah)"; misses fall through to disk once, then stay resident.
    private var cache: [String: SurahTimings] = [:]
    /// Keys with a fetch in flight, so bursts of makeItem calls don't stack duplicate requests.
    private var inFlight: Set<String> = []
    /// When each table was last asked for (seconds since the device started). A fetch that failed, or came back
    /// with no table, was asked again at every ayah of the surah (2026-12-26).
    private var askedAt: [String: TimeInterval] = [:]

    private func key(_ reciter: Reciter, _ surahNumber: Int) -> String { "\(reciter.id)|\(surahNumber)" }

    private func timingsFileURL(reciter: Reciter, surahNumber: Int) -> URL {
        ReciterDownloadManager.shared.timingsFileURL(reciter: reciter, surahNumber: surahNumber)
    }

    /// The download-time half of the pipeline: one API call returns BOTH the QDC audio URL (the encode the
    /// timestamps describe) and the timing table. The table is persisted as validated - audio and timings
    /// come from the same source, so there is nothing to cross-check - and the audio URL is handed back for
    /// the download manager to enqueue. nil (unmapped reciter, network/API failure) tells the caller to
    /// download from mp3quran exactly as before.
    func fetchDownloadSource(reciter: Reciter, surahNumber: Int) async -> URL? {
        guard let qdcID = reciter.qdcReciterID,
              let url = URL(string: "https://api.qurancdn.com/api/qdc/audio/reciters/\(qdcID)/audio_files?chapter=\(surahNumber)&segments=true"),
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let parsed = Self.parse(data: data, surahNumber: surahNumber),
              let audioURLString = parsed.audioURL,
              let audioURL = URL(string: audioURLString) else { return nil }

        let table = SurahTimings(validated: true, timings: parsed.timings)
        if let encoded = try? JSONEncoder().encode(table) {
            try? encoded.write(to: timingsFileURL(reciter: reciter, surahNumber: surahNumber), options: .atomic)
        }
        cache[key(reciter, surahNumber)] = table
        return audioURL
    }

    /// The validated [fromMs, toMs] window for one ayah, or nil in every case where segment playback
    /// shouldn't happen. Purely local: never blocks, never touches the network.
    func validatedWindow(reciter: Reciter, surahNumber: Int, ayahNumber: Int) -> (fromMs: Int, toMs: Int)? {
        guard reciter.qdcReciterID != nil else { return nil }
        let k = key(reciter, surahNumber)

        var table = cache[k]
        if table == nil {
            let fileURL = timingsFileURL(reciter: reciter, surahNumber: surahNumber)
            guard let data = try? Data(contentsOf: fileURL),
                  let decoded = try? JSONDecoder().decode(SurahTimings.self, from: data) else { return nil }
            cache[k] = decoded
            table = decoded
        }

        guard let table, table.validated,
              let window = table.timings[ayahNumber], window.count == 2 else { return nil }
        return (window[0], window[1])
    }

    /// Drops every cached table for a reciter - called when its downloads are deleted.
    func forgetTimings(reciterID: String) {
        cache = cache.filter { !$0.key.hasPrefix("\(reciterID)|") }
        askedAt = askedAt.filter { !$0.key.hasPrefix("\(reciterID)|") }
        AyahWordTimingStore.shared.forget(reciterID: reciterID)
    }

    /// Drops one surah's table, on disk and in memory: its audio is about to come from another encode.
    func forgetTimings(reciter: Reciter, surahNumber: Int) {
        cache[key(reciter, surahNumber)] = nil
        askedAt[key(reciter, surahNumber)] = nil
        try? FileManager.default.removeItem(at: timingsFileURL(reciter: reciter, surahNumber: surahNumber))
    }

    /// Fetch + validate + persist the timing table for a DOWNLOADED surah. No-op unless the reciter is
    /// mapped, the surah file is on disk, and no table exists yet. Fire-and-forget: callers never wait on it.
    func fetchTimingsIfNeeded(reciter: Reciter, surahNumber: Int) {
        guard let qdcID = reciter.qdcReciterID,
              let localURL = ReciterDownloadManager.shared.localSurahURL(reciter: reciter, surahNumber: surahNumber) else { return }
        let fileURL = timingsFileURL(reciter: reciter, surahNumber: surahNumber)

        let k = key(reciter, surahNumber)
        guard cache[k] == nil, !FileManager.default.fileExists(atPath: fileURL.path), !inFlight.contains(k) else { return }
        // Once in ten minutes, so a connection that comes back is still used.
        let now = ProcessInfo.processInfo.systemUptime
        if let last = askedAt[k], now - last < 600 { return }
        askedAt[k] = now
        inFlight.insert(k)

        guard let url = URL(string: "https://api.qurancdn.com/api/qdc/audio/reciters/\(qdcID)/audio_files?chapter=\(surahNumber)&segments=true") else {
            inFlight.remove(k)
            return
        }

        Task { [weak self] in
            defer { Task { @MainActor in self?.inFlight.remove(k) } }

            guard let (data, response) = try? await URLSession.shared.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let parsed = Self.parse(data: data, surahNumber: surahNumber) else { return }

            // The local file's REAL duration, off the main thread - this is the validation yardstick.
            let asset = AVURLAsset(url: localURL)
            let localSeconds: Double
            if let duration = try? await asset.load(.duration) { localSeconds = duration.seconds } else { return }

            let localMs = localSeconds * 1000
            // The API reports ms; tolerate a moment of trailing silence difference between encodes.
            let apiMs = Double(parsed.apiDurationMs)
            let validated = abs(localMs - apiMs) <= 2_000 || abs(localMs - apiMs * 1000) <= 2_000

            let table = SurahTimings(validated: validated, timings: parsed.timings)
            guard let encoded = try? JSONEncoder().encode(table) else { return }
            try? encoded.write(to: fileURL, options: .atomic)

            await MainActor.run { [weak self] in
                self?.cache[k] = table
            }
        }
    }

    /// Pull `verse_timings` (and the audio URL the timings describe) out of the QDC response.
    /// `nonisolated` static: pure parsing, no shared state.
    nonisolated private static func parse(data: Data, surahNumber: Int) -> (apiDurationMs: Int, timings: [Int: [Int]], audioURL: String?)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let files = root["audio_files"] as? [[String: Any]],
              let file = files.first else { return nil }

        var timings: [Int: [Int]] = [:]
        for entry in (file["verse_timings"] as? [[String: Any]]) ?? [] {
            guard let verseKey = entry["verse_key"] as? String,
                  let from = entry["timestamp_from"] as? Int,
                  let to = entry["timestamp_to"] as? Int else { continue }
            let parts = verseKey.split(separator: ":")
            guard parts.count == 2, Int(parts[0]) == surahNumber, let ayah = Int(parts[1]) else { continue }
            timings[ayah] = [from, to]
        }
        guard !timings.isEmpty else { return nil }

        // Prefer the API's total; fall back to the last ayah's end when the field is missing.
        let apiDuration = (file["duration"] as? Int) ?? timings.values.map { $0[1] }.max() ?? 0
        return (apiDuration, timings, file["audio_url"] as? String)
    }

    nonisolated(unsafe) private static let segmentAssetCache: NSCache<NSURL, AVURLAsset> = {
        let cache = NSCache<NSURL, AVURLAsset>()
        cache.countLimit = 4
        return cache
    }()

    /// One asset per surah file, reused: `insertTimeRange` parses the file synchronously, and every
    /// ayah cut from a downloaded surah paid that parse again on the main thread (R6). Now only the
    /// first cut from a file does.
    nonisolated static func segmentAsset(_ localURL: URL) -> AVURLAsset {
        if let cached = segmentAssetCache.object(forKey: localURL as NSURL) { return cached }
        let asset = AVURLAsset(url: localURL)
        segmentAssetCache.setObject(asset, forKey: localURL as NSURL)
        return asset
    }

    /// An `AVPlayerItem` holding just this ayah's slice of the local surah file. A composition rather than a
    /// seek + forward-end: the item then IS the ayah - its duration, its end-of-item notification, its repeat
    /// behavior all match a standalone per-ayah file, so the existing playback engine needs no special cases.
    nonisolated static func makeSegmentItem(localURL: URL, fromMs: Int, toMs: Int) -> AVPlayerItem? {
        guard toMs > fromMs else { return nil }
        let asset = segmentAsset(localURL)
        let composition = AVMutableComposition()
        let range = CMTimeRange(
            start: CMTime(value: CMTimeValue(fromMs), timescale: 1000),
            end: CMTime(value: CMTimeValue(toMs), timescale: 1000)
        )
        do {
            try composition.insertTimeRange(range, of: asset, at: .zero)
        } catch {
            return nil
        }
        // `AVPlayerItem(asset:)` is MainActor-annotated in the current SDK. Every known call path is the
        // playback engine's main thread - but `assumeIsolated` would CRASH (a release-mode dispatch
        // precondition) if any future path ever arrived off-main, so prove the assumption safely: hop
        // synchronously when needed instead of trapping.
        // A slice of the surah file recited as one ayah: it keeps its pitch at any speed, like every
        // other recitation item (`makeFastStartItem`).
        if Thread.isMainThread {
            return MainActor.assumeIsolated {
                let item = AVPlayerItem(asset: composition)
                RecitationSpeed.keepPitch(of: item)
                return item
            }
        }
        return DispatchQueue.main.sync {
            let item = AVPlayerItem(asset: composition)
            RecitationSpeed.keepPitch(of: item)
            return item
        }
    }
}

// MARK: - Download once, replay from disk

/// Recitation files kept on disk so a REPEAT replays them instead of fetching them again (Abu,
/// 2026-09-26: "make sure any time it repeats it downloads only once and just replays it").
///
/// A streamed `AVPlayerItem` keeps no copy of what it played: every seek back to the start of a remote
/// item, and every fresh item for the same remote URL, is another download. That was every repeat of a
/// custom range (a new item per repetition), every repeat of an ayah and every loop of a surah, and an
/// infinite repeat would have downloaded the same file forever. So:
///   * an ayah that will repeat is fetched here FIRST and played from the file (ayah files are small);
///   * a surah that will repeat streams its first pass while this fetches one copy, and every later
///     pass plays the copy.
/// Any cached file also serves ordinary playback of the same URL, which then touches no network.
final class PlaybackAudioCache: @unchecked Sendable {
    static let shared = PlaybackAudioCache()

    private let directory: URL
    private let session: URLSession
    /// Callbacks waiting on an in-flight download, keyed by remote URL, so a URL is fetched once even
    /// when the queue asks for it twice. Touched on the main queue only.
    private var waiting: [URL: [(URL?) -> Void]] = [:]
    /// The downloads in flight, so one no longer wanted can be cancelled. Main queue only.
    private var tasks: [URL: URLSessionDownloadTask] = [:]
    /// Surah files can run to a hundred megabytes; the least recently played go once the cache passes
    /// this. The folder is in Caches, so the system can also clear it under storage pressure.
    #if os(watchOS)
    private static let maxBytes: Int64 = 150 * 1024 * 1024
    #else
    private static let maxBytes: Int64 = 400 * 1024 * 1024
    #endif

    private init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        directory = caches.appendingPathComponent("PlaybackAudio", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let configuration = URLSessionConfiguration.default
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    /// The file a remote URL is stored as: its host and path, flattened into one readable name.
    private func fileURL(for remote: URL) -> URL {
        let name = ((remote.host ?? "audio") + remote.path)
            .replacingOccurrences(of: "/", with: "_")
        return directory.appendingPathComponent(name)
    }

    /// The local copy, when the whole file is already on disk. Serving it marks it as just played, so
    /// the trim below never evicts a file that is being looped.
    func localURL(for remote: URL) -> URL? {
        guard !remote.isFileURL else { return remote }
        let file = fileURL(for: remote)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
        return file
    }

    /// Every copy gone (Settings › Storage). One being played keeps playing: its file stays open until the
    /// player lets go of it. Downloads still coming in land as they would have.
    func empty() {
        let copies = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        copies.forEach { try? FileManager.default.removeItem(at: $0) }
    }

    /// Hands back the local copy, downloading it first if needed. `completion` runs on the main queue,
    /// with nil when the download failed (the caller then streams as before).
    func fetch(_ remote: URL, completion: @escaping (URL?) -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        if let local = localURL(for: remote) {
            completion(local)
            return
        }
        if waiting[remote] != nil {
            waiting[remote]?.append(completion)
            return
        }
        waiting[remote] = [completion]
        let destination = fileURL(for: remote)
        // The request, not the bare URL (2026-10-04): islamweb's CDN answers a request without its
        // Referer by redirecting to its home page. The redirect was followed, the page answered
        // 200, and the page was stored as the surah: the repeat's swap onto that "copy" failed, and
        // so did every later play of the surah by that reciter, because a cached file is served
        // first and `localURL` keeps its date fresh. `isAudio` is the second guard: a body that
        // says it is a page is never stored, whatever its status.
        var request = ReciterAudioHosting.request(for: remote)
        // The recitation on disk beside it waits for this one, so a voice's server has ten seconds without a
        // byte before the ayah goes on alone, not a minute (`QuranPlayer.fetchAyah`).
        if TranslationVoice.reads(remote) { request.timeoutInterval = 10 }
        let task = session.downloadTask(with: request) { [weak self] temporary, response, error in
            var stored: URL?
            let status = (response as? HTTPURLResponse)?.statusCode ?? 200
            if let temporary, error == nil, (200..<300).contains(status), Self.isAudio(response) {
                // Moved inside this handler: the temporary file is deleted as soon as it returns.
                try? FileManager.default.removeItem(at: destination)
                if (try? FileManager.default.moveItem(at: temporary, to: destination)) != nil {
                    stored = destination
                }
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.tasks.removeValue(forKey: remote)
                let callbacks = self.waiting.removeValue(forKey: remote) ?? []
                callbacks.forEach { $0(stored) }
                if let stored { self.trimIfNeeded(landed: stored) }
            }
        }
        tasks[remote] = task
        task.resume()
    }

    /// Fetches all of `remotes` side by side: an ayah and its meaning, which play as one. `completion` runs on
    /// the main queue once the last is answered, with whether every one of them is on disk.
    func fetch(_ remotes: [URL], completion: @escaping (Bool) -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !remotes.isEmpty else { return completion(true) }
        var waiting = remotes.count
        var arrived = true
        for remote in remotes {
            fetch(remote) { (local: URL?) in
                waiting -= 1
                if local == nil { arrived = false }
                if waiting == 0 { completion(arrived) }
            }
        }
    }

    /// Whether a response's body can be the audio that was asked for. Only a body that declares
    /// itself a document is refused: `text/...` (HTML above all), JSON and XML are error or landing
    /// pages and must not be kept as a recitation. Every other type passes, the unusual ones file
    /// hosts send for an mp3 included, and so does a response that declares none (the status check
    /// then stands alone, as it always did).
    fileprivate static func isAudio(_ response: URLResponse?) -> Bool {
        guard let type = response?.mimeType?.lowercased(), !type.isEmpty else { return true }
        return !(type.hasPrefix("text/") || type.contains("html") || type.contains("json") || type.contains("xml"))
    }

    /// Removes the cached copy a FAILED item was playing, given that item's file (2026-10-04). One
    /// unplayable file used to fail every later play of its surah or ayah: any copy that exists is
    /// served before the network, and serving it refreshes its date, so the trim never reached it.
    /// Only a file inside this cache's own folder is touched (a reciter download is not ours to
    /// delete). True when a copy was removed, so the next play streams or fetches afresh.
    @discardableResult
    func discardCopy(at file: URL?) -> Bool {
        guard let file, file.isFileURL,
              file.deletingLastPathComponent().standardizedFileURL.path == directory.standardizedFileURL.path
        else { return false }
        return (try? FileManager.default.removeItem(at: file)) != nil
    }

    /// The same for every file `item` is made of: an ayah joined to its meaning is two (`JoinedAudio`).
    func discardCopies(of item: AVPlayerItem) {
        discardCopy(at: (item.asset as? AVURLAsset)?.url)
        JoinedAudio.files(of: item.asset).forEach { discardCopy(at: $0) }
    }

    /// Stops a download nobody needs any more (a surah left before its copy finished). Whoever was
    /// waiting on it is answered with nil.
    func cancel(_ remote: URL) {
        dispatchPrecondition(condition: .onQueue(.main))
        tasks[remote]?.cancel()
    }

    /// Fetches each URL in order, one at a time (a range's ayahs, ahead of the listener).
    func prefetch(_ remotes: [URL]) {
        dispatchPrecondition(condition: .onQueue(.main))
        prefetchGeneration += 1
        prefetchChain(remotes, generation: prefetchGeneration)
    }

    /// Ends the running prefetch chain after its current file: a stopped range went on downloading
    /// every remaining ayah (Quality Guide R6). Main queue only.
    func cancelPrefetch() {
        dispatchPrecondition(condition: .onQueue(.main))
        prefetchGeneration += 1
    }

    private var prefetchGeneration = 0

    /// A loop over what is already on disk, and one hop for the first file that has to come down. `fetch`
    /// answers a stored file at once, on the caller's stack, so this used to go one level deeper for every
    /// stored ayah and copy the rest of the list each time: a repeating range of some 1,500 ayahs that had all
    /// been heard overflowed the main thread's stack at the next skip (every skip prefetches the range again),
    /// and a shorter one copied its list once per ayah (2026-12-25). A stored file is still marked as just
    /// played (`localURL`), as before, so the trim keeps a looping range.
    private func prefetchChain(_ remotes: [URL], generation: Int) {
        guard generation == prefetchGeneration else { return }
        var next = 0
        while next < remotes.count, localURL(for: remotes[next]) != nil { next += 1 }
        guard next < remotes.count else { return }
        let rest = Array(remotes[(next + 1)...])
        fetch(remotes[next]) { [weak self] _ in self?.prefetchChain(rest, generation: generation) }
    }

    /// Keeps the folder under `maxBytes`, least recently played first. Runs on its own serial utility
    /// queue (Phase 10.6): it used to list the whole folder and stat every file on the MAIN thread after
    /// each landed fetch, and a repeating range prefetches every ayah in its chain, so a folder of a few
    /// thousand clips cost tens of milliseconds per ayah while the recitation played. It touches only
    /// the file system and the immutable `directory`; the serial queue keeps two trims from racing.
    private static let trimQueue = DispatchQueue(label: "playback.audio.cache.trim", qos: .utility)
    /// What the folder holds, counted once from the disk and added to as files land (`trimQueue` only). Never
    /// too low: a file removed elsewhere, or one counted twice, only brings the next look at the folder sooner.
    nonisolated(unsafe) private static var knownBytes: Int64?
    private func trimIfNeeded(landed: URL) {
        let directory = self.directory
        Self.trimQueue.async {
            // Under the limit by the running count: nothing to trim, so the folder is not listed. It was listed,
            // and every file in it examined, after each ayah that landed, every few seconds of a recitation
            // streamed ayah by ayah, the phone locked or not (2026-12-26).
            if let known = Self.knownBytes {
                let size = Int64((try? landed.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
                Self.knownBytes = known + size
                if known + size <= Self.maxBytes { return }
            }
            let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
            guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys) else { return }
            let entries = files.compactMap { url -> (url: URL, size: Int64, date: Date)? in
                guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
                return (url, Int64(values.fileSize ?? 0), values.contentModificationDate ?? .distantPast)
            }
            var total = entries.reduce(Int64(0)) { $0 + $1.size }
            Self.knownBytes = total
            guard total > Self.maxBytes else { return }
            var victims: [(url: URL, date: Date)] = []
            for entry in entries.sorted(by: { $0.date < $1.date }) {
                guard total > Self.maxBytes else { break }
                victims.append((entry.url, entry.date))
                total -= entry.size
            }
            // Deleted on main, each after a second look at its date (2026-10-04). The dates above are
            // a snapshot, and `localURL(for:)` refreshes a copy's date on main when it serves it: a copy
            // served since was in use again, and the trim deleted it from under its player anyway.
            DispatchQueue.main.async {
                for victim in victims {
                    let current = (try? victim.url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                    guard let current, current <= victim.date else { continue }
                    try? FileManager.default.removeItem(at: victim.url)
                }
            }
        }
    }
}

#if !os(iOS)
// The watch compiles this player too, and has no recited-word highlight (WordHighlight.swift is
// iPhone-only): the player's hooks above land on these, which do nothing.
final class WordHighlightTracker {
    nonisolated init() {}
    func stop() {}
    func trackAyah(player: AVPlayer, item: AVPlayerItem, surah: Int, ayah: Int, reciter: Reciter, isBismillah: Bool = false, recitedMs: Double? = nil) {}
    func trackSurah(player: AVPlayer, item: AVPlayerItem, surah: Int, reciter: Reciter) {}
}

final class AyahWordTimingStore {
    static let shared = AyahWordTimingStore()
    func forget(reciterID: String) {}
}
#endif
