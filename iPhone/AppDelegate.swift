#if os(iOS)
import BackgroundTasks
import CoreLocation
import SwiftUI
import UIKit
import UserNotifications

class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    #if HAS_ADHAN
    private let taskID = AppIdentifiers.backgroundFetchPrayerTimesTaskIdentifier
    #endif
    #if HAS_QURAN
    private let reciterDownloadsSessionID = AppIdentifiers.reciterDownloadsBackgroundSessionIdentifier
    #endif
    
    #if HAS_QURAN
    // Connects iOS background URL session wakeups to the reciter download manager.
    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        guard identifier == reciterDownloadsSessionID else {
            completionHandler()
            return
        }

        ReciterDownloadManager.shared.backgroundSessionCompletionHandler(completionHandler)
    }
    #endif

    /// Edit > Search (⌘F), where the system keeps its Find. That one opens a find bar no page here has,
    /// and when it is in the menu it already holds ⌘F by the time `AppCommands` is read (a second item
    /// with the same keys is dropped), so this one item is built here and the rest of the menus there.
    override func buildMenu(with builder: UIMenuBuilder) {
        super.buildMenu(with: builder)
        guard builder.system == .main else { return }
        let search = UIMenu(options: .displayInline, children: [
            UIKeyCommand(
                title: String(localized: "Search"),
                action: #selector(UIApplication.searchThisPage(_:)),
                input: "f",
                modifierFlags: .command
            )
        ])
        if builder.menu(for: .find) != nil {
            builder.replace(menu: .find, with: search)
        } else {
            builder.insertSibling(search, afterMenu: .standardEdit)
        }
    }

    // Performs startup setup: registers background refresh, schedules first refresh, and notification delegate.
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        LaunchClock.rebaseIfPrewarmed()
        LaunchClock.mark("app delegate: did finish launching")
        // iPad: two Dynamic Type changes inside a second hang UIKit's floating tab bar for good
        // (DynamicTypeCoalescer.swift); the windows follow a managed, settled copy of the category.
        DynamicTypeCoalescer.install()
        // The review prompt (AppReview.swift) asks only when the app itself is on screen with nothing
        // over it: not under the launch cover, the splash or About You (the LIVE reveal mirror;
        // `AppReveal`'s note says why an environment read cannot do this), and not on top of a sheet,
        // an alert or a share sheet, and not while someone is typing. A good moment that lands while
        // one of those is in the way is kept for ten minutes, and the next pause asks.
        KeyboardPresence.install()
        // Where the finger last was, so a question stands there (RemovalConfirmation.swift).
        LastTouch.install()
        DailyTurnFollowers.install()
        AppReviewManager.shared.isInterfaceReady = {
            AppReveal.revealed && !ModalPresence.isPresenting && !KeyboardPresence.isUp
        }
        #if HAS_ADHAN
        // The tracker widgets draw from a mirror of the tracker in the App Group; from here on every
        // tracker write refreshes it, and whatever a widget marked while the app was away is taken in.
        TrackerWidgetBridge.install()
        registerBackgroundRefreshTask()
        // The two `BGTaskScheduler.submit`s are synchronous XPC round trips: off the first-paint path.
        // Every backgrounding re-arms them (below); the first arm waits for the launch cover to lift.
        Task { @MainActor in
            await AppReveal.waitUntilRevealed()
            self.scheduleBackgroundRefreshes()
            // (The reminders' launch pass, the Sunnah presets and the extra kinds together, runs
            // from MainTabView's post-reveal schedule at +1.5 s: `ReminderScheduler.rearmAfterLaunch`.)
        }
        #endif
        UNUserNotificationCenter.current().delegate = self
        #if HAS_QURAN
        #if HAS_ADHAN
        // Registered with the prayers' own, just below and on every scheduling pass: each registration replaces the last.
        Settings.otherNotificationCategories = QuranPlannerReminder.categories
        #else
        UNUserNotificationCenter.current().setNotificationCategories(QuranPlannerReminder.categories)
        #endif
        #endif

        #if HAS_ADHAN
        // The selected adhan's notification cuts live in Library/Sounds, rendered from the bundled
        // recording (AdhanClipStore). Start that now so the launch's scheduling pass, which runs a few
        // seconds later, finds them; if they land after it, only the notification schedule reruns with
        // the real sound (the prayer times themselves do not depend on which caf a request carries).
        AdhanClipStore.ensureClips(for: Settings.shared.adhanNotificationSound) { rendered in
            if rendered { Settings.shared.scheduleNotifications(deferred: true) }
        }

        // Re-arm the background refreshes every time the app is backgrounded - via the NOTIFICATION,
        // not the legacy `applicationDidEnterBackground` delegate method: this is a scene-based
        // (SwiftUI-lifecycle) app, so UIKit never calls that method and the old re-arm was dead code.
        // Launch-time scheduling alone left a single far-future request that the system routinely
        // dropped - the "background refresh never runs" bug.
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
        ) { _ in
            self.scheduleBackgroundRefreshes()
        }

        // The "Did you pray X?" buttons every prayer notification carries (see
        // `Settings.prayerNotificationCategories`; each scheduling pass registers them again, since
        // the titles carry the user's own prayer spellings).
        UNUserNotificationCenter.current().setNotificationCategories(Settings.shared.prayerNotificationCategories())
        // A time-zone change (landing after a flight, DST) invalidates every scheduled prayer trigger:
        // the times must be recomputed and the whole schedule rebuilt for the new zone immediately, not
        // whenever the next fetch happens to run - stale triggers are how a "Dhuhr/Asr" adhan sounds at
        // night. The triggers are also zone-pinned (see `makePrayerNotificationRequest`), so even before
        // this fires nothing drifts to a wrong wall-clock moment.
        NotificationCenter.default.addObserver(
            forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main
        ) { _ in
            Settings.shared.fetchPrayerTimes(force: true)
        }
        #if DEBUG
        PrayerNotificationPrompt.handleLaunchArguments()
        #endif
        #if targetEnvironment(simulator)
        // A simulator still holding adhans that would sound through the Mac is rebuilt quiet now,
        // whatever tab this launch lands on (`Settings.simulatorScheduleIsStale`). The fetch that
        // would otherwise notice waits for the Adhan tab to appear.
        if Settings.simulatorScheduleIsStale {
            DispatchQueue.main.async { Settings.shared.fetchPrayerTimes() }
        }
        #endif
        #endif
        return true
    }


    // Shows in-app notifications as banner + sound when a notification arrives in foreground, and keeps
    // them in Notification Center (.list) so a missed banner isn't lost.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // "You stopped at …, continue?" asks the reader back into the app. With the app already
        // open it came down over the very page being read (2026-12-25): shown nowhere then, since
        // it is answered. The identifiers are `ExtraRemindersStore.lastReadPrefix` and
        // `hadithLastReadPrefix`, spelled out because that file is the phone app's alone.
        let presentedID = notification.request.identifier
        if presentedID.hasPrefix("LastReadNudge-") || presentedID.hasPrefix("HadithLastReadNudge-") {
            completionHandler([])
            return
        }
        #if HAS_ADHAN
        // An adhan (or any prayer alert) belongs to its MOMENT. The system can deliver scheduled local
        // notifications late while the app is open (a suspended runloop, Mac/Catalyst, a slept device) -
        // if this delivery is well past the instant it was scheduled for, keep it silently in the list
        // instead of blaring a full adhan at some unrelated time of day.
        if let intended = notification.request.content.userInfo[Settings.intendedFireDateUserInfoKey] as? TimeInterval,
           Date().timeIntervalSince1970 - intended > 180 {
            completionHandler([.list])
            return
        }
        // The in-app player is sounding this adhan itself (its timer is armed for this very
        // notification, or has just fired): show the banner, but never a second adhan under the first.
        if ForegroundAdhanPlayer.shared.soundsInApp(notificationID: notification.request.identifier) {
            completionHandler([.banner, .list])
            return
        }
        #endif
        completionHandler([.banner, .list, .sound])
    }

    // Handles prayer-notification responses. A nag's "Yes" actions mark the tracker and cancel the
    // rest of that cascade straight from the lock screen; a plain tap on ANY prayer notification (the
    // adhan, a pre-notification, a nag) opens the app and raises "Did you pray X?" there
    // (`PrayerNotificationPrompt`, below).
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier { UsageLog.arrived(by: .notification) }
        #if HAS_HADITH
        // A reminder that opens the hadith (one of the reader's own, or the hadith nudge): the Hadith
        // tab, the day's hadith, the spot last read, a collection or one hadith (`HadithReminderTarget`).
        if let encoded = response.notification.request.content.userInfo[ExtraRemindersStore.hadithTargetUserInfoKey] as? String,
           let target = HadithReminderTarget(encoded: encoded) {
            DispatchQueue.main.async { AppLinkRouter.closeWhatIsOpen(); target.open() }
            completionHandler()
            return
        }
        #endif
        #if HAS_QURAN
        // The Quran Planner's two buttons, answered without opening the app. A tap on the notification itself opens the
        // planner, by the target it carries (just below).
        if response.actionIdentifier == QuranPlannerReminder.doneAction {
            let done = OnceOnly(completionHandler), info = response.notification.request.content.userInfo
            Task { @MainActor in
                await QuranPlannerReminder.markDone(info)
                done.run()
            }
            return
        }
        if response.actionIdentifier == QuranPlannerReminder.laterAction {
            QuranPlannerReminder.remindLater(response.notification.request.content)
            completionHandler()
            return
        }
        // A Sunnah reminder: open the Quran where the reminder points (`SunnahReminderStore`). The
        // target is parked on `AppNavigation`; the tab view and the Quran tab take it from there.
        if let encoded = response.notification.request.content.userInfo[SunnahReminderStore.targetUserInfoKey] as? String,
           let target = QuranOpenTarget(encoded: encoded) {
            DispatchQueue.main.async { AppLinkRouter.closeWhatIsOpen(); AppNavigation.shared.open(target) }
            completionHandler()
            return
        }
        // A reminder that carried no place to open, so a tap on one opened whatever screen the app had
        // been left on (2026-12-25): a dua or a dhikr opens that list on the Islam tab.
        let reminderID = response.notification.request.identifier
        if reminderID.hasPrefix(ExtraRemindersStore.duaPrefix) {
            let isDhikr = response.notification.request.content.title == String(localized: "A dhikr from the Sunnah")
            DispatchQueue.main.async { AppLinkRouter.closeWhatIsOpen(); AppNavigation.shared.openIslam(isDhikr ? .adhkar : .duas) }
            completionHandler()
            return
        }
        #endif
        #if HAS_ADHAN
        let request = response.notification.request
        // "Traveling Mode On": open the Adhan tab, where its card is waiting with the two answers
        // and, the first time, the explanation. From any other tab the card never came up at all.
        // Flight Mode's banners the same: what they speak of is a card on the Adhan tab. And "Calculation
        // Method Updated": the times it changed are on that tab; with no route of its own a tap on it
        // opened whatever screen the app had been left on (2026-12-25).
        if [Settings.travelingNotificationId, Settings.flightNotificationId, Settings.flightLandingNotificationId,
            Settings.calculationNotificationId].contains(request.identifier) {
            DispatchQueue.main.async { AppLinkRouter.closeWhatIsOpen(); AppNavigation.shared.openAdhan(.tab) }
            completionHandler()
            return
        }
        // The two buttons after the answers: they need no prayer resolved, only the Adhan tab.
        switch response.actionIdentifier {
        case Settings.pauseTodayActionIdentifier:
            DispatchQueue.main.async { AppLinkRouter.closeWhatIsOpen(); AppNavigation.shared.openAdhan(.pauseNotifications) }
            completionHandler()
            return
        case Settings.notificationSettingsActionIdentifier:
            DispatchQueue.main.async { AppLinkRouter.closeWhatIsOpen(); AppNavigation.shared.openAdhan(.notificationSettings) }
            completionHandler()
            return
        default:
            break
        }
        guard let moment = Settings.tappedPrayerNotification(from: request, deliveredAt: response.notification.date) else {
            completionHandler()
            return
        }

        let actionIdentifier = response.actionIdentifier
        DispatchQueue.main.async {
            let settings = Settings.shared
            // A nag action can COLD-LAUNCH the app in the background (no scene, no .onAppear fetch),
            // leaving `prayers` holding yesterday's snapshot, and silencing the answered cascade walks
            // that snapshot. Refresh first; when it is already today's, this is a no-op. (The question
            // itself resolves against the notification's own day, not this snapshot: un-refreshed, a
            // 5 AM "did you pray Isha?" once marked TODAY instead of yesterday.)
            settings.fetchPrayerTimes()
            switch actionIdentifier {
            case Settings.nagActionMarkPrayedIdentifier, Settings.nagActionMarkPrayedLateIdentifier:
                // Which buttons this notification has was settled when it was scheduled (see
                // `makePrayerNotificationRequest`): a category's buttons are fixed, so they cannot
                // follow the window closing the way the in-app question does. The answer is
                // recorded as given.
                if let question = settings.prayerQuestion(for: moment) {
                    let late = actionIdentifier == Settings.nagActionMarkPrayedLateIdentifier
                    settings.answer(question, mark: late ? .late : .onTime, from: moment)
                    // The widgets hear of it now, not in the usual 0.4 seconds (2026-12-25): a button on
                    // a notification wakes the app out of sight, iOS may put it back to sleep the moment
                    // the handler below is called, and the tracker widget went on asking about a prayer
                    // already answered until the app was next opened.
                    TrackerWidgetBridge.publishNow()
                    // A miss the Qada count took in, answered here, is settled there too, as a mark
                    // made in the tracker itself is (`recordTrackerMark`, 2026-12-25).
                    MainActor.assumeIsolated { settings.settleQadaMisses(on: question.trackerDay) }
                    // The reminders still asking about this prayer are taken down by the scheduling
                    // pass the answer queued, a third of a second from now, and iOS may put the app
                    // back to sleep the moment the handler is called: called at once, it left the
                    // next reminder of the cascade to ring after the answer (2026-12-25). So the
                    // handler waits for that pass, and for four seconds at most.
                    if settings.naggingMode {
                        let done = OnceOnly(completionHandler)
                        settings.scheduleNotifications(deferred: true) { done.run() }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { done.run() }
                        return
                    }
                }
            case UNNotificationDefaultActionIdentifier:
                PrayerNotificationPrompt.ask(about: moment)
            default:
                break
            }
            completionHandler()
        }
        #else
        completionHandler()
        #endif
    }

    #if HAS_ADHAN
    // Registers both background task handlers: the opportunistic app refresh and its overnight
    // BGProcessingTask twin. Both run the same refresh; they differ only in when the system grants them
    // time (short daytime windows vs. the nightly maintenance window that lines up with pre-Fajr).
    private func registerBackgroundRefreshTask() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskID, using: nil) { task in
            self.handleAppRefresh(task: task)
        }
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: AppIdentifiers.backgroundProcessingRefreshTaskIdentifier, using: nil
        ) { task in
            self.handleAppRefresh(task: task)
        }
    }

    // Submits both pending requests. Safe to call repeatedly - a submit replaces any pending request
    // with the same identifier.
    private func scheduleBackgroundRefreshes() {
        // The app refresh asks for the pre-Fajr target but never more than 4 hours out: iOS routinely
        // drops a lone request ~20 hours in the future, and each run re-arms the next one anyway - so
        // through the day this yields a few opportunistic refreshes (fresh widgets, the traveling-mode
        // check) and the last one lands near Fajr.
        let refresh = BGAppRefreshTaskRequest(identifier: taskID)
        refresh.earliestBeginDate = min(nextRunDate(), Date().addingTimeInterval(4 * 60 * 60))
        submit(refresh, label: "BGAppRefresh")

        // The processing request keeps the true pre-Fajr target: processing tasks run in the system's
        // nightly maintenance window, which is the slot that actually matches it. Network required -
        // the refresh geocodes and fetches.
        let processing = BGProcessingTaskRequest(identifier: AppIdentifiers.backgroundProcessingRefreshTaskIdentifier)
        processing.earliestBeginDate = nextRunDate()
        processing.requiresNetworkConnectivity = true
        processing.requiresExternalPower = false
        submit(processing, label: "BGProcessing")
    }

    private func submit(_ request: BGTaskRequest, label: String) {
        if let date = request.earliestBeginDate {
            logger.debug("🔧 Scheduling \(label), earliest begin date: \(date.formatted())")
        }
        do {
            try BGTaskScheduler.shared.submit(request)
            logger.debug("✅ \(label) submitted")
        } catch {
            // Expected on the Simulator (background tasks are unsupported there) - harmless.
            logger.error("❌ \(label) submit failed: \(error.localizedDescription)")
        }
    }

    // Calculates the next refresh time (before the coming Fajr, with a minimum lead time).
    private func nextRunDate() -> Date {
        guard let fajr = nextFajrTime else {
            return Date().addingTimeInterval(24 * 60 * 60)
        }
        return Self.refreshDate(beforeFajr: fajr, now: Date())
    }

    /// `offsetMins` before the next Fajr that is still at least a quarter of an hour further off than that.
    /// Tonight's, when it is past midnight and still ahead: this always took tomorrow's until 2026-12-25, so
    /// the app being put away at 1 AM moved the refresh meant for that night to the next one.
    static func refreshDate(beforeFajr fajr: Date, now: Date, offsetMins: Double = 35, calendar: Calendar = .current) -> Date {
        let minimum = now.addingTimeInterval(15 * 60)
        let parts = calendar.dateComponents([.hour, .minute, .second], from: fajr)
        for daysAhead in 0 ... 1 {
            guard let day = calendar.date(byAdding: .day, value: daysAhead, to: now),
                  let time = calendar.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0,
                                           second: parts.second ?? 0, of: day) else { continue }
            let target = time.addingTimeInterval(-offsetMins * 60)
            if target >= minimum { return target }
        }
        return minimum
    }

    // Reads the earliest prayer time from saved prayer data (used as Fajr anchor).
    private var nextFajrTime: Date? {
        Settings.shared.prayers?
            .prayers
            .sorted(by: { $0.time < $1.time })
            .first?
            .time
    }

    /// The launch pass of the reminders, without a launch. The Quran first: a nudge names the surah last read,
    /// and is not queued at all when its name is not there.
    @MainActor
    private static func renewReminders() async {
        #if HAS_QURAN
        QuranPlannerReminder.rearmIfKept()
        guard ExtraRemindersStore.shared.anythingOn else { return }
        QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        await ReminderScheduler.rearmAfterLaunch()
        #endif
    }

    // Executes when either background task fires: re-schedules both, handles expiration, and refreshes
    // prayer times (with a fresh location fix when authorized - see below).
    private func handleAppRefresh(task: BGTask) {
        logger.debug("🚀 Background refresh fired (\(task.identifier))")

        // `setTaskCompleted` must be called exactly once. The expiration handler and the fetch completion
        // can race (e.g. the fetch finishes just as the task expires), so gate it behind a lock + flag.
        let completionLock = NSLock()
        var didComplete = false
        func complete(_ success: Bool) {
            completionLock.lock()
            defer { completionLock.unlock() }
            guard !didComplete else { return }
            didComplete = true
            task.setTaskCompleted(success: success)
        }

        task.expirationHandler = {
            logger.error("⏰ BG task expired before finishing")
            complete(false)
        }

        // BGTaskScheduler invokes this handler on ITS queue (registered with `using: nil`), but
        // everything below touches main-confined state - `Settings.shared.prayers` (read by
        // `nextFajrTime` inside `scheduleBackgroundRefreshes`), the location manager created and
        // delegated on main. Hop once; the expiration handler is installed before the hop.
        DispatchQueue.main.async {
            self.scheduleBackgroundRefreshes()
            // The fasting countdown ends past its deadline here too: it ran on foreground only, so after
            // iftar or Fajr the card sat at 0:00 on the Lock Screen for hours (Quality Guide P7).
            FastingActivityController.refresh()
            // A refresh computed against the stored location faithfully rebuilds widgets for the city you
            // LEFT and feeds the traveling-mode check coordinates from before the trip. Ask for one fresh
            // fix first: its delegate callback commits the move, and that commit re-fetches prayer times,
            // reschedules notifications and reloads widgets on its own. The fetch below still runs
            // immediately with the stored location, so the task succeeds even when no fix arrives.
            let requestedLocationFix = Settings.locationManager.authorizationStatus == .authorizedAlways
            if requestedLocationFix {
                Settings.locationManager.requestLocation()
            }

            let started = Date()
            Settings.shared.fetchPrayerTimes {
                logger.debug("🎉 BG task completed, prayer times refreshed")
                Task { @MainActor in
                    // The duas and nudges are single alerts, queued a few days ahead at most, and only an
                    // opened app queued more: left closed, they ran out within two days (2026-12-25).
                    await Self.renewReminders()
                    // Hold the task open a beat so the one-shot fix - and the commit/fetch/reload chain it
                    // triggers - can land before iOS suspends the process. BGAppRefresh allows ~30 s; the
                    // expiration handler still completes us if the system calls time first.
                    let left = 12 - Date().timeIntervalSince(started)
                    if requestedLocationFix, left > 0 { try? await Task.sleep(nanoseconds: UInt64(left * 1_000_000_000)) }
                    complete(true)
                }
            }
        }
    }
    #endif

    #if DEBUG
    /// `-forceLandscape` / `-forcePortrait`: pins the whole app to one orientation for the run.
    ///
    /// The headless route into landscape. `requestGeometryUpdate` is a REQUEST: it only resolves to a
    /// rotation the scene's supported set already allows AND the shell agrees to, and on a simulator
    /// booted without Simulator.app (Xcode 27 ships no GUI simulator here) nothing ever agrees - the
    /// call reports no error and the band stays portrait, so `-rotateScript` silently rotates nothing.
    /// Narrowing the SUPPORTED set is not a request: UIKit has nowhere else to put the interface, so
    /// the scene comes up landscape on the first frame and every size class, safe area and band is the
    /// real one. That is what the padding/list/perf work in landscape has to be measured against.
    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-forceLandscape") { return .landscape }
        if args.contains("-forcePortrait") { return .portrait }
        return window?.traitCollection.userInterfaceIdiom == .pad ? .all : .allButUpsideDown
    }
    #endif
}

