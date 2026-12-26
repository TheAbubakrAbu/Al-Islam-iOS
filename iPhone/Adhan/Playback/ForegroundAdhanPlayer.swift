import Foundation
import AVFoundation
import Combine
import UserNotifications
import UIKit

// Extracted from AppDelegate.swift so the app delegate is just the delegate, and this Adhan audio engine
// lives with the rest of the Adhan module (it ports to Al-Adhan; the Quran pause/resume it needs is
// inverted through the two nil-able hooks below, so the file names no Quran type).

#if os(iOS)

/// Plays the adhan in-app, on time, while the app is active.
///
/// The scheduled notification is the source of truth when the app is closed/backgrounded, but the system
/// can deliver scheduled local notifications late while the app is open (notably on Mac/Catalyst). To make
/// the adhan reliable in that case, this arms a precise timer for the next at-time adhan and, when it fires
/// with the app active, sounds the selected adhan directly and removes the now-redundant scheduled
/// notification so it can't sound again late. When the app isn't active this does nothing, and the system
/// notification handles it exactly as before. The exception is a Mac, where a window left open behind
/// another app keeps the timer armed (`AppLifecycle.adhanScenePhaseChanged`).
///
/// **The rule (Abu, 2026-10-19).** Whether the timer or the catch-up raised it, an adhan goes through ONE
/// decision, `resolve`: look at Silent Mode. Audible, it plays. Silenced, it is OFFERED as a Play button
/// instead, unless "Play In-App Adhan in Silent Mode" is on, which treats the phone as audible. With
/// "Play Automatically" off it is always offered. A tap on the offer always sounds, through Silent Mode,
/// because a tap is the user asking to hear it. Every adhan that sounds raises the banner, and every
/// offer does too, so the Play button is reachable from any tab (`AdhanBanner.swift`).
@MainActor
final class ForegroundAdhanPlayer: NSObject, ObservableObject {
    static let shared = ForegroundAdhanPlayer()

    /// Pauses in-app recitation if it is playing and returns whether it actually paused something. Installed
    /// by `QuranPlayer.init` in apps that ship the Quran module; left nil elsewhere (Al-Adhan) - then the
    /// adhan simply plays with nothing to pause. A hook rather than a direct `QuranPlayer` reference so this
    /// file compiles without the Quran module, the same seam `ArabicSpeech.recitationOwnsSession` uses.
    nonisolated(unsafe) static var pauseRecitationIfPlaying: (() -> Bool)?
    /// Resumes the recitation this adhan paused - the counterpart to `pauseRecitationIfPlaying`.
    nonisolated(unsafe) static var resumeRecitation: (() -> Void)?

    /// An at-time adhan: the prayer's moment, its name, and the scheduled notification that stands for it.
    typealias Target = (date: Date, name: String, notificationID: String)

    /// Why an adhan is on offer rather than sounding. The banner and the footer say it in a line.
    enum OfferReason {
        /// The phone is in Silent Mode and "Play In-App Adhan in Silent Mode" is off.
        case silenced
        /// "Play Automatically" is off: the app never starts an adhan by itself.
        case manual
    }

    /// The prayer whose adhan is playing right now, or `nil` when silent. Drives the on-screen stop control -
    /// the full recording runs for minutes, so there has to be a way to cut it short.
    @Published private(set) var playingPrayerName: String? {
        didSet {
            if playingPrayerName != nil {
                ArabicSpeech.sessionHolders.insert("adhan")
            } else {
                ArabicSpeech.sessionHolders.remove("adhan")
            }
        }
    }

    /// An adhan this player is OFFERING rather than playing, or `nil` when there is nothing on offer.
    /// Drives the Play button, the twin of the stop control, in the sky-card footer and the banner.
    @Published private(set) var pendingPrayerName: String?
    @Published private(set) var pendingReason: OfferReason?

    var isPlaying: Bool { playingPrayerName != nil }

    /// The footer's and the banner's one value to key their swap on: "playing:Dhuhr", "pending:Dhuhr",
    /// or nil when there is nothing to show.
    var bannerKey: String? {
        playingPrayerName.map { "playing:\($0)" } ?? pendingPrayerName.map { "pending:\($0)" }
    }

    /// The moment the pending offer expires, so a stale offer can never start an adhan detached from
    /// the prayer it announces. Checked on activation and when the offer is tapped.
    private var pendingExpiry = Date.distantPast
    /// What a tap on the offer needs to actually play it, captured when the offer was raised.
    private var pendingTarget: Target?
    /// Clears the offer at `pendingExpiry` while the app stays in the foreground (see `offer`).
    private var offerExpiryTask: Task<Void, Never>?

    /// The adhan whose Silent Mode probe is running. The at-time notification aimed at the same second
    /// stays silent meanwhile (`soundsInApp`), and a second caller must not start a second decision.
    private var inFlightTarget: Target?
    private var decisionTask: Task<Void, Never>?

    #if DEBUG
    /// `-fakeAdhanPlaying <name>`: shows the stop controls with no audio, so the footer's swap
    /// (stop button <-> moon line) can be screenshotted and its cross-fade verified. Tapping the
    /// button clears it through the normal path, since `stopAdhan` returns early with no player.
    func debugSetPlaying(_ name: String?) {
        playingPrayerName = name
    }

    /// `-fakeAdhanPending <name>`: shows the Play offer with no audio behind it, the counterpart to
    /// `debugSetPlaying`. Tapping it plays nothing (there is no `pendingTarget`), but it clears through
    /// the normal path.
    func debugSetPending(_ name: String?, expiry: Date? = nil, reason: OfferReason = .silenced) {
        pendingReason = name == nil ? nil : reason
        pendingPrayerName = name
        pendingExpiry = name == nil ? .distantPast : (expiry ?? .distantFuture)
    }

    /// A catch-up target the tests inject in place of the prayer-table lookup, so the decision runs
    /// at any time of day instead of only inside the five minutes after a real prayer.
    nonisolated(unsafe) static var debugMissedAdhan: Target?
    #endif

    /// How long after a prayer's time the app will still sound that adhan when it is OPENED - either
    /// by playing it outright, or by OFFERING it (see `pendingPrayerName`). Five minutes (Abu,
    /// 2026-10-06), one window for the offer and the auto-play alike. The same figure bounds a timer
    /// offer: a Play button for a prayer long past would be the "random adhan". (`fire`'s own 150 s
    /// drift guard is a different thing: that one rejects a TIMER that woke up late.)
    private static let catchUpWindow: TimeInterval = 300

    #if DEBUG
    /// The window, for the tests that pin it. They assert the figure AND use it for the lookback, so
    /// a test cannot pass against a window the player no longer uses.
    static var catchUpWindowForTesting: TimeInterval { catchUpWindow }

    /// The volume of the recording now playing, nil with none: what the simulator test reads.
    var playbackVolumeForTesting: Float? { player?.volume }
    #endif

    /// The volume a recording starts at: zero in a simulator, whose sound comes out of the Mac it
    /// runs on (`Settings.mutesAdhanInSimulator`), and full everywhere else. The recording still
    /// "plays" there, so the card, the stop button and the spent moment behave as on a phone.
    static var startingVolume: Float { Settings.mutesAdhanInSimulator ? 0 : 1 }

    /// How long after an activation a prayer-time refresh may still trigger the catch-up. The first
    /// attempt can run before today's times (or the location) are in; the refresh that follows is
    /// what finds the adhan. Bounded, so that a settings edit minutes later (a new calculation method
    /// sliding a prayer into the window) can never start an adhan out of nowhere.
    private static let activationRetryWindow: TimeInterval = 20