/// Runs a completion handler once, whichever of its callers arrives first; the rest find it spent.
/// Main thread only (a notification response's handler and the two things it waits on).
private final class OnceOnly: @unchecked Sendable {
    private var handler: (() -> Void)?
    init(_ handler: @escaping () -> Void) { self.handler = handler }
    func run() {
        let handler = self.handler
        self.handler = nil
        handler?()
    }
}

#if HAS_ADHAN
// MARK: - "Did you pray X?" after a notification tap

/// The question a tapped prayer notification raises once the app is open (Abu, 2026-09-20: "always
/// show the did you pray X confirmation dialog if one clicks on a prayer notification").
///
/// Presented UIKit-side on the topmost view controller, the `RemovalConfirmation` route, instead of
/// a `.confirmationDialog` on the tab view, which is what it used to be. That one could only ask
/// when nothing else was presented: SwiftUI drops a root-level dialog while any sheet is up, so a
/// tap that reopened the app on an open sheet asked nothing. It also came up over the launch
/// screen on a cold start, and on iOS 26 it was anchored to the whole tab view as a popover, which
/// has no Cancel button. It lived in the per-app root as well, which the sibling apps never merge.
@MainActor
enum PrayerNotificationPrompt {
    private static var waiting: Task<Void, Never>?
    private static weak var presented: UIAlertController?

    static func ask(about moment: Settings.PrayerNotificationMoment) {
        waiting?.cancel()
        waiting = Task { @MainActor in
            // A tap that cold-starts the app lands here while the launch screen is still up. The
            // reveal flips at the START of the cover's 0.5 s fade, so a launch waits that out too:
            // the question arrives on the app, never over the launch screen.
            let launching = !AppReveal.revealed
            await AppReveal.waitUntilRevealed()
            if launching { try? await Task.sleep(nanoseconds: 700_000_000) }

            // Then until the screen can take it: the scene is still inactive for a beat after a tap
            // foregrounds the app, and another alert (the traveling-mode dialog at launch) has to be
            // answered first. A minute, then the tap is old news.
            for _ in 0..<200 {
                guard !Task.isCancelled else { return }
                if present(moment) { return }
                try? await Task.sleep(nanoseconds: 300_000_000)
            }
        }
    }

    /// False while the screen cannot take a presentation yet; true once the question is up, or once
    /// it turns out there is nothing to ask.
    private static func present(_ moment: Settings.PrayerNotificationMoment) -> Bool {
        // A second tap while the first question is still up replaces it.
        if let presented, presented.presentingViewController != nil {
            presented.dismiss(animated: false)
            return false
        }
        guard UIApplication.shared.applicationState == .active,
              let top = topmostViewController(),
              !(top is UIAlertController),
              top.transitionCoordinator == nil, !top.isBeingPresented, !top.isBeingDismissed
        else { return false }

        // Resolved now, not at the tap: a launch takes seconds, and whether "late" is an answer
        // depends on the moment the question is actually read.
        let settings = Settings.shared
        guard let question = settings.prayerQuestion(for: moment), settings.isUnanswered(question) else {
            #if DEBUG
            print("PRAYER TAP \(moment.name)-\(moment.minutesBefore): nothing to ask")
            #endif
            return true
        }
        let offersLate = question.allowsLateAnswer()
        #if DEBUG
        print("PRAYER TAP \(moment.name)-\(moment.minutesBefore): asks \(question.prayerName) on \(question.trackerDay.formatted(date: .numeric, time: .omitted)), window ends \(question.windowEnd?.formatted(date: .omitted, time: .shortened) ?? "unknown"), late offered \(offersLate)")
        #endif

        // The same sheet on every device, and Dismiss is always there (Abu, 2026-09-20): see `question`.
        let alert = UIAlertController.question(
            title: questionTitle(for: question),
            message: settings.naggingMode
                ? String(localized: "Answering yes marks it in the prayer tracker and stops the remaining reminders.")
                : String(localized: "Answering yes marks it in the prayer tracker."),
            over: top
        )
        func answer(_ mark: PrayerMark) -> (UIAlertAction) -> Void {
            { _ in
                settings.hapticFeedback()
                settings.answer(question, mark: mark, from: moment)
                // The same moment for the review prompt as a mark made in the tracker itself
                // (`noteReviewMoment`, PrayerTrackerView.swift).
                settings.noteReviewMoment(for: mark, on: question.trackerDay)
                // And the same settling of a miss the Qada count took in (2026-12-25).
                settings.settleQadaMisses(on: question.trackerDay)
            }
        }
        // "Late" only once the prayer's window has closed. Until then a prayer that was prayed was
        // prayed on time, so there is one yes and it does not need the qualifier.
        alert.addAction(UIAlertAction(title: offersLate ? String(localized: "Yes, on time") : String(localized: "Yes, I prayed it"), style: .default, handler: answer(.onTime)))
        if offersLate {
            alert.addAction(UIAlertAction(title: String(localized: "Yes, but late"), style: .default, handler: answer(.late)))
        }
        alert.addWayOut(String(localized: "Dismiss"))

        top.present(alert, animated: true)
        presented = alert
        return true
    }