    /// The MOMENT of the last adhan this player sounded ("Fajr@<epoch minute>"), persisted so a
    /// catch-up survives the app being killed rather than backgrounded. Without it, launching twice
    /// inside the window would play the same adhan twice - and being killed is the ordinary case
    /// here, since the app was closed.
    ///
    /// The moment, not the notification identifier it used to be: the identifier ends in a signature
    /// of the body-affecting settings, so flipping one of those inside the window changed the id of
    /// the SAME prayer and the adhan played a second time.
    ///
    /// Spent only by a recording that actually began (`playAdhan`). It used to be spent before the
    /// sound started, so a muted or refused start burned the one chance to hear that adhan: the Play
    /// button then found the moment gone and did nothing (Abu, 2026-10-19).
    private static let lastPlayedMomentKey = "foregroundAdhanLastPlayedMoment"

    private var timer: DispatchSourceTimer?
    private var player: AVAudioPlayer?
    private var pausedQuranForAdhan = false
    /// The recording really began. Until then a player that is not playing is one still starting.
    private var hasBegun = false
    /// A call or an alarm ended the adhan that had paused the recitation: it is handed back when that ends.
    private var owesRecitationAfterInterruption = false
    private var lastPlayedMoment: String? {
        get { UserDefaults.standard.string(forKey: Self.lastPlayedMomentKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.lastPlayedMomentKey) }
    }
    private var activationRetryDeadline = Date.distantPast
    /// The at-time notification the armed timer stands in for, and the one this player last sounded
    /// (see `soundsInApp`). In memory only: they describe this foreground session.
    private var armedNotificationID: String?
    private var soundedNotificationID: String?
    private var cancellables = Set<AnyCancellable>()