    /// "Did you pray Asr?" for the prayer's most recent instance; "... yesterday?", "... on Thursday?" or
    /// "... on Sep 12?" for a notification tapped after a later one began, so an old notification in
    /// Notification Center asks about (and marks) the day it was for instead of passing as today's.
    /// Whole sentences, so a translation can order the day and the prayer its own way.
    private static func questionTitle(for question: Settings.PrayerQuestion, now: Date = Date()) -> String {
        let name = question.displayName
        // The next instance begins a day later, give or take the minutes prayer times drift.
        guard now.timeIntervalSince(question.prayerTime) > 23.5 * 3600 else { return String(localized: "Did you pray \(name)?") }
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: question.trackerDay), to: calendar.startOfDay(for: now)
        ).day ?? 0
        let formatter = DateFormatter()
        switch days {
        case ...1:
            return String(localized: "Did you pray \(name) yesterday?")
        case 2...6:
            formatter.dateFormat = "EEEE"
        default:
            formatter.setLocalizedDateFormatFromTemplate("MMMd")
        }
        return String(localized: "Did you pray \(name) on \(formatter.string(from: question.trackerDay))?")
    }

    #if DEBUG
    /// "-simulatePrayerTap Asr:30": what tapping the "30m until Asr" notification does ("Asr:0" is
    /// the at-time one), with the time read off today's list; a third field offsets the day
    /// ("Asr:30:-1" is yesterday's). Runs from launch, like a tap that cold-starts the app, so the
    /// launch-cover wait is exercised too. The resolved question is printed ("PRAYER TAP ...").
    static func handleLaunchArguments() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-simulatePrayerTap"), arguments.indices.contains(index + 1) else { return }
        let fields = arguments[index + 1].split(separator: ":").map(String.init)
        guard fields.count >= 2, let minutes = Int(fields[1]) else { return }
        let settings = Settings.shared
        guard let day = Calendar.current.date(byAdding: .day, value: fields.count > 2 ? Int(fields[2]) ?? 0 : 0, to: Date()),
              let here = settings.currentLocation else {
            print("PRAYER TAP \(arguments[index + 1]): no location")
            return
        }
        let listed = (settings.getPrayerTimes(for: day) ?? [])
            + settings.optionalPrayers(for: day, at: here, duha: true, islamicMidnight: true, lastThird: true)
        guard let prayer = listed.first(where: { $0.nameTransliteration == fields[0] }) else {
            print("PRAYER TAP \(arguments[index + 1]): no such time in \(listed.map(\.nameTransliteration))")
            return
        }
        // Through the same door as a real tap: a request carrying the identifier and userInfo the
        // scheduler writes, read back by the parser, so a change to either shows up here.
        let fired = prayer.time.addingTimeInterval(-Double(minutes) * 60)
        let stamp = Calendar.current.dateComponents([.year, .month, .day], from: fired)
        let content = UNMutableNotificationContent()
        content.userInfo[Settings.intendedFireDateUserInfoKey] = fired.timeIntervalSince1970
        let request = UNNotificationRequest(
            identifier: "\(fields[0])-\(minutes)-\(stamp.year ?? 0)-\(stamp.month ?? 0)-\(stamp.day ?? 0)"
                + Settings.notificationContentSignature(settings),
            content: content,
            trigger: nil
        )
        guard let moment = Settings.tappedPrayerNotification(from: request, deliveredAt: fired) else {
            print("PRAYER TAP \(request.identifier): not read as a prayer notification")
            return
        }
        ask(about: moment)
    }
    #endif
}
#endif
#endif