    #if DEBUG
    /// `-adhanCatchUpProbe`: prints what the look-back finds for a `now` a few minutes after each of
    /// TOMORROW's adhans while `prayers` still holds today, which is the overnight-suspend shape that
    /// used to find nothing, plus the edges of the window. No audio; read it with `--console-pty`.
    static func debugCatchUpProbe() {
        guard ProcessInfo.processInfo.arguments.contains("-adhanCatchUpProbe") else { return }
        let settings = Settings.shared
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()),
              let list = settings.getPrayerTimes(for: tomorrow) else {
            print("ADHANPROBE no prayer times (no location?)")
            return
        }
        print("ADHANPROBE stored day=\(settings.prayers?.day.description ?? "nil") window=\(Int(catchUpWindow))s zone=\(TimeZone.current.identifier)")
        let stamp = DateFormatter()
        stamp.dateFormat = "yyyy-MM-dd HH:mm"
        print("ADHANPROBE asked for local day \(stamp.string(from: tomorrow).prefix(10))")
        for prayer in list {
            print("ADHANPROBE \(prayer.nameTransliteration) falls at local \(stamp.string(from: prayer.time))")
            for minutes in [4.0, 9.5, 10.5] {
                let now = prayer.time.addingTimeInterval(minutes * 60)
                let found = settings.recentForegroundAdhan(within: catchUpWindow, now: now)
                print("ADHANPROBE \(prayer.nameTransliteration) +\(minutes)m -> \(found.map { "\($0.name) key=\(momentKey(name: $0.name, date: $0.date))" } ?? "nil")")
            }
        }
    }
    #endif

    private static func momentKey(name: String, date: Date) -> String {
        "\(name)@\(Int(date.timeIntervalSince1970 / 60))"
    }

    private override init() {
        super.init()
        // iOS stops the recording for a call or an alarm and says so only here:
        // `audioPlayerDidFinishPlaying` is not called. The banner stood over silence, the recitation it had
        // paused never came back, and the next prayer was silent altogether, its notification muted for a
        // player that refused to start over the one it thought was still playing (2026-12-25).
        NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] note in
                guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
                let options = (note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt).map(AVAudioSession.InterruptionOptions.init(rawValue:))
                self?.interruption(type, shouldResume: options?.contains(.shouldResume) == true)
            }
            .store(in: &cancellables)
        // Re-arm whenever prayer times or relevant settings change (debounced to batch rapid edits and the
        // burst of changes during a prayer-time refresh). Prayer times publish from `LiveState`.
        Settings.shared.objectWillChange
            .merge(with: LiveState.shared.objectWillChange)
            .debounce(for: .seconds(1), scheduler: DispatchQueue.main)
            .sink { [weak self] in
                guard let self, self.isInFront else { return }
                // Just activated and the times changed under us: the look-back gets another go,
                // because the first one may have run against yesterday's table or no location.
                if Date() < self.activationRetryDeadline { self.playMissedAdhan(isActivation: false) }
                self.reschedule()
            }
            .store(in: &cancellables)
    }

    /// Armed only while the app is in front, as the header says (2026-12-25). A recitation playing with the phone
    /// locked keeps the app running, and saving its place publishes `Settings`: the sink above armed the timer
    /// again a second after `stop()`. At the prayer's time the recitation was then paused for a probe and an
    /// adhan on `.ambient`, which a locked phone does not sound, and nothing brought the recitation back.
    /// A Mac window behind another app's is `.inactive`, not `.background`, so it stays armed as before.
    private var isInFront: Bool { UIApplication.shared.applicationState != .background }

    /// Recomputes the next eligible adhan and arms a one-shot timer for it. Safe to call repeatedly
    /// (on app-active and whenever prayer times / settings change); it just re-arms.
    func reschedule() {
        cancelTimer()

        guard isInFront, let next = Settings.shared.nextForegroundAdhan() else { return }
        let interval = next.date.timeIntervalSinceNow
        guard interval > 0 else { return }

        let t = DispatchSource.makeTimerSource(queue: .main)
        // WALL deadline, not monotonic: `deadline:` stops counting while the device sleeps, so on a Mac
        // (or an iPhone that napped) the timer fired LATE - a full adhan at some random later moment,
        // labeled with whatever "prayer" happened to be current then (the "Last Third adhan" report).
        t.schedule(wallDeadline: .now() + interval, leeway: .milliseconds(200))
        t.setEventHandler { [weak self] in
            self?.fire(target: next)
        }
        t.resume()
        timer = t
        armedNotificationID = next.notificationID
    }

    /// Whether this player is the one SOUNDING the at-time notification with this identifier, so the
    /// foreground delegate must present it without its own sound.
    ///
    /// The scheduled notification and the armed timer are aimed at the same second, and the timer
    /// has leeway, so the notification regularly wins: it reached `willPresent` still pending, was
    /// granted `.sound`, and its 30-second clip played UNDER the full recording the timer started a
    /// moment later: the adhan, twice at once (Abu, 2026-09-20: "make sure the adhan only plays
    /// once"). Pruning the pending request in `fire` cannot help a delivery already in flight.
    ///
    /// True while the timer is armed for exactly this notification and a recording exists to play,
    /// while its Silent Mode probe is running, or just after this player sounded it. False with
    /// "Play Automatically" off: the app will only offer, so the notification keeps its sound. And
    /// false whenever inactive or backgrounded (timer cancelled), so the notification keeps its sound
    /// everywhere the app is not playing.
    func soundsInApp(notificationID: String) -> Bool {
        if notificationID == soundedNotificationID { return true }
        if notificationID == inFlightTarget?.notificationID { return true }
        guard notificationID == armedNotificationID else { return false }
        let settings = Settings.shared
        guard settings.adhanAutoPlayInApp else { return false }
        return settings.adhanFullSoundResource(for: settings.adhanNotificationSound) != nil
    }

    /// Stops the pending timer (e.g. when the app backgrounds). A currently-playing adhan is left to finish.
    ///
    /// The offer and any decision in flight go with it: an offer is an invitation to hear the adhan NOW,
    /// and leaving it standing across a background would let a tap minutes later start a recording for
    /// a prayer long past. The next activation re-raises it if the window is somehow still open.
    func stop() {
        cancelTimer()
        cancelDecision()
        clearPendingOffer()
    }

    /// Sounds, or offers, the adhan for a prayer whose time passed within the last few minutes, if this
    /// player has not already sounded it. Call on app-active ONLY: it is the counterpart to the armed
    /// timer, covering the case the timer cannot - the app was closed when the moment arrived, so the
    /// user got the 30-second notification sound (or nothing at all, on Silent) instead of the adhan.
    ///
    /// Everything the timer path checks is checked here too, through the same helpers: the prayer must be
    /// an eligible at-time adhan, the chosen sound must be a real recording rather than "Default", and the
    /// adhan must not already have been played for that moment.
    func playMissedAdhan(isActivation: Bool = true) {
        if isActivation { endIfSilenced() }
        if isActivation { activationRetryDeadline = Date().addingTimeInterval(Self.activationRetryWindow) }
        expirePendingOfferIfStale()
        guard !isPlaying, inFlightTarget == nil else { return }

        let settings = Settings.shared
        var found = settings.recentForegroundAdhan(within: Self.catchUpWindow)
        #if DEBUG
        if let injected = Self.debugMissedAdhan { found = injected }
        #endif
        guard let missed = found else { return }
        guard Self.momentKey(name: missed.name, date: missed.date) != lastPlayedMoment else { return }
        guard Self.adhanSoundPath() != nil else { return }
        // Already on offer for this very prayer: a settings refresh inside the retry window must not
        // ask the switch again. An activation may - the phone may have left Silent Mode since.
        if !isActivation, pendingTarget?.notificationID == missed.notificationID { return }

        resolve(missed, viaTimer: false)
    }

    /// The one decision, for the timer and the catch-up alike: sound the adhan now, or offer it.
    private func resolve(_ target: Target, viaTimer: Bool) {
        let settings = Settings.shared
        guard settings.adhanAutoPlayInApp else {
            offer(target, reason: .manual)
            return
        }
        if settings.adhanOverridesSilentMode {
            start(target, throughSilentMode: true)
            return
        }

        // Ask the switch. The probe only tells the truth on a category that obeys it, so the session
        // goes to `.ambient` first - the category this adhan would play on anyway. Recitation is
        // paused before that, not after: it plays on `.playback`, and the category change under it
        // would mute or glitch it for the half second the probe takes.
        inFlightTarget = target
        if !pausedQuranForAdhan, Self.pauseRecitationIfPlaying?() == true {
            pausedQuranForAdhan = true
        }
        decisionTask?.cancel()
        decisionTask = Task { @MainActor [weak self] in
            let state = await Self.probeSilentSwitch()
            guard let self, !Task.isCancelled,
                  self.inFlightTarget?.notificationID == target.notificationID else { return }
            self.inFlightTarget = nil
            self.decisionTask = nil
            switch state {
            case .muted:
                self.offer(target, reason: .silenced)
                self.restoreAfterNotPlaying()
                // The timer silenced the notification aimed at this second (`soundsInApp`), so the one
                // buzz a silenced phone would have given for it is owed here. A catch-up's notification
                // already buzzed when it arrived.
                if viaTimer { self.buzz() }
            case .audible, .unknown:
                self.start(target, throughSilentMode: false)
            }
        }
    }

    /// Puts the session on `.ambient`, the one category the probe can read the switch through, and asks.
    /// Off the main thread: activation blocks for hundreds of milliseconds (the "AVAudioSession Hang
    /// Risk" Xcode flagged on 2026-10-12).
    nonisolated private static func probeSilentSwitch() async -> SilentSwitch.State {
        await Task.detached(priority: .userInitiated) {
            let session = AVAudioSession.sharedInstance()
            do {
                try session.setCategory(.ambient, mode: .default)
                try session.setActive(true)
            } catch {
                logger.error("Adhan audio session failed before the Silent Mode probe: \(error.localizedDescription)")
            }
            return await SilentSwitch.probe()
        }.value
    }

    /// Raises the Play offer for an adhan, for whatever is left of its window.
    private func offer(_ target: Target, reason: OfferReason) {
        pendingTarget = target
        pendingExpiry = target.date.addingTimeInterval(Self.catchUpWindow)
        pendingReason = reason
        pendingPrayerName = target.name
        // The offer takes itself down when its window closes. It used to expire only when checked (on
        // activation, or on the tap), so an app kept in the foreground showed "Play Dhuhr adhan" for
        // hours, and the eventual tap cleared it and played nothing.
        offerExpiryTask?.cancel()
        let expiry = pendingExpiry
        offerExpiryTask = Task { @MainActor [weak self] in
            let delay = min(max(expiry.timeIntervalSinceNow, 0), Self.catchUpWindow)
            if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
            guard !Task.isCancelled else { return }
            self?.expirePendingOfferIfStale()
        }
    }

    /// Plays the adhan currently on offer, if it is still inside its window. The footer's play button
    /// and the banner both route here; a tap spends the moment, so the offer never comes back for the
    /// same prayer.
    func playOfferedAdhan() {
        expirePendingOfferIfStale()
        #if DEBUG
        // `-fakeAdhanPending` has no target behind it: clear the flag so the footer animates back.
        if pendingTarget == nil, pendingPrayerName != nil {
            clearPendingOffer()
            return
        }
        #endif
        guard !isPlaying, let target = pendingTarget else { return }

        clearPendingOffer()
        guard Self.momentKey(name: target.name, date: target.date) != lastPlayedMoment else { return }

        // A tap is the user asking to HEAR it: it sounds through Silent Mode whatever the switch says
        // and whatever the setting says. That is the whole point of the button on a silenced phone.
        start(target, throughSilentMode: true)
    }

    /// Drops the offer without playing it: the window closed, the adhan started by another path, or
    /// the app left the foreground. Never marks the moment played - only a recording that begins does.
    func clearPendingOffer() {
        offerExpiryTask?.cancel()
        offerExpiryTask = nil
        pendingTarget = nil
        pendingExpiry = .distantPast
        pendingReason = nil
        pendingPrayerName = nil
    }

    private func expirePendingOfferIfStale() {
        if pendingTarget != nil, Date() >= pendingExpiry { clearPendingOffer() }
    }

    /// Abandons a Silent Mode probe in flight (the app left the foreground under it). Whatever it
    /// paused or activated is put back.
    private func cancelDecision() {
        decisionTask?.cancel()
        decisionTask = nil
        guard inFlightTarget != nil else { return }
        inFlightTarget = nil
        restoreAfterNotPlaying()
    }

    /// The selected adhan's full recording on disk, or nil when "Default" is selected (no recording,
    /// so the notification's own sound is the only adhan there is).
    private static func adhanSoundPath() -> String? {
        let settings = Settings.shared
        guard let resource = settings.adhanFullSoundResource(for: settings.adhanNotificationSound) else { return nil }
        return Bundle.main.path(forResource: resource, ofType: "caf")
    }

    private func cancelTimer() {
        timer?.cancel()
        timer = nil
        armedNotificationID = nil
    }

    private func fire(target: Target) {
        timer = nil
        armedNotificationID = nil

        // The adhan belongs to a MOMENT, not to whenever the timer managed to fire. If we're more than a
        // couple of minutes past the prayer's time (a sleep/wake drift, a suspended runloop), sounding the
        // full recording now would be the "random adhan" - skip it and arm the next one instead.
        guard abs(target.date.timeIntervalSinceNow) < 150 else {
            reschedule()
            return
        }

        // Only the actual adhan sound files play in-app; if "Default" is selected there's no adhan audio to
        // play, so leave the system notification to handle the sound and just arm the next one. In-app
        // playback isn't bound by the notification sound's 30-second limit, so it uses the full recording.
        guard Self.adhanSoundPath() != nil,
              Self.momentKey(name: target.name, date: target.date) != lastPlayedMoment,
              !isPlaying, inFlightTarget == nil else {
            reschedule()
            return
        }

        // Named for the prayer the adhan was ARMED for - never `currentPrayer`, which can be a
        // non-obligatory time (Last Third, Duhaa) by the moment the timer runs.
        resolve(target, viaTimer: true)
        reschedule()
    }

    /// Starts the recording for `target`, through Silent Mode (`.playback`) or obeying it (`.ambient`).
    private func start(_ target: Target, throughSilentMode: Bool) {
        guard let path = Self.adhanSoundPath() else {
            restoreAfterNotPlaying()
            return
        }
        // An adhan is sounding, whatever raised it: nothing is left to offer. Covers the on-time timer
        // firing while an earlier prayer's offer still stood.
        clearPendingOffer()
        soundedNotificationID = target.notificationID
        activationRetryDeadline = .distantPast
        // The at-time notification for this moment is spent. Drop it if the system has somehow still not
        // delivered it, so it cannot sound on top of the recording now starting.
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [target.notificationID])

        playAdhan(path: path, prayerName: target.name,
                  moment: Self.momentKey(name: target.name, date: target.date),
                  throughSilentMode: throughSilentMode)
    }

    /// Fades out a playing adhan and restores whatever it interrupted. Safe to call when nothing is playing.
    func stopAdhan() {
        #if DEBUG
        // `-fakeAdhanPlaying` has no player behind it: clear the flag so the footer animates back.
        if player == nil, playingPrayerName != nil {
            playingPrayerName = nil
            return
        }
        #endif
        guard let player else { return }
        player.setVolume(0, fadeDuration: 0.4)
        // Hold the reference so `audioPlayerDidFinishPlaying` (which never fires for a manual stop) can't
        // race this cleanup against a fresh adhan armed in the meantime.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            guard let self, self.player === player else { return }
            player.stop()
            self.player = nil
            self.finishPlayback()
        }
    }

    private func playAdhan(path: String, prayerName: String, moment: String, throughSilentMode: Bool) {
        // Pause in-app audio (Quran) so the adhan isn't talked over; resume it when the adhan finishes.
        // The hook is nil in apps without the Quran module - then there is nothing to pause. Already
        // paused when the Silent Mode probe ran first.
        if !pausedQuranForAdhan, Self.pauseRecitationIfPlaying?() == true {
            pausedQuranForAdhan = true
        }

        do {
            // Decoding the file touches no audio hardware, so the player is made here. It is NOT
            // prepared here: `prepareToPlay()` activates the audio session itself when nothing has yet
            // (AVAudioSession_iOS.mm:978), which on this @MainActor class is exactly the "AVAudioSession
            // Hang Risk" that Xcode flagged on 2026-10-12. It runs in the detached task below, after the
            // explicit activation, so the session work never happens on the main thread.
            let p = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
            p.delegate = self
            p.volume = Self.startingVolume
            // Retire a still-playing previous adhan through a local (the stopAdhan idiom): stop it
            // explicitly, and never let its release run inside the `player = p` write - the shape of
            // the achievement-banner exclusivity crash.
            let old = player
            old?.stop()
            player = p
            hasBegun = false
            owesRecitationAfterInterruption = false
            playingPrayerName = prayerName
            // A dua being read aloud, or a clip of it, ends here rather than sounding under the adhan.
            ArabicSpeech.quietOtherAudio?()
            ArabicSpeech.giveWay()

            // Activating the session configures the audio route and can block the caller for hundreds
            // of milliseconds; on this @MainActor class that is a visible hang, which is what Xcode's
            // "AVAudioSession Hang Risk" warning points at. So the session work runs off the main
            // thread and the adhan starts in its completion, still in the right order (category, then
            // activation, then play) and still on the main actor.
            // On the shared lane, so a deactivation still waiting there cannot land after it.
            AudioSessionLane.queue.async {
                let session = AVAudioSession.sharedInstance()
                do {
                    // .playback ignores Silent Mode; .ambient respects it. Through it for the explicit
                    // opt-in ("Play In-App Adhan in Silent Mode") and for a tap on the Play button.
                    try session.setCategory(throughSilentMode ? .playback : .ambient, mode: .default)
                    try session.setActive(true)
                } catch {
                    // Report it, then still try to play: a failed activation usually means another app
                    // holds the session, and playing silently is better than swallowing the adhan.
                    logger.error("Adhan audio session failed: \(error.localizedDescription)")
                }
                // Preload the buffers here, off the main thread, now that the session is active (and
                // after a failed activation, where it is this call that would have tried again).
                p.prepareToPlay()
                Task { @MainActor [weak self] in
                    guard let self, self.player === p else { return }   // stopped while we activated
                    // `play()` reports whether the sound actually STARTED, and that return used to be
                    // discarded. When it came back false (another app holding the session, a route that
                    // never came up), `playingPrayerName` stayed set from the synchronous write above and
                    // `audioPlayerDidFinishPlaying` never fires for audio that never began - so the banner
                    // sat on screen announcing "ADHAN PLAYING" over silence, with Stop as the only way out
                    // (Abu, 2026-10-08: "adhan not playing even though the banner is here"). A false here
                    // retires the player the same way a finished recording does.
                    guard p.play() else {
                        logger.error("Adhan playback refused to start (session busy or route unavailable)")
                        self.player = nil
                        self.finishPlayback()
                        return
                    }
                    // Spent only now, by a recording that actually began. A start that failed leaves
                    // the moment for a later tap or activation (2026-10-19).
                    self.lastPlayedMoment = moment
                    self.hasBegun = true
                }
            }
        } catch {
            logger.error("Foreground adhan playback failed: \(error.localizedDescription)")
            player = nil
            finishPlayback()
        }
    }

    private func finishPlayback() {
        playingPrayerName = nil
        restoreAfterNotPlaying()
    }

    /// Hands back what an adhan (or a probe that ended in an offer) took: the paused recitation, or
    /// else the audio session.
    private func restoreAfterNotPlaying() {
        if pausedQuranForAdhan {
            pausedQuranForAdhan = false
            Self.resumeRecitation?()
        } else {
            ArabicSpeech.handBackSession()
        }
    }

    /// A call, an alarm or another app took the audio. The adhan ends there: it belongs to its moment, and
    /// half of it minutes later is not an adhan. A recitation it had paused waits for the interruption's end.
    func interruption(_ type: AVAudioSession.InterruptionType, shouldResume: Bool) {
        switch type {
        case .began:
            guard let player else { return }
            player.stop()
            self.player = nil
            owesRecitationAfterInterruption = pausedQuranForAdhan
            pausedQuranForAdhan = false
            playingPrayerName = nil
        case .ended:
            guard owesRecitationAfterInterruption else { return }
            owesRecitationAfterInterruption = false
            if shouldResume { Self.resumeRecitation?() }
        @unknown default:
            break
        }
    }

    /// Back in the app with an adhan that stopped while it was away (one that obeys Silent Mode is silenced
    /// by the lock): it is over, and nothing told this player.
    private func endIfSilenced() {
        guard hasBegun, let player, !player.isPlaying else { return }
        self.player = nil
        finishPlayback()
    }

    /// A recitation is starting, by the listener's own tap: the adhan ends at once, rather than sounding
    /// under it. The session is the recitation's from here, and so is whatever it had paused.
    nonisolated static func giveWay() {
        Task { @MainActor in
            // An adhan still deciding (the half second it asks the Silent Mode switch) gives way too
            // (2026-12-25): it had no player yet, so this left it, and it began a moment later over the
            // recitation the listener had just started, pausing it.
            if shared.inFlightTarget != nil {
                shared.decisionTask?.cancel()
                shared.decisionTask = nil
                shared.inFlightTarget = nil
                shared.pausedQuranForAdhan = false
            }
            guard let player = shared.player else { return }
            player.stop()
            shared.player = nil
            shared.pausedQuranForAdhan = false
            shared.playingPrayerName = nil
        }
    }

    /// The one buzz a silenced phone gives a prayer notification, owed when the in-app player silenced
    /// that notification and then found the phone muted.
    private func buzz() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
    }
}

extension ForegroundAdhanPlayer: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard self.player === player else { return }
            self.player = nil
            self.finishPlayback()
        }
    }
}

#endif
