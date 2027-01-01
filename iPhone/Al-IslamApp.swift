import SwiftUI
import WidgetKit

@main
struct AlIslamApp: App {
    // Plain references, NOT `@StateObject`: the root used to observe all four stores, so every publish
    // of any of them - each of Settings' ~236 fields, every QuranPlayer progress tick, every step of the
    // Quran load pipeline - re-evaluated this body, the window, the tab host and all five mounted tab
    // roots. The stores are still handed down as environment objects for the views that want them;
    // what the root itself reads (accent, color scheme, first launch) comes from `RootAppearance`,
    // which publishes only when one of those changes.
    /// Before everything, so before any store is read: a run started while the phone has not been
    /// unlocked since it was switched on ends here (`LockedStores`, AppLifecycle.swift).
    private let lockedStoresGuard: Void = LockedStores.leaveIfLocked()
    /// Before the first text is asked for, which settles this run's language.
    private let retiredTableMoved: Void = AppLanguage.retiredTableMoved
    /// Declared next so it starts next: stored properties are initialized in this order, and
    /// `Settings.shared` below already asks for a string. The interface's strings table is read on a
    /// background thread while the stores come up (`StringsTablePrewarm`).
    private let stringsTablePrewarm: Void = StringsTablePrewarm.start()
    private let settings = Settings.shared
    private let quranData = QuranData.shared
    private let quranPlayer = QuranPlayer.shared
    private let namesData = NamesViewModel.shared
    @ObservedObject private var appearance = RootAppearance.shared

    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    @State private var isLaunching = true
    #if DEBUG
    @State private var droppedWindows = 0
    #endif
    // Keeps the splash mounted through its fade-out (see `rootContent`).
    @State private var splashPresented = false
    // The same for the About You question, which follows the splash (or, for everyone who already
    // had the app, follows the launch screen directly).
    @State private var aboutYouPresented = false
    @State private var cloudOfferPresented = false
    /// True once this launch has shown the splash: About You then knows it is talking to a new
    /// install, the only reader whose suggested settings it may switch on ahead of time.
    @State private var sawSplashThisLaunch = false

    init() {
        LaunchClock.mark("app init")
        #if DEBUG
        LaunchClock.installStallWatch()
        #endif
        // For a Transliteration Marks choice that came from iCloud, the Watch or a reset while the app was closed.
        AppLanguage.applyMarksChoice()
        // Activate WatchConnectivity so settings sync (and watch app-installed detection) work both ways.
        _ = WatchConnectivityManager.shared

        // The daily corpora (Reminder of the Day, Word of the Day: 20 + 16 KB of xz, a few ms of parse
        // off-main) start now, before the under-cover tab walk builds the Islam and Quran roots that
        // read them, so neither root ever parses on the main thread (Tilawa Guide, Phase 1 step 1).
        DailyReminderStore.shared.prewarm()
        WordOfDayStore.prewarm()
        // What only one tab uses waits for that tab (the post-reveal schedule, below).
        TabVisits.isReported = true
        // The tips catalogue as well: the Settings tab's card strip reads it in its first body, and
        // building it there was half of that tab's first build (`TipCatalog.prewarm`).
        TipCatalog.prewarm()

        if #unavailable(iOS 26.0) {
            // Pre-Liquid-Glass, a scroll view resting at its bottom edge flips the tab bar to its
            // scroll-edge appearance - which iOS leaves fully TRANSPARENT by default, so list content
            // (the Adhan date footer, the Quran rows) collided bare with the tab icons (user report:
            // "the bottom is transparent"). Pin the standard blurred bar in that state too. iOS 26's
            // Liquid Glass bar handles its own legibility and must not be overridden.
            let bottomEdge = UITabBarAppearance()
            bottomEdge.configureWithDefaultBackground()
            UITabBar.appearance().scrollEdgeAppearance = bottomEdge
        }
    }

    private enum RootStage: Equatable {
        case launch
        case splash
        /// "Which describes you best?" (AboutYouView.swift). A stage rather than a sheet so that every
        /// launch prompt (location, traveling mode, the review card, a tapped notification's
        /// question) waits behind it instead of racing it: `appRevealed` is false until `.main`.
        case aboutYou
        /// "Save your progress to iCloud?" (CloudBackupViews.swift), once, after About You.
        case cloudOffer
        case main
    }

    private var rootStage: RootStage {
        if isLaunching {
            return .launch
        }
        if appearance.firstLaunch || appearance.replayingWelcome { return .splash }
        if appearance.needsAboutYou { return .aboutYou }
        return appearance.needsCloudOffer ? .cloudOffer : .main
    }

    private var rootTransitionAnimation: Animation {
        .easeInOut(duration: 0.5)
    }

    var body: some Scene {
        WindowGroup {
            rootContent
                // Every system font in the app is SF Rounded. Views that render a bundled Arabic face opt back
                // out with `arabicFontDesign(custom:)` - see the note in `Globals.swift`.
                .appFontDesign()
                // iPad and Mac read one Dynamic Type step larger (see `regularIdiomTypeBoost`).
                .regularIdiomTypeBoost()
                // Every Toggle in the app breathes: the standard switch with 2pt of vertical padding
                // (user rule), applied once here so no individual row can forget it.
                .toggleStyle(PaddedSwitchToggleStyle())
                .environmentObject(settings)
                .environmentObject(quranData)
                .environmentObject(quranPlayer)
                .environmentObject(namesData)
                // Accent, tint, preferred color scheme and the `AppearanceEnvironment` every shared
                // chrome modifier reads - one live snapshot instead of ~400 per-view Settings subscribers.
                .appearanceEnvironment()
                // Light or Dark on the window, so the phone's clock follows the page in front.
                .windowAppearance()
                // Starts the review prompt's tracking (AppReview.swift). When it may ask is decided
                // by the moments the screens report and by `isInterfaceReady` (AppDelegate.swift).
                .appReviewPrompt()
                // A newer version on the App Store is offered when the app opens (AppUpdateCheck.swift);
                // it waits for the reveal and for the screen to be free, like the review ask above.
                .appUpdatePrompt()
                // What changed, the first time the app opens after an update (WhatsNew.swift). It goes
                // before the update dialog and the review ask, which wait while it is up.
                .whatsNewPrompt()
                // Set ABOVE (outside) the two modifiers above too: the copy inside `rootContent` sits
                // BELOW them in the tree, and environment only flows down, so an
                // `@Environment(\.appRevealed)` read up here would see the key's default (true). (The
                // review ask reads the live `AppReveal` mirror now, not the environment.)
                .environment(\.appRevealed, rootStage == .main)
                // The menu bar's Help & Tips and What's New (AppCommands.swift; iPad and Mac).
                .appCommandSheets()
                // Watches the stores the badges are thresholds on. The banner itself is NOT hosted
                // here - it lives in its own window above the app (see `AchievementBannerPresenter`)
                // so it can still be seen when the thing that earned it happened inside a sheet.
                .achievementTracking()
                // The same shape for the playing adhan: its banner is its own window too, so the
                // recording can be stopped from any tab and from on top of any sheet.
                .adhanBannerHost()
                // No `.onAppear { settings.fetchPrayerTimes() }` here: `AdhanView.onAppear` runs the launch
                // fetch a frame later (it is the initial tab), so this was a second full recompute on
                // the first-paint path.
                //.statusBarHidden()
        }
        // No `.onChange` refreshes for settings here: each setting's own didSet performs its side
        // effects (`accentColor` and `hijriOffset` repaint widgets from Settings; `prayerCalculation`,
        // `travelingMode`, and `hanafiMadhab` recompute on every write path already - a blanket refresh
        // here would run a SECOND full forced fetch per flip and re-run the automatic detection with
        // checks ON right after the change, the exact override/spam bug the old one-shot flags papered
        // over). Phase transitions delegate to the one place that orchestrates them.
        .onChange(of: scenePhase) { phase in
            AppLifecycle.scenePhaseChanged(to: phase)
        }
        // The menu bar and its keys, on an iPad and the Mac.
        .commands { AppCommands() }
    }

    @ViewBuilder
    private var rootContent: some View {
        ZStack {
            // Keep the tabs mounted from the very first frame - even while the launch/splash screen still covers
            // the screen - so the Quran tab can realize its (heavy) view tree behind that cover instead of on
            // the first visible tap. Al-Quran never lags here because Quran is its default tab and realizes
            // under the splash; mounting early gives Al-Islam the same head start while still landing the user
            // on the Adhan tab (see `MainTabView`, which sits on Quran while covered then flips to Adhan on
            // reveal). The launch/splash screens overlay on top and fade out to reveal it.
            MainTabView(isCovered: rootStage != .main)
                #if DEBUG
                .id(droppedWindows)
                .onReceive(NotificationCenter.default.publisher(for: DebugWindowDrop.dropped)) { _ in droppedWindows += 1 }
                #endif
                // Covered, not gone (2026-12-26): VoiceOver walked into the tabs from the welcome pages.
                .accessibilityHidden(rootStage != .main)
                // Always opaque underneath the covers. The launch/splash screens are opaque and simply fade
                // themselves out (below) to reveal it - a clean single-layer dissolve, no mid-transition dip.
                .zIndex(1)

            // Above the tabs but below the covers: a letter / surah / name blown up to fill the screen. It
            // lives here (rather than on the row that opened it) so it can sit over the tab bar and fade in
            // as a plain overlay instead of a system sheet.
            FocusOverlayHost()
                .zIndex(1.5)

            if rootStage == .launch {
                LaunchScreen(isLaunching: $isLaunching)
                    .zIndex(3)
                    .transition(.opacity)
            }

            // The splash fades via an explicit `.opacity` (kept mounted through the fade), NOT a removal
            // `.transition`: SplashScreen wraps a NavigationView, which doesn't animate SwiftUI removal
            // transitions - it just snaps. A plain opacity animation on the hosted content works, giving the
            // splash → main hand-off a real cross-fade. It's unmounted a beat after the fade completes.
            if splashPresented {
                SplashScreen()
                    // The app's own color under Multicolor; unsaid, it wore whichever tab stood behind it.
                    .environment(\.accentPlace, .app)
                    .opacity(rootStage == .splash ? 1 : 0)
                    .allowsHitTesting(rootStage == .splash)
                    .accessibilityHidden(rootStage != .splash)
                    .zIndex(2)
            }

            // About You sits UNDER the splash and the launch screen, opaque from the moment it is
            // mounted, so whichever cover precedes it dissolves onto it (a view that faded IN here
            // would show the tabs through two half-transparent covers mid-way). It fades only on its
            // own way out, by the same explicit opacity as the splash and for the same reason.
            if aboutYouPresented {
                AboutYouView(isNewInstall: sawSplashThisLaunch)
                    .coverOwnsStatusBar()
                    .environment(\.accentPlace, .app)
                    .opacity(rootStage == .main || rootStage == .cloudOffer ? 0 : 1)
                    .allowsHitTesting(rootStage == .aboutYou)
                    .accessibilityHidden(rootStage != .aboutYou)
                    .zIndex(1.8)
            }

            // The iCloud offer sits under About You (1.7 < 1.8): About You fades out onto it the way
            // the splash fades onto About You, and it fades only on its own way out.
            #if HAS_ICLOUD_BACKUP
            if cloudOfferPresented {
                CloudOfferView(followsWelcome: sawSplashThisLaunch, isShowing: rootStage != .splash)
                    .coverOwnsStatusBar()
                    .environment(\.accentPlace, .app)
                    .opacity(rootStage == .main ? 0 : 1)
                    .allowsHitTesting(rootStage == .cloudOffer)
                    .accessibilityHidden(rootStage != .cloudOffer)
                    .zIndex(1.7)
            }
            #endif
        }
        .animation(rootTransitionAnimation, value: rootStage)
        // The tabs are mounted (and side-effecting views like AdhanView build) before the cover lifts; let them
        // hold user-facing prompts until we're actually on screen.
        .environment(\.appRevealed, rootStage == .main)
        // Seed the LIVE mirror at mount: `onChange` below only fires on transitions, and the mirror
        // defaults to `true` - without this, the launch window would read as revealed.
        .onAppear {
            AppReveal.revealed = (rootStage == .main)
            // Mounted from the first frame when it is going to be needed, under the launch cover, so
            // the cover never lifts onto the tabs for a frame before the question arrives.
            if appearance.needsAboutYou { aboutYouPresented = true }
            if appearance.needsCloudOffer { cloudOfferPresented = true }
        }
        // A replay from Settings › Look and Feel: the launch screen fades in over the running app and
        // plays as on a cold launch (its warm-up is already done, so the finale follows at once), then
        // lifts onto the same screen, or onto the welcome's pages when those were asked for too.
        .onChange(of: appearance.launchReplay) { _ in
            guard !isLaunching else { return }
            isLaunching = true
        }
        .onChange(of: rootStage) { stage in
            // Keep the LIVE mirror in sync for escaping tasks (see `AppReveal`) - the environment value
            // above only reaches view bodies, and a frozen captured copy is what broke the review prompt.
            AppReveal.revealed = (stage == .main)
            if stage == .splash { sawSplashThisLaunch = true }
            if stage == .aboutYou {
                aboutYouPresented = true
            } else if stage != .aboutYou, aboutYouPresented {
                // Answered or skipped: its opacity is animating to 0 above - unmount after the fade.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    if rootStage != .aboutYou { aboutYouPresented = false }
                }
            }
            if stage == .cloudOffer {
                cloudOfferPresented = true
            } else if stage == .main, cloudOfferPresented {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    if rootStage == .main { cloudOfferPresented = false }
                }
            }
            if stage == .splash {
                splashPresented = true
            } else if splashPresented {
                // Leaving the splash: its opacity is animating to 0 above - unmount once that fade is done.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    if rootStage != .splash { splashPresented = false }
                }
            }
        }
    }
}

/// The interface's strings table, read once, off the main thread, before the first screen needs it.
///
/// Why this exists (measured 2026-12-12, macOS 27 and the iOS 27 simulator, the same on both): the
/// app's `Localizable.strings` used to ship as a BINARY property list, Xcode's default. Foundation
/// never loads a binary table whole. For every string it has not seen yet it walks the entire file
/// looking for that one key, so each first use of a string cost 0.3 to 0.9 ms in English (a 0.7 MB
/// table) and 0.6 to 2 ms in a translated language (3.6 MB), on whichever thread asked, which is
/// almost always the main one. In the 4.6.7 build on Abu's Mac that was 21% of the main thread's
/// samples over a launch ("Mad lag when i first open al islam on my mac"), most of it in
/// `static let` catalogues built inside a first body.
///
/// A table that is NOT binary is read whole the first time and kept, and every later lookup is a
/// dictionary hit (about a microsecond). So the iPhone target now writes its strings as UTF-8 text
/// (`STRINGS_FILE_OUTPUT_ENCODING = "UTF-8"` in the project; the 15 tables come out 4 MB smaller
/// together), and this does the one whole read (about 15 ms in English, 50 to 60 ms in a
/// translated language) on a background thread. It is started by the app's FIRST stored property,
/// ahead of the stores, whose inits already ask for a string and would otherwise do the read on
/// the main thread. `LocalizationCoverageTests` fails if the tables ever go back to binary. The
/// widgets and the watch keep binary tables: they show a handful of strings and have little memory
/// to hold a whole table in. Docs/Engineering/Performance Guide.md, section 23, has the numbers.
enum StringsTablePrewarm {
    static func start() {
        DispatchQueue.global(qos: .userInitiated).async {
            // The table of the language on screen, then the English one `InterfaceText` reads beside
            // it for search and Ask AI (en.lproj as its own bundle, so a table of its own).
            _ = Bundle.main.localizedString(forKey: "Adhan", value: nil, table: nil)
            InterfaceText.prewarmEnglishTable()
            LaunchClock.mark("strings table read off main")
        }
    }
}

private struct MainTabView: View {
    // Deliberately NOT observing Settings, QuranData or QuranPlayer: this body reads none of them, but
    // an `@ObservedObject` subscription re-evaluated the ENTIRE TabView (all five tabs) on every
    // publish - Settings alone publishes on every page turn, GPS fix and countdown tick, and the
    // Quran load pipeline's 10-property core-load batch landed exactly while the under-cover warm
    // needed the main thread. `warmUnderCover` reaches the singletons directly.
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// True while a launch/splash screen still covers the tabs (drives the under-cover warm below).
    let isCovered: Bool

    /// In the bar's order, which `TabBarPlaces` counts on.
    private enum AppTab: String, Hashable, CaseIterable {
        case adhan, quran, hadith, islam, settings

        /// The color the tab wears under the Multicolor accent.
        var place: AccentPlace {
            switch self {
            case .adhan: return .adhan
            case .quran: return .quran
            case .hadith: return .hadith
            case .islam: return .islam
            case .settings: return .app
            }
        }
    }

    #if DEBUG
    /// Headless tab switching for verification runs: `Settings`' `-settingsProbe` posts this with the
    /// tab's raw value ("quran") so a probe can change a setting on one tab and then LOOK at another -
    /// the only way to reproduce cross-tab staleness without tap tooling.
    static let debugSwitchTabNotification = Notification.Name("AlIslamDebugSwitchTab")
    #endif

    // Adhan is the initial tab and builds first, whichever tab the reader has chosen to open on (it is
    // the default, and the warm walk below ends on `launchTab`). The Quran tab is realized during
    // `warmUnderCover()` - briefly selected so `TabView` builds and RETAINS its heavy view tree, then we settle
    // on the opening tab. All of this happens behind the launch cover, and the launch screen waits for it to finish
    // (see `LaunchWarmup`) before it reveals - so the user only ever sees a fully-built opening tab, and the first
    // tap on Quran reuses the warm tab instantly. No visible tab flip, no first-tap stall.
    // (iPad and Mac since 2026-12-13: a two-column tab's RIGHT-HAND column is the exception. The walk
    // builds the sidebar; the column is built when the tab is first opened. See `DetailColumnGate`.)
    @State private var selectedTab: AppTab = .adhan
    /// A deep link (an ayah widget's tap, a Sunnah reminder's, a shared link) arrived before the
    /// under-cover warm finished: the warm's last step must land on that link's tab. The pending
    /// target itself cannot say so by then, because its tab clears it while the warm is still
    /// walking the others, and a cold launch from a widget revealed on the launch tab with the
    /// ayah hidden.
    @State private var landAfterWarm: AppTab?
    @State private var didWarm = false
    /// The sheet a shared link opened (an ayah's tafsir or comparison, a hadith's explanation):
    /// presented here, over whichever tab the link landed on (AppLink.swift, `AppLinkSheets`).
    @State private var linkSheet: AppLinkSheet?
    /// The opening Adhan tab's content waits for the launch cover's first frame, like the warm walk
    /// below: built in the same pass, it held that frame (and the cover's animation task) for about
    /// 780 ms in a Debug build, so the cover came up at +1.1 s instead of +0.5 s (Quality Guide F1).
    /// Behind an opaque cover either way; true from the start when nothing covers the tabs.
    @State private var initialTabMounted: Bool

    init(isCovered: Bool) {
        self.isCovered = isCovered
        _initialTabMounted = State(initialValue: !isCovered)
        if !isCovered { _selectedTab = State(initialValue: Self.uncoveredTab) }
    }

    var body: some View {
        #if DEBUG
        let _ = LaunchClock.markOnce("main tab view: first body")
        #endif
        // Before anything under it is drawn: a sheet and an off-screen picture ask for this one.
        let _ = AccentPlace.current = selectedTab.place
        // Each tab says its own place on its root, once, and each of the bar's buttons its own (`TabBarPlaces`). None is
        // set out here: it would change with every switch, and every page of every tab would be colored again.
        tabs
            .background(TabBarPlaces(places: AppTab.allCases.map(\.place), selected: selectedTab.place))
            #if DEBUG
            .onAppear { LaunchClock.markOnce("main tab view: on appear") }
            .onReceive(NotificationCenter.default.publisher(for: Self.debugSwitchTabNotification)) { note in
                if let raw = note.object as? String, let tab = AppTab(rawValue: raw) {
                    selectedTab = tab
                }
            }
            #endif
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                // Not in the middle of the walk behind the cover, whose tabs are not the reader's.
                if LaunchWarmup.shared.isWarm { TabReturn.left(on: selectedTab.rawValue) }
                #if DEBUG
                // "-dropWindow": what iOS may do to an app in the background, on demand (`DebugWindowDrop`).
                if ProcessInfo.processInfo.arguments.contains("-dropWindow") { DebugWindowDrop.run() }
                #endif
            }
            // Every tab's tutorial, asked for from its ⋯ menu or its nudge: one sheet here instead of
            // another bridge on each tab (TabTutorials.swift).
            .tabTutorialPresenter()
            // And every tab's Need a Hand? sheet, asked for from its capsule (HelpDoors.swift).
            .helpDoorsPresenter()
            // (A tapped prayer notification's "Did you pray X?" is not hosted here: it is presented
            // over whatever is on screen by `PrayerNotificationPrompt`, AppDelegate.swift.)
            // A Sunnah reminder's tap (or its "Open" row anywhere in Settings) lands on the Quran
            // tab; the tab's own `.onReceive` opens the reader from there.
            .onReceive(AppNavigation.shared.$pendingQuran) { target in
                guard target != nil else { return }
                land(on: .quran)
            }
            // A shared link (AppLink.swift): the web address that opens the app, the app's own
            // scheme, and the ayah widgets' taps (alislam://ayah/2/255), which are the same grammar.
            // Each lands through the route a Sunnah reminder's tap takes, so page mode and list mode
            // both open on it. A universal link can arrive either way, so both doors lead to the
            // router, which drops the second delivery of one URL.
            .onOpenURL { url in
                UsageLog.arrived(by: .link)
                AppLinkRouter.open(url)
            }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                UsageLog.arrived(by: .link)
                if let url = activity.webpageURL { AppLinkRouter.open(url) }
            }
            .onReceive(AppLinkSheets.shared.$pending) { sheet in
                guard let sheet else { return }
                // Cleared a turn later: a value is delivered while it is still being stored, so a clear
                // made inside the delivery is written over by the value itself, and a second window
                // opened afterwards raised the same sheet again (2026-12-25). The same below.
                DispatchQueue.main.async {
                    if AppLinkSheets.shared.pending == sheet { AppLinkSheets.shared.pending = nil }
                }
                linkSheet = sheet
            }
            .sheet(item: $linkSheet) { sheet in
                AppLinkSheetView(sheet: sheet)
            }
            // A link to a tab itself: nothing to push, so it is selected and cleared here.
            .onReceive(AppNavigation.shared.$pendingTab) { raw in
                guard let raw else { return }
                DispatchQueue.main.async {
                    if AppNavigation.shared.pendingTab == raw { AppNavigation.shared.pendingTab = nil }
                }
                if let tab = AppTab(rawValue: raw) { land(on: tab) }
            }
            // A Control Center control lands on the Adhan tab; the glance card's own `.onReceive`
            // raises the Qibla sheet from there (it is what computes the bearing). `.tab` has nothing
            // to push, so it clears itself here.
            .onReceive(AppNavigation.shared.$pendingAdhan) { target in
                guard let target else { return }
                land(on: .adhan)
                if case .tab = target {
                    DispatchQueue.main.async {
                        if case .tab = AppNavigation.shared.pendingAdhan { AppNavigation.shared.pendingAdhan = nil }
                    }
                }
            }
            // iPad: a Dynamic Type change inside the tab bar's selection animation is the UIKit hang
            // DynamicTypeCoalescer.swift describes; the coalescer holds one until the switch settles.
            .onChange(of: selectedTab) { tab in
                DynamicTypeCoalescer.noteTabSelectionChanged()
                // iPad and Mac: the tab's right-hand column, the first time the reader opens it.
                openDetailColumn(of: tab)
                AppCommandCenter.frontTab = tab.rawValue
                recordTab(tab)
                // The walk behind the cover selects tabs too; those are not the reader's visits.
                if AppReveal.revealed, let visited = TabVisits.Tab(rawValue: tab.rawValue) { TabVisits.note(visited) }
            }
            // The cover has a time cap: lifted with the walk behind it still going (or stuck on a
            // Quran text that never loaded), whatever tab is showing is the reader's from here on.
            // (Handed in: this closure belongs to the body from before the change, whose own
            // `isCovered` still says covered.)
            .onChange(of: isCovered) { covered in
                if !covered {
                    openDetailColumn(of: selectedTab, uncovered: true)
                    if let area = UsageArea(rawValue: selectedTab.rawValue) { UsageLog.shared.reveal(on: area) }
                    if let visited = TabVisits.Tab(rawValue: selectedTab.rawValue) { TabVisits.note(visited) }
                }
            }
            // A Reminder of the Day card's "Open" lands on the Islam tab (or the Hadith tab); the
            // Islam tab's own `.onReceive` pushes the resource from there.
            .onReceive(AppNavigation.shared.$pendingIslam) { target in
                guard let target else { return }
                if case .hadithTab = target { land(on: .hadith) } else { land(on: .islam) }
                // These two push nothing, so they are cleared here, a turn later: a clear made inside the delivery
                // is written over by the value itself, and a second iPad window jumped to the tab (2026-12-26).
                if target == .hadithTab || target == .tab {
                    DispatchQueue.main.async {
                        if AppNavigation.shared.pendingIslam == target { AppNavigation.shared.pendingIslam = nil }
                    }
                }
            }
            // A study sheet's "Open in Book" (HadithResolvedList.swift) lands on the Hadith tab; the
            // tab's own `.onReceive` opens the narration in its book from there. A shared link to a
            // book itself takes the same door.
            .onReceive(AppNavigation.shared.$pendingHadith) { target in
                guard target != nil else { return }
                land(on: .hadith)
            }
            .onReceive(AppNavigation.shared.$pendingHadithBook) { slug in
                guard slug != nil else { return }
                land(on: .hadith)
            }
            // Launch warmups, one .task per app domain (like AppLifecycle's sections): when this
            // root is copied into a companion app, delete the domains it doesn't ship.
            // Shared: the tab walk behind the launch cover.
            .task { await warmUnderCover() }
            // Al-Adhan: an adhan whose moment passed in the last few minutes while the app was
            // closed. The scene-phase hook cannot cover this one - see the function's comment.
            .task { await AppLifecycle.playMissedAdhanAtLaunch() }
            #if DEBUG
            // "-spellingProbe": surah queries through the app's REAL `filteredSurahs`, so the fallback
            // gate is checked against the live index (English names included), not a copy of the engine.
            .task { await SpellingProbe.runIfRequested() }
            // "-chosenAyahProbe": the Chosen Ayah widget's picker, run in-process (ChosenAyahIntent.swift).
            .task { await ChosenAyahProbe.runIfRequested() }
            // "-stressWalk [steps]": the in-process monkey (StressWalker.swift), the crash sweep that runs
            // wherever the app runs, "My Mac (Designed for iPad)" included.
            .task { await StressWalker.runIfRequested() }
            // "-askAITextProbe": Ask AI's pure text functions on the audit's failing inputs (AskAIText.swift).
            .task { AskAITextProbe.runIfRequested() }
            #if HAS_WEATHER
            // "-weatherGallery": every weather preset over every prayer's sky, to one PNG (WidgetGalleryView.swift).
            .task { await WeatherGalleryExport.runIfRequested() }
            #endif
            #endif
            // The Reminder of the Day is a card at the top of the Islam tab, never a sheet (Abu,
            // 2026-09-12: the sheet clipped the card and covered the landing tab).
            #if DEBUG
            // "-rankedBench <query>": the Quran ranked lane timed in isolation, three runs at reveal
            // + 12 s when the launch's own sweeps are over (the handed-off search at +2.5 s runs
            // beside the AI corpus and index builds, which inflates its "RANKED quran" line).
            .task {
                let arguments = ProcessInfo.processInfo.arguments
                guard let index = arguments.firstIndex(of: "-rankedBench"), arguments.indices.contains(index + 1) else { return }
                let term = arguments[index + 1]
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 12_000_000_000)
                let quranData = QuranData.shared
                quranData.ensureVerseSearchIndex()
                for await ready in quranData.$isVerseSearchReady.values where ready { break }
                guard let snapshot = quranData.verseSearchSnapshot() else { return }
                Task.detached(priority: .userInitiated) {
                    for _ in 0..<3 { _ = QuranRankedSearch.search(term, snapshot: snapshot, limit: 6) }
                    for _ in 0..<3 {
                        NSLog("RANKED BENCH lanes %@", QuranRankedSearch.benchmarkLanesBuild(snapshot: snapshot))
                    }
                    NSLog("RANKED BENCH done %@", term)
                }
            }
            // "-dailyRolloverProbe": the daily boundary as the app computes it and as the widget would
            // from the written Fajr table, side by side in the log (Tilawa Guide, Phase 1 step 11).
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-dailyRolloverProbe") else { return }
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                Settings.shared.logDailyRolloverProbe()
            }
            // "-cloudKeyAudit", "-cloudDumpSnapshot", "-cloudRestoreFile", "-cloudStoreProbe",
            // "-cloudDiffSnapshots": the iCloud backup's local half, headless (see CloudBackupDebug).
            #if HAS_ICLOUD_BACKUP
            .task {
                await CloudBackupDebug.runLaunchArguments(storeProbe: CloudBackupStoreProbe.report)
            }
            #endif
            #endif
            #if DEBUG
            // "-auditQiraahAlignment" - print the whole-Quran riwayah alignment audit once the
            // texts are in (see QiraahComparison.auditAlignments).
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-auditQiraahAlignment") else { return }
                while QuranData.shared.quran.count < 114 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard !Task.isCancelled else { return }
                }
                QiraahComparison.auditAlignments(quranData: QuranData.shared)
            }
            // "-dumpPrintTokens" - write every riwayah's per-page ayah token counts (the printed-line
            // tables' ground truth, see MushafPagination.dumpPrintTokens) once the texts are in.
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-dumpPrintTokens") else { return }
                while QuranData.shared.quran.count < 114 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard !Task.isCancelled else { return }
                }
                MushafPagination.dumpPrintTokens(quranData: QuranData.shared)
            }
            // "-auditPageStretch [width height]": fit every mushaf page at one geometry and write how far
            // each line's word gaps were opened (see MushafPageRenderCache.auditPageStretch).
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-auditPageStretch") else { return }
                while QuranData.shared.quran.count < 114 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard !Task.isCancelled else { return }
                }
                MushafPageRenderCache.auditPageStretch(quranData: QuranData.shared)
            }
            // ("-auditPrintLines" is retired: print-matched lines were withdrawn on 2026-08-31 and
            // `MushafComposeConfig.printLines` is always nil, so it could only print "no table".)
            // "-auditTajweedLegends" - print the tajweed legend's by-rule comparison index (the
            // compare screen is only reachable by tapping; see TajweedLegendView.auditRuleSections).
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-auditTajweedLegends") else { return }
                await Task.detached(priority: .utility) { TajweedLegendView.auditRuleSections() }.value
            }
            // "-exportHadithVocabulary" - walk every book's English search folds for the ranked
            // lane's typo vocabulary and write Documents/hadith-vocabulary.txt (first line: the
            // shelf fingerprint), for Scripts/build_hadith_vocabulary.py ->
            // Resources/Data/Hadith/HadithVocabulary.txt.xz. Re-run after any .hpk changes; the
            // verifier and "-auditPacks" say when the shipped list no longer matches the shelf.
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-exportHadithVocabulary") else { return }
                await AppReveal.waitUntilRevealed()
                var books: [HadithBookData] = []
                for book in HadithCatalogBook.all {
                    if let data = await HadithStore.shared.openOffMain(book, priority: .utility) { books.append(data) }
                }
                let opened = books
                await Task.detached(priority: .utility) { HadithVocabulary.exportList(books: opened) }.value
            }
            // "-duaSlotProbe" - the seeded dua slots (Tilawa Guide, decision D), printed twice;
            // run it twice on the same day with "-extraSeed" and diff the lines.
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-duaSlotProbe") else { return }
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                ExtraRemindersStore.logDuaSlotProbe()
            }
            // "-openSecondWindow": a second app window a moment after the reveal (iPad and Mac allow
            // several; `UIApplicationSupportsMultipleScenes` is on), so a sweep can run every screen with
            // the shared stores and presenters driving two windows at once. Once per process: every
            // window runs this root's tasks, so without the flag each new window asked for another.
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-openSecondWindow"),
                      UIDevice.current.userInterfaceIdiom != .phone, !DebugSecondWindow.requested else { return }
                DebugSecondWindow.requested = true
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                if #available(iOS 17.0, *) {
                    UIApplication.shared.activateSceneSession(for: UISceneSessionActivationRequest(role: .windowApplication)) { error in
                        NSLog("SECOND WINDOW failed: %@", error.localizedDescription)
                    }
                    NSLog("SECOND WINDOW requested")
                }
            }
            // "-shareCardGallery [tag]": every share-card backdrop for four sample ayahs, as PNGs in
            // Documents/sharecards/<tag> (ShareAyah.swift).
            .task {
                let arguments = ProcessInfo.processInfo.arguments
                guard let index = arguments.firstIndex(of: "-shareCardGallery") else { return }
                let tag = arguments.indices.contains(index + 1) ? arguments[index + 1] : "gallery"
                await QuranData.shared.waitUntilLoaded()
                ShareAyahSheet.debugRenderGallery(tag: tag)
            }
            // "-shareHadithGallery <tag> [-shareHadithSample slug:id]": a narration's share card on every
            // design and with each choice the sheet offers, as PNGs in Documents/sharecards/<tag>
            // (ShareHadith.swift).
            .task {
                let arguments = ProcessInfo.processInfo.arguments
                guard let index = arguments.firstIndex(of: "-shareHadithGallery") else { return }
                let tag = arguments.indices.contains(index + 1) ? arguments[index + 1] : "hadith"
                var sample = "bukhari:1"
                if let at = arguments.firstIndex(of: "-shareHadithSample"), arguments.indices.contains(at + 1) { sample = arguments[at + 1] }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                for one in sample.split(separator: ",") {
                    HadithShareSheet.debugRenderGallery(tag: tag, sample: String(one))
                }
                NSLog("SHARE HADITH GALLERY DONE %@", tag)
            }
            // "-auditJuzTables": `QuranData.juzList` against quran.qpk's per-ayah juz (Quality Guide A4).
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-auditJuzTables") else { return }
                await QuranData.shared.waitUntilCoreLoaded()
                QuranData.auditJuzTables()
            }
            // "-auditPacks" - fingerprint every bundled pack and loose payload through the app's own
            // readers (see PackAudit); run before and after a repack and diff Documents/packaudit.txt.
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-auditPacks") else { return }
                await Task.detached(priority: .utility) { PackAudit.run() }.value
            }
            // "-exportSemanticPacks" - build (or load) the Quran and all-books hadith AI corpora and
            // write them as bundle packs to Documents/semantic-packs/<id>.svec, for
            // Resources/Data/Semantic (see SemanticPackExport). Re-run after quran.qpk or any .hpk
            // changes; "-auditSemanticPacks" logs VALID or STALE for the shipped packs.
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-exportSemanticPacks") else { return }
                await AppReveal.waitUntilRevealed()
                while QuranData.shared.quran.count < 114 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard !Task.isCancelled else { return }
                }
                await SemanticPackExport.run()
            }
            // "-exportQiraatPlaces" - compute where every riwayah differs from Hafs (the Qiraat
            // Explorer's index) and write Documents/qiraat-places.json, for
            // Resources/Data/Quran/QiraatPlaces.json.xz (see QiraatPlacesExport). Run with
            // "-seedBool betaQiraatEnabled=1" so the beta riwayat's texts are read too.
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-exportQiraatPlaces") else { return }
                await AppReveal.waitUntilRevealed()
                while QuranData.shared.quran.count < 114 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard !Task.isCancelled else { return }
                }
                await QiraatPlacesExport.run()
            }
            // "-exportQiraatRules" - count every rule of every ayah by riwayah (see QiraatRulesExport), into
            // Documents/qiraat-rules.json, for Scripts/build_qiraat_rule_counts.py.
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-exportQiraatRules") else { return }
                await AppReveal.waitUntilRevealed()
                while QuranData.shared.quran.count < 114 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard !Task.isCancelled else { return }
                }
                await QiraatRulesExport.run()
            }
            // "-qiraatBench [places]" - time the Qiraat Explorer's Next tap over the real place
            // list, alignment split from the resolve and diff (see QiraatExplorerBench). Build with
            // SWIFT_OPTIMIZATION_LEVEL=-O first; -Onone reads 2 to 30x slow depending on the phase.
            .task {
                let args = ProcessInfo.processInfo.arguments
                guard let index = args.firstIndex(of: "-qiraatBench") else { return }
                let places = args.indices.contains(index + 1) ? Int(args[index + 1]) ?? 60 : 60
                await AppReveal.waitUntilRevealed()
                while QuranData.shared.quran.count < 114 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard !Task.isCancelled else { return }
                }
                await QiraatExplorerBench.run(places: places)
            }
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-auditSemanticPacks") else { return }
                while QuranData.shared.quran.count < 114 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard !Task.isCancelled else { return }
                }
                SemanticPackExport.audit()
            }
            // "-selfShot <name>" (+ "-selfShotDelay", "-windowSize WxH") - render the key window to
            // Documents/selfshots/<name>.png and exit; the Mac (Designed for iPad) screenshot path,
            // see DebugSelfShot.
            .task { await DebugSelfShot.handleLaunchArguments() }
            #if DEBUG
            // "-artGallery": every Islam resource's hero drawing as a PNG in Documents/art.
            .task { await ResourceArtGallery.exportIfAsked() }
            // "-tsanSelfTest": prove a Thread Sanitizer build reports (see SanitizerSelfTest).
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-tsanSelfTest") else { return }
                SanitizerSelfTest.race()
            }
            #endif
            // "-dumpComparison 1:3" - print the qiraah comparison sheet's own rows for one ayah
            // (its copy text, built by the same resolver the rows render), since a sheet cannot be
            // scrolled headlessly.
            .task {
                let args = ProcessInfo.processInfo.arguments
                guard let i = args.firstIndex(of: "-dumpComparison"), i + 1 < args.count else { return }
                let parts = args[i + 1].split(separator: ":")
                guard parts.count == 2, let surah = Int(parts[0]), let ayah = Int(parts[1]) else { return }
                while QuranData.shared.quran.count < 114 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard !Task.isCancelled else { return }
                }
                print("COMPARISON DUMP \(surah):\(ayah)")
                print(AyahAISources.qiraahComparisonText(surahNumber: surah, ayahNumber: ayah))
                // The display riwayah's ayah map for this surah, compressed to where the offset
                // from Hafs numbering changes (merges, splits, skipped ayahs).
                let tag = Settings.Riwayah.canonicalTag(Settings.shared.displayQiraah)
                if !tag.isEmpty,
                   let alignment = QiraahComparison.alignment(surahID: surah, tag: tag, quranData: QuranData.shared),
                   let last = alignment.hafsRangeForRiwayah.keys.max() {
                    var lines: [String] = []
                    var lastOffset = 0
                    for r in 1...last {
                        guard let span = alignment.hafsRangeForRiwayah[r] else { lines.append("r\(r):none"); continue }
                        let offset = span.lowerBound - r
                        if offset != lastOffset || span.count > 1 || r == 1 {
                            lines.append("r\(r)->h\(span.lowerBound)\(span.count > 1 ? "-\(span.upperBound)" : "")")
                            lastOffset = offset
                        }
                    }
                    let hafsCount = QuranData.shared.surah(surah)?.numberOfAyahs ?? 0
                    let unmapped = hafsCount > 0 ? (1...hafsCount).filter { alignment.riwayahNumberForHafs[$0] == nil } : []
                    print("ALIGNMENT MAP \(tag) surah \(surah): \(lines.joined(separator: " ")) | Hafs ayahs with no ayah here: \(unmapped)")
                }
                print("COMPARISON DUMP done")
                fflush(stdout)
            }
            #endif
            // Al-Quran: the reader's font/page prewarm.
            .task {
                // The gloss pack parses alongside the Quran text, off-main, so the first glossed row
                // finds it resident instead of parsing ~2 MB of JSON in its body (Phase 10.5). Rows
                // cannot render before the Quran load publishes, and the pack is a fraction of its size.
                // (Here and not in QuranData: the Complication target compiles QuranData without the store.)
                if settings.wordByWordMeanings || settings.wordByWordInline { WordByWordStore.shared.prewarm() }
                ThemeHighlights.prewarmPassageColorsIfLit()
                // Read before the warm-up, which the welcome's last page could outrun on a slow phone.
                let isNewReader = settings.firstLaunch
                await QuranLaunchWarmup.prewarmAll()
                // A translation in another language is read from its file row by row; this only starts a new
                // reader in their own language, fetches a text this phone does not have yet, and looks for a
                // newer one once a week.
                QuranTranslationStore.shared.start(isNewReader: isNewReader)
            }
            // POST-REVEAL SCHEDULE. Everything below waits for the cover to lift and then takes its own
            // slot, so the sweeps never collide with each other or with the user's first taps (they used
            // to fire at 1.2 / 1.5 / 2.0 / 2.0 s and overlap). Keep the slots apart when adding one:
            //   +1.0 s  Hadith shelf sweep (main-actor slices, one book per runloop turn)
            //   +1.5 s  cross-language lexicon (detached, utility)
            //   +1.5 s  the reminders' launch pass (one pending fetch, the adds off-main; ReminderKinds.swift)
            //   +2.0 s  AI-search NLEmbedding probe (detached, utility)
            //   +2.5 s  the broad Quran surah sweep (detached, utility; `QuranLaunchWarmup`)
            //   +2.5 s  achievements catch-up (Achievements.swift)
            //   +3.0 s  the Quran AI corpus build or disk load (QuranView)
            //   +3.5 s  the 6,236-entry ayah search index (utility; full tier only, otherwise on demand)
            //   +4.0 s  the ranked search's corpus lanes, once the index is there (utility; full tier only)
            //   +4.5 s  the hadith typo vocabulary (a file read, or once a walk of the packs; full tier only)
            //   +5.0 s  the topic and morphology packs (QuranView's task schedules it, so Al-Quran gets it
            //           too: `QuranLaunchWarmup.scheduleStudyPacksAfterReveal`; full tier only)
            //   +5.5 s  each tab's Stats page counted, so its Stats button opens it whole (`StatsWarmup
            //           .warmTabs`: up to a second of work a tab, off-main, utility; full tier only)
            //
            // And what only ONE tab reads waits for that tab to be opened as well (`TabVisits`,
            // 2026-12-15): the article corpus (Islam), the ayah index, the ranked lanes and the study
            // packs (Quran), the typo vocabulary (Hadith), the embedding probe (any tab with an AI
            // search). A look at the prayer times ends without them. Put a new sweep behind its tab too.
            //
            // Al-Quran: the AI-search capability probe loads a disk-backed NLEmbedding model, off-main.
            // Deferred until AFTER the reveal: it's only needed once a search field gains focus, and
            // .utility is the QoS tier Low Power Mode throttles hardest - under the cover it competed
            // with the pack loads for the disk while the launch screen sat waiting.
            // Full tier only (Phase 5 step 2): on the reduced tier the model loads on the first search
            // field focus instead (`QuranSemanticCorpus.prepare` resolves it off-main before building).
            .task {
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                await TabVisits.waitForVisit(to: [.quran, .hadith, .islam])
                guard !Task.isCancelled, !AppPerformance.shouldAvoidBroadPrewarm else { return }
                Task.detached(priority: .utility) { SemanticSearchEngine.prewarmOffMain() }
            }
            // Al-Quran: the ayah search index. Built ahead of the first search on the full tier so the
            // "Preparing ayah search" row never shows; on the reduced tier (Low Power Mode, a 3 GB
            // device) it is built on demand when the search field gains focus instead, because 300-800 ms
            // of CPU and ~10 MB for a search most sessions never run is exactly the launch work the
            // complaints are about. Skipped while the Quran is still loading; `ensureVerseSearchIndex`
            // re-checks.
            .task {
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 3_500_000_000)
                await TabVisits.waitForVisit(to: [.quran])
                guard !Task.isCancelled, !AppPerformance.shouldAvoidBroadPrewarm else { return }
                await QuranData.shared.waitUntilCoreLoaded()
                guard !Task.isCancelled else { return }
                QuranData.shared.ensureVerseSearchIndex(priority: .utility)
            }
            // Shared: the cross-language highlight's lexicon (Quran-derived; the hadith and semantic
            // result rows read it), off-main after the reveal, and the Islam article corpus once its tab
            // has been opened (20 MB: the tab's own `onAppear` asks for it too, except on the launch that
            // lands there). These fired from the Quran, Hadith and Islam tab roots' own tasks, and the under-cover
            // walk realizes all three, so they landed inside the launch window every time.
            .task {
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard !Task.isCancelled else { return }
                await QuranData.shared.waitUntilCoreLoaded()
                guard !Task.isCancelled else { return }
                // The ~18k-key lexicon is a full-tier luxury (Phase 5 step 1): on the reduced tier the
                // first cross-language query builds it itself (`lexiconIfReady` kicks the build once).
                // Called here, on main: it copies `QuranData.quran`, which main reassigns on a qiraah
                // change, so a detached caller raced that write. The build itself still runs off main.
                if !AppPerformance.shouldAvoidBroadPrewarm {
                    CrossLanguageWordHighlight.prewarmLexicon()
                }
                if #available(iOS 16.0, *) { SurahPhrases.handToSiriIfNeeded() }
                await TabVisits.waitForVisit(to: [.islam])
                guard !Task.isCancelled else { return }
                IslamArticleSearchModel.prewarm()
            }
            // Al-Quran: the ranked search's corpus lanes (6,236 folds, stems, skeletons), right after
            // the verse index the +3.5 s task builds, so the first ranked query never builds them
            // under the reader's thumb. Full tier only; the reduced tier builds them on the search
            // field's focus (`QuranView.prewarmRankedLanes`).
            .task {
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                await TabVisits.waitForVisit(to: [.quran])
                guard !Task.isCancelled, !AppPerformance.shouldAvoidBroadPrewarm else { return }
                let quranData = QuranData.shared
                for await ready in quranData.$isVerseSearchReady.values where ready { break }
                guard !Task.isCancelled, let snapshot = quranData.verseSearchSnapshot() else { return }
                Task.detached(priority: .utility) { QuranRankedSearch.prewarmLanes(snapshot: snapshot) }
            }
            // Al-Hadith: the ranked lane's typo vocabulary, off the first search's own path. The
            // shipped list first (decision B of the Tilawa Guide: one small xz inflate, no book
            // opened); the walk of every book's search folds only when that list is missing or was
            // built for other packs. Full tier only; the books are the shelf sweep's, open by now.
            .task {
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 4_500_000_000)
                await TabVisits.waitForVisit(to: [.hadith])
                guard !Task.isCancelled, !AppPerformance.shouldAvoidBroadPrewarm else { return }
                let shipped = await Task.detached(priority: .utility) { HadithVocabulary.shared.prepareFromBundle() }.value
                if shipped { return }
                guard !Task.isCancelled else { return }
                var books: [HadithBookData] = []
                for book in HadithCatalogBook.all {
                    guard !Task.isCancelled else { return }
                    if let data = await HadithStore.shared.openOffMain(book, priority: .utility) { books.append(data) }
                }
                HadithVocabulary.shared.prepare(books: books)
            }
            // Shared: the figures of each tab's Stats page, ahead of the tap that opens it. On the reduced
            // tier the page counts its own as it opens, and keeps them for the session.
            .task {
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 5_500_000_000)
                guard !Task.isCancelled, !AppPerformance.shouldAvoidBroadPrewarm else { return }
                await StatsWarmup.warmTabs()
            }
            // Shared: the reminders' one launch pass (the Sunnah presets re-added, the extra kinds
            // rebuilt only when their inputs changed), off the AppDelegate's reveal wait where it
            // used to run twice.
            .task {
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard !Task.isCancelled else { return }
                await ReminderScheduler.rearmAfterLaunch()
                // The planner's: back if it should be (a restore on a new phone, a permission given since),
                // gone if a Reset or a restore turned its switch off.
                QuranPlannerReminder.rearmIfKept()
            }
            // Allow Notifications turned back on (`Settings.notificationsEnabledDidChange`, which cleared
            // every pending request when it went off): the same pass now, plus the planner's kept
            // reminder. Off needs nothing here: the clearing was the whole of it.
            .onReceive(NotificationCenter.default.publisher(for: Settings.notificationsEnabledDidChangeNotification)) { _ in
                guard Settings.shared.notificationsEnabled else { return }
                Task { @MainActor in
                    await ReminderScheduler.rearmAfterLaunch()
                    QuranPlannerReminder.rearmIfKept()
                }
            }
            // A Reset or a restore writes Keep Screen On without the page that applies it.
            .onReceive(NotificationCenter.default.publisher(for: Settings.storedContentReplacedNotification)) { _ in
                DispatchQueue.main.async { ScreenWakeLock.shared.reassert() }
            }
            // Hide Tashkeel and Signs, on whichever page it was moved: the daily widgets and the reminders waiting
            // to be sent follow it.
            .onReceive(NotificationCenter.default.publisher(for: Settings.tashkeelDidChangeNotification)) { _ in
                DailyReminderStore.shared.refreshWidgets()
                Task { @MainActor in await ReminderScheduler.rearmAfterLaunch() }
            }
            #if DEBUG
            // "-simulateReminderTap surah:67" (or "ayah:2:285", "open", "hadith"): what a reminder's
            // or a daily card's tap does, two seconds after the reveal, from whichever tab the launch
            // landed on (Tilawa Guide, Phase 2 step 9).
            .task {
                let arguments = ProcessInfo.processInfo.arguments
                guard let index = arguments.firstIndex(of: "-simulateReminderTap"),
                      arguments.indices.contains(index + 1) else { return }
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if arguments[index + 1] == "hadith" {
                    AppNavigation.shared.openIslam(.hadithTab)
                } else if let target = QuranOpenTarget(encoded: arguments[index + 1]) {
                    AppNavigation.shared.open(target)
                }
            }
            #endif
            // Al-Hadith: today's card resolves under the cover (one book, so the Hadith tab realizes
            // with the card already there) - but the 17-book shelf sweep waits for the reveal. Parsing
            // ~51k rows on the main actor was the single heaviest launch item, competing with the tab
            // walk for the exact window the launch screen's reveal waits on; the extra beat also keeps
            // the finale + dissolve running on a free CPU. Books opened before the sweep reaches them
            // load on demand, same as always. This is the ONLY caller of `prewarmBooks` (the Hadith
            // tab's own copy ran un-gated during the walk).
            .task {
                HadithStore.shared.prepareDailyHadith()
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                HadithStore.shared.prewarmBooks()
                // Tafsir ships inside the app now too - delete the pre-pack download cache (up to
                // ~345 MB for a reader who had downloaded every edition), once, off-main.
                TafsirStore.purgeLegacyDownloadCache()
            }
    }

    /// Build + retain every tab behind the launch cover, settle back on Adhan, then signal `LaunchWarmup`
    /// that the UI is ready to reveal. Runs once. If we were mounted already-uncovered (not a cold launch),
    /// there's nothing to hide, so we just mark warm immediately.
    ///
    /// The walk runs in FRONT of the finale, never under it. It was tried under the finale (2026-09-04):
    /// SwiftUI drives the finale's springs, blur and shimmer from the main thread, so a 300 ms tab build
    /// under them froze the bloom and then jumped it - exactly the finale change that is not allowed. What
    /// the walk can overlap instead is the Quran text decode: the three light tabs are realized while that
    /// runs on a background thread and the main thread would otherwise idle, and only the Quran tab waits
    /// for the text. Together with dropping the old 80-120 ms settles between tabs this takes ~700 ms off
    /// a cold launch on the 17 Pro simulator with the finale untouched.
    @MainActor
    private func warmUnderCover() async {
        guard !didWarm else { return }
        didWarm = true

        guard isCovered else { finishWarm(); return }

        // Never before the cover's own first frame: a tab build in the same run-loop pass would sit
        // between the window and the icon.
        await LaunchWarmup.shared.waitUntilCoverUp(maxWaitNanos: 1_000_000_000)
        try? await Task.sleep(nanoseconds: 16_000_000)
        if Task.isCancelled { finishWarm(); return }

        // iPad and Mac: the walk builds each tab's sidebar only (`DetailColumnGate`), except on the
        // tab the app is about to land on, the one screen the reader sees at the reveal. Its gate
        // opens BEFORE the walk reaches it, so that tab is built whole in its own visit, with the
        // rest of the walk behind it to settle in, exactly as every tab was until 2026-12-13.
        // (Opened at the END of the walk instead, the Quran reader's landing was still working
        // 100 to 120 ms into the finale on six launches of six; built in its visit, none.)
        detailColumnGate(of: landingTab)?.open()

        // 1) The light tabs, while the Quran text is still decoding off-main. Each is left only once
        //    its root has APPEARED (`LaunchWarmup.markTabBuilt`, from the tab roots below), then one
        //    frame for that layout to commit. Until 2026-11-29 this was the one frame alone, on the
        //    belief that a selection change builds the tab in the next run-loop pass. It builds it at
        //    the next DISPLAY update, and a 16 ms sleep can come back before that: the walk then
        //    selected the next tab and the one before was never built at all, so its first real open
        //    built the whole tab under the reader's thumb (`LaunchWarmup.tabGates` has the trace).
        //    The cap is for a tab that never reports, and is what the walk did before.
        //    Low Power Mode / low-memory devices: walk ONLY the heavy Quran tab. The other three realize
        //    on their first real visit instead - a small first-tap beat there buys three tab-tree
        //    realizations off the throttled launch window, which on old hardware was a visible slice of
        //    "loading forever."
        if !AppPerformance.shouldAvoidBroadPrewarm {
            for tab in [AppTab.hadith, .islam, .settings] {
                selectedTab = tab
                await LaunchWarmup.shared.waitUntilTabBuilt(tab.rawValue, maxWaitNanos: 500_000_000)
                try? await Task.sleep(nanoseconds: 16_000_000)
                LaunchClock.mark("\(tab.rawValue) tab walked")
            }
        }
        LaunchClock.mark("light tabs walked")

        // 2) The heavy Quran tab, once the real surah list can be built (not the empty loading state).
        await QuranData.shared.waitUntilCoreLoaded()
        LaunchClock.mark("quran core loaded")
        if Task.isCancelled { finishWarm(); return }

        // Readiness, not a fixed settle: the tab reports its first body (list mode) or its pushed reader
        // (page mode, where the pager wrapping ~604 page identities is the single heaviest view
        // realization in the app) through `LaunchWarmup.markQuranTabLaidOut`, and the old sleeps
        // (350 ms list / 900 ms page mode) are now only the cap for a tab that never reports. One more
        // frame after the report lets that layout commit before the tab is left.
        selectedTab = .quran
        await LaunchWarmup.shared.waitUntilQuranTabLaidOut(
            maxWaitNanos: settings.quranPageMode ? 900_000_000 : 350_000_000
        )
        try? await Task.sleep(nanoseconds: 32_000_000)
        LaunchClock.mark("quran tab settled")

        // 3) Back on the landing tab; let it become the rendered tab again before the reveal. A
        // launch from a Sunnah reminder's tap lands on the Quran tab instead.
        let landing = landingTab
        selectedTab = landing
        landAfterWarm = nil
        // iPad and Mac: a landing tab that changed while the walk was running (a link that arrived
        // after its tab had been walked) still has its right-hand column held back. It is built
        // here, behind the cover, and given the time to finish: a reader lands on its ayah over
        // several passes after it appears, and any of that under the finale freezes the bloom.
        if let gate = detailColumnGate(of: landing), !gate.isOpen {
            gate.open()
            // The stand-in said so: an iPhone and a narrow iPad window have no column to wait for.
            if gate.isHeldBack {
                await LaunchWarmup.shared.waitUntilDetailBuilt(gate.tab, maxWaitNanos: 900_000_000)
                await waitForQuietMainThread(maxWaitNanos: 1_200_000_000)
                LaunchClock.mark("\(gate.tab) detail column built late")
            }
        }
        try? await Task.sleep(nanoseconds: 80_000_000)

        finishWarm()
    }

    /// Where the walk ends: a link's tab if one arrived, the tab the reader was on a short while ago, else their choice
    /// of opening tab.
    private var landingTab: AppTab {
        landAfterWarm ?? (AppNavigation.shared.pendingQuran != nil ? .quran : TabReturn.tab().flatMap(AppTab.init) ?? launchTab)
    }

    /// Where a window starts that no launch screen covers. iOS lets go of the window of an app in the background and keeps
    /// the app itself running; whoever comes back gets a new window and no launch screen, so the walk that ends on
    /// `landingTab` never runs, and the tab they had left was Adhan (Abu, 2027-01-01: "But opening again there was never a launch
    /// screen?"). Set before the window's first frame, so no tab is seen to change. A second window beside one that is
    /// open (iPad, Mac) is a new visit.
    private static var uncoveredTab: AppTab {
        let windows = UIApplication.shared.connectedScenes.filter { $0.session.role == .windowApplication }
        return TabReturn.tab(besides: windows.count - 1).flatMap(AppTab.init) ?? launchTab
    }

    /// Returns once the main thread has kept three 16 ms appointments in a row (it is no longer
    /// working through a screen's build), or at the cap. A late wake-up is the thread still busy.
    @MainActor
    private func waitForQuietMainThread(maxWaitNanos: UInt64) async {
        let deadline = DispatchTime.now().uptimeNanoseconds + maxWaitNanos
        var onTime = 0
        while onTime < 3, DispatchTime.now().uptimeNanoseconds < deadline, !Task.isCancelled {
            let asked = DispatchTime.now().uptimeNanoseconds
            try? await Task.sleep(nanoseconds: 16_000_000)
            let late = DispatchTime.now().uptimeNanoseconds - asked > 28_000_000
            onTime = late ? 0 : onTime + 1
        }
    }

    /// The end of the walk, on every path out of it: the launch screen may play its finale.
    private func finishWarm() {
        LaunchWarmup.shared.markWarm()
        // A tab reached while the walk was still running (a walk cut short, or a tap after the
        // cover's time cap lifted it early) was selected with its right-hand column held back.
        openDetailColumn(of: selectedTab)
    }

    /// The gate on a tab's right-hand column (iPad and Mac); nil for Adhan, which has no columns.
    /// A switch, so a tab added to `AppTab` has to be answered for here.
    private func detailColumnGate(of tab: AppTab) -> DetailColumnGate? {
        switch tab {
        case .adhan: return nil
        case .quran: return .quran
        case .hadith: return .hadith
        case .islam: return .islam
        case .settings: return .settings
        }
    }

    /// The record of where the time goes (`UsageLog`). The walk behind the cover selects tabs too; the
    /// log holds any tab it is told of until the cover lifts (`reveal(on:)`).
    private func recordTab(_ tab: AppTab) {
        guard let area = UsageArea(rawValue: tab.rawValue) else { return }
        UsageLog.begin(.tab(area))
    }

    /// iPad and Mac: build `tab`'s right-hand column now that the reader has opened the tab
    /// (`DetailColumnGate`). Nothing during the walk behind the cover, whose selections are not the
    /// reader's, and nothing for a tab that has no columns or whose column is already up.
    private func openDetailColumn(of tab: AppTab, uncovered: Bool? = nil) {
        // Warm, or simply in front of the reader: a walk that never finishes must not leave the
        // columns of an uncovered app blank for good.
        guard LaunchWarmup.shared.isWarm || (uncovered ?? !isCovered),
              let gate = detailColumnGate(of: tab), !gate.isOpen else { return }
        Task { @MainActor in
            // After the switch itself has reached the screen: the sidebar was built behind the
            // cover, so the tab lands at once and its right-hand column follows. Opened in the same
            // pass, the column's build would hold the whole switch back instead.
            try? await Task.sleep(nanoseconds: 32_000_000)
            gate.open()
        }
    }

    /// Selects the tab a pending target belongs to. While the under-cover warm is still walking the
    /// tabs, the selection alone would be walked over, so the warm's last step is told to end here.
    private func land(on tab: AppTab) {
        selectedTab = tab
        if !LaunchWarmup.shared.isWarm { landAfterWarm = tab }
    }

    /// The tab the app lands on after the under-cover warm: the reader's choice ("Open the App On",
    /// `Settings.launchTab`), which is Adhan until they make one. A DEBUG launch argument wins over
    /// it, so UI automation can land straight on the tab it wants to exercise (there is no other way
    /// to drive the simulator's tab bar from a test harness without an XCUITest target).
    private var launchTab: AppTab { Self.launchTab }
    private static var launchTab: AppTab {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-launchTabAdhan") { return .adhan }
        if ProcessInfo.processInfo.arguments.contains("-launchTabQuran") { return .quran }
        // The Hadith settings hooks present from the Hadith tab, so they land there too: on another
        // tab the sheet's presenter is not in the window (Quality Guide G12).
        if ProcessInfo.processInfo.arguments.contains(where: {
            $0 == "-launchTabHadith" || $0 == "-launchHadithSettings" || $0 == "-launchHadithSettingsReading"
        }) { return .hadith }
        if ProcessInfo.processInfo.arguments.contains("-launchTabIslam") { return .islam }
        if ProcessInfo.processInfo.arguments.contains("-launchTabSettings") { return .settings }
        #endif
        switch Settings.shared.launchTab {
        case .adhan: return .adhan
        case .quran: return .quran
        case .hadith: return .hadith
        case .islam: return .islam
        }
    }

    // The broad Quran warm moved to `QuranLaunchWarmup.prewarmAll()` in the Quran module (MushafReader.swift);
    // the `.task` above calls it directly.

    @available(iOS 18.0, *)
    private var settingsTabRole: TabRole {
        if #available(iOS 27.0, *) { return .prominent }
        return .search
    }

    @ViewBuilder
    private var adhanTab: some View {
        if initialTabMounted {
            AdhanTabRoot()
        } else {
            Color.clear
                .task {
                    await LaunchWarmup.shared.waitUntilCoverUp(maxWaitNanos: 1_000_000_000)
                    initialTabMounted = true
                }
        }
    }

    /// The tab bar's own binding. Only a tap on the bar writes through it: the under-cover warm walk,
    /// the deep links and the launch-tab settle all assign `selectedTab` directly. So this is where a
    /// tab switch is known to be the reader's own, which is a natural break for the review prompt
    /// (AppReview.swift): whatever they were doing on the tab they left, they are done with it.
    private var tabBarSelection: Binding<AppTab> {
        Binding(
            get: { selectedTab },
            set: { tab in
                // A tap on the tab already open (pop to root, scroll to top) is not a switch.
                guard tab != selectedTab else { return }
                selectedTab = tab
                AppReviewManager.shared.notePause()
            }
        )
    }

    @ViewBuilder
    private var tabs: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: tabBarSelection) {
                Tab(AppLanguage.adhanTab, systemImage: "mecca", value: AppTab.adhan) {
                    adhanTab
                }

                Tab("Quran", systemImage: "character.book.closed.ar", value: AppTab.quran) {
                    QuranTabRoot(isActive: selectedTab == .quran)
                }

                Tab("Hadith", systemImage: "books.vertical", value: AppTab.hadith) {
                    HadithTabRoot()
                }

                Tab("Islam", systemImage: "moon.stars", value: AppTab.islam) {
                    IslamTabRoot()
                }

                // Settings stands alone at the trailing end of the bar. iOS 26 gave that place to the
                // search role; iOS 27 keeps the search role in the row and moved the standalone slot
                // to `.prominent` (Abu, 2026-09-16: the tab had slid back into the row).
                Tab("Settings", systemImage: "gearshape", value: AppTab.settings, role: settingsTabRole) {
                    SettingsTabRoot()
                }
            }
        } else {
            TabView(selection: tabBarSelection) {
                adhanTab
                    .tabItem {
                        Image(systemName: "safari")
                        Text(AppLanguage.adhanTab)
                    }
                    .tag(AppTab.adhan)

                QuranTabRoot(isActive: selectedTab == .quran)
                    .tabItem {
                        Image(systemName: "character.book.closed.ar")
                        Text("Quran")
                    }
                    .tag(AppTab.quran)

                HadithTabRoot()
                    .tabItem {
                        Image(systemName: "books.vertical")
                        Text("Hadith")
                    }
                    .tag(AppTab.hadith)

                IslamTabRoot()
                    .tabItem {
                        Image(systemName: "moon.stars")
                        Text("Islam")
                    }
                    .tag(AppTab.islam)

                SettingsTabRoot()
                    .tabItem {
                        Image(systemName: "gearshape")
                        Text("Settings")
                    }
                    .tag(AppTab.settings)
            }
        }
    }
}

/// The tab the reader was on when they left the app, and when. iOS takes back what an app in the background holds whenever
/// it needs the room: its window alone (`MainTabView.uncoveredTab`), or the whole app, and the next opening is a launch from
/// nothing. Back from a message in the middle of a surah, the app stood on Adhan (Abu, 2027-01-01: "Sometimes when I leave
/// Al Islam on the Quran tab and come back it switches to adhan?"). So for a while after leaving, either is a return. Later than that it is a new visit, on the tab chosen for one ("Open the
/// App On"). A link and a tapped notification go where they point either way.
@MainActor
enum TabReturn {
    static let limit: TimeInterval = 4 * 60 * 60
    private static let tabKey = "tabLeftOn", dateKey = "tabLeftAt"

    static func left(on tab: String, at date: Date = Date(), in defaults: UserDefaults = .standard) {
        defaults.set(tab, forKey: tabKey)
        defaults.set(date, forKey: dateKey)
    }

    static func tab(now: Date = Date(), in defaults: UserDefaults = .standard) -> String? {
        #if DEBUG
        // A test's launch starts where its arguments say. "-tabReturn" looks at the real rule.
        if defaults == .standard, WhatsNewCenter.isScriptedLaunch, !ProcessInfo.processInfo.arguments.contains("-tabReturn") { return nil }
        #endif
        guard let tab = defaults.string(forKey: tabKey), let date = defaults.object(forKey: dateKey) as? Date else { return nil }
        let away = now.timeIntervalSince(date)
        return away >= 0 && away < limit ? tab : nil
    }

    /// The same for a new window of an app that is running, with `others` more of its windows open: nothing was left then.
    static func tab(besides others: Int, now: Date = Date(), in defaults: UserDefaults = .standard) -> String? {
        others > 0 ? nil : tab(now: now, in: defaults)
    }
}

#if DEBUG
/// The tabs built again while the app lives on, as they are after iOS has taken the window. An iPhone refuses to close its one
/// window when asked (`requestSceneSessionDestruction`), so the tabs are given a new identity instead.
@MainActor
enum DebugWindowDrop {
    static let dropped = Notification.Name("AlIslamDebugWindowDropped")

    static func run() {
        let task = UIApplication.shared.beginBackgroundTask()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            NSLog("WINDOW DROP")
            NotificationCenter.default.post(name: dropped, object: nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { UIApplication.shared.endBackgroundTask(task) }
        }
    }
}
#endif

/// Tells every button of the tab bar which tab it stands for, so that under Multicolor each lights up in its own color.
///
/// The bar has one tint, the open tab's. A tap sends the glass bubble on its way at once and the tab changes when it can,
/// so for that moment the bubble passed over the new tab's icon in the OLD tab's color, and then the whole bar turned:
/// Hadith to Quran was a blue Quran that went green (Abu, 2026-12-24: "the accent color bleeds half green half blue").
/// The accent is a color that answers by place (`AccentColor.byPlace`), but SwiftUI hands the bar the one color it came
/// to, and does so again whenever a page under it refreshes. So the bar is given the accent itself, a small view in it
/// (`TintKeeper`) puts it back each time, and each button is told its place. The buttons are found by the titles on
/// them, with public API alone: where a system lays its bar out some other way, nothing is found and the bar is as it was.
private struct TabBarPlaces: UIViewRepresentable {
    let places: [AccentPlace]
    /// Read by no one: a change of tab is when the bar may have made its buttons again.
    let selected: AccentPlace

    func makeUIView(context: Context) -> Probe { Probe(places: places) }

    func updateUIView(_ probe: Probe, context: Context) {
        probe.accent = UIColor(context.environment.appearance.accent)
        probe.markSoon()
    }

    final class Probe: UIView {
        private let places: [AccentPlace]
        private var isMarking = false
        var accent: UIColor?

        init(places: [AccentPlace]) {
            self.places = places
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            markSoon()
        }

        /// A turn of the phone lays the bar out again.
        override func layoutSubviews() {
            super.layoutSubviews()
            markSoon()
        }

        /// Now, and again once the bar has settled: it makes its buttons a pass or two after this view is in place.
        func markSoon() {
            guard #available(iOS 17.0, *), !isMarking, window != nil else { return }
            isMarking = true
            DispatchQueue.main.async { [weak self] in self?.mark() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.mark()
                self?.isMarking = false
            }
        }

        @available(iOS 17.0, *)
        private func mark() {
            guard let bar = window?.rootViewController.flatMap(Self.bar(under:)), let items = bar.items, items.count == places.count else { return }
            let named = Dictionary(zip(items.compactMap(\.title), places), uniquingKeysWith: { first, _ in first })
            guard named.count == places.count else { return }
            Self.labels(in: bar) { label in
                guard let place = label.text.flatMap({ named[$0] }),
                      let button = sequence(first: label as UIView, next: \.superview).first(where: { $0 is UIControl }),
                      button.traitOverrides.contains(AccentPlaceTrait.self) == false || button.traitOverrides[AccentPlaceTrait.self] != place
                else { return }
                button.traitOverrides[AccentPlaceTrait.self] = place
            }
            let keeper = bar.subviews.lazy.compactMap { $0 as? TintKeeper }.first ?? TintKeeper(in: bar)
            keeper.accent = accent
        }

        /// In the bar, unseen: told of every change of its tint, it gives the bar the accent again.
        private final class TintKeeper: UIView {
            var accent: UIColor? { didSet { keep() } }
            private var isKeeping = false

            init(in bar: UITabBar) {
                super.init(frame: .zero)
                isHidden = true
                isUserInteractionEnabled = false
                bar.addSubview(self)
            }

            required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

            override func tintColorDidChange() {
                super.tintColorDidChange()
                keep()
            }

            private func keep() {
                // Gray under an alert, the bar's tint is not the one that was set.
                guard !isKeeping, let bar = superview as? UITabBar, let accent, bar.tintAdjustmentMode != .dimmed,
                      bar.tintColor != accent else { return }
                isKeeping = true
                bar.tintColor = accent
                isKeeping = false
            }
        }

        private static func bar(under controller: UIViewController) -> UITabBar? {
            var level = [controller]
            while !level.isEmpty {
                if let tabs = level.lazy.compactMap({ $0 as? UITabBarController }).first { return tabs.tabBar }
                level = level.flatMap(\.children)
            }
            return nil
        }

        private static func labels(in view: UIView, _ found: (UILabel) -> Void) {
            if let label = view as? UILabel { found(label) }
            view.subviews.forEach { labels(in: $0, found) }
        }
    }
}

// MARK: - Tab roots

// Each tab's root behind a view that takes nothing (the Quran tab: one Bool). `MainTabView.body` runs
// again on every tab switch, because the selection is its state, and it used to build the five roots
// in place: `AdhanView()`, `HadithView()` and the rest. A root made that way is a NEW value each time,
// and SwiftUI could not tell it from the old one (their property wrappers do not compare equal), so it
// ran the body of every tab on every switch. Going from Islam to Settings rebuilt the Adhan tab (its
// sky, its prayer list), the Quran tab and the Hadith tab as well (Abu, 2026-11-25: "Lag sometimes when
// going from Islam to settings"; `-renderCounter -printChanges` named them, "AdhanView: @self changed").
//
// A view with no stored properties is the same value every time, so SwiftUI stops here and never asks
// for its body again: the tab under it only ever answers to its own state and what it observes.

/// A tab the launch did not prepare (Low Power Mode prepares none but the first) opens on its skeleton the
/// first time it is tapped, as a pushed page does. One prepared behind the cover is there whole.
private struct TabOpening: ViewModifier {
    @State private var opening: PageOpening? = LaunchWarmup.shared.isWarm ? .ofPage(heavy: true) : nil

    func body(content: Content) -> some View {
        content.environment(\.pageOpening, opening)
    }
}

private struct AdhanTabRoot: View {
    var body: some View {
        AdhanView().environment(\.accentPlace, .adhan).modifier(TabOpening())
    }
}

private struct QuranTabRoot: View {
    /// Whether the Quran tab is the one on screen: the only thing the root is told.
    let isActive: Bool

    var body: some View { QuranView(isActiveTab: isActive).environment(\.accentPlace, .quran).modifier(TabOpening()) }
}

// The three light tabs also say when they have appeared: the walk behind the launch cover waits for
// that before it selects the next one (`LaunchWarmup.markTabBuilt`; the names are `AppTab`'s).

private struct HadithTabRoot: View {
    var body: some View {
        HadithView().environment(\.accentPlace, .hadith).modifier(TabOpening()).onAppear { LaunchWarmup.shared.markTabBuilt("hadith") }
    }
}

private struct IslamTabRoot: View {
    var body: some View {
        IslamView().environment(\.accentPlace, .islam).modifier(TabOpening()).onAppear { LaunchWarmup.shared.markTabBuilt("islam") }
    }
}

private struct SettingsTabRoot: View {
    var body: some View {
        SettingsView().environment(\.accentPlace, .app).modifier(TabOpening()).onAppear { LaunchWarmup.shared.markTabBuilt("settings") }
    }
}

#if DEBUG
import UIKit
/// "-selfShot <name>": renders the key window into Documents/selfshots/<name>.png (plus a .txt with
/// the window size, scale and idiom) and exits. The only screenshot path for the Mac (Designed for
/// iPad) build: `screencapture` needs a Screen Recording grant the build harness does not have, and
/// `simctl io screenshot` is simulator-only. "-selfShotDelay <secs>" (default 6) waits for the reveal
/// and any launch-argument navigation; "-windowSize WxH" pins the window scene to that size first
/// (a Mac window resizes to it; iPhone and iPad ignore it); "-landscape" rotates the interface
/// (iOS 16+), the only way to see an iPad simulator in landscape headlessly.
enum DebugSelfShot {
    static func handleLaunchArguments() async {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-landscape") {
            // "-landscape": rotate the interface (iOS 16+); the simulator has no rotate command.
            await rotateToLandscape(after: 0.3)
        }
        if let i = args.firstIndex(of: "-landscapeAfter"), i + 1 < args.count, let secs = Double(args[i + 1]) {
            // "-landscapeAfter <secs>": rotate once the screen is already up, the headless stand-in for
            // a Mac window being resized after a page has rendered.
            Task { await rotateToLandscape(after: secs) }
        }
        if let i = args.firstIndex(of: "-rotateScript"), i + 1 < args.count {
            // "-rotateScript l@4,p@9,l@14": a whole rotation sequence, each step "<l|p>@<secs>" (landscape
            // right or portrait, seconds after launch), so a portrait -> landscape -> portrait round trip
            // of the page reader can be driven headlessly and screenshotted between the turns.
            for step in args[i + 1].split(separator: ",") {
                let parts = step.split(separator: "@", maxSplits: 1)
                guard parts.count == 2, let secs = Double(parts[1]) else { continue }
                let mask: UIInterfaceOrientationMask = parts[0] == "p" ? .portrait : .landscapeRight
                Task { await rotate(to: mask, after: secs) }
            }
        }
        if let i = args.firstIndex(of: "-windowSize"), i + 1 < args.count {
            let parts = args[i + 1].lowercased().split(separator: "x")
            if parts.count == 2, let w = Double(parts[0]), let h = Double(parts[1]) {
                try? await Task.sleep(nanoseconds: 300_000_000)
                await MainActor.run { pinWindowSize(CGSize(width: w, height: h)) }
            }
        }
        guard let i = args.firstIndex(of: "-selfShot"), i + 1 < args.count else { return }
        var delay: Double = 6
        if let d = args.firstIndex(of: "-selfShotDelay"), d + 1 < args.count, let v = Double(args[d + 1]) {
            delay = v
        }
        try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        await MainActor.run { capture(name: args[i + 1]) }
    }

    /// Waits for a foreground window scene (a cold launch may not have one yet when the root task
    /// starts, which left the earlier fixed 300 ms sleep rotating nothing), then asks for landscape.
    private static func rotateToLandscape(after seconds: Double) async {
        await rotate(to: .landscapeRight, after: seconds)
    }

    private static func rotate(to orientations: UIInterfaceOrientationMask, after seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(max(seconds, 0) * 1_000_000_000))
        for _ in 0..<40 {
            let done = await MainActor.run { () -> Bool in
                guard #available(iOS 16.0, *) else { return true }
                let active = scenes().filter { $0.activationState == .foregroundActive }
                guard !active.isEmpty else { return false }
                for scene in active {
                    scene.requestGeometryUpdate(.iOS(interfaceOrientations: orientations)) { error in
                        // An iPad in a windowed multitasking mode refuses this ("the current windowing
                        // mode does not allow for programmatic changes"), and setting the device
                        // orientation by key does nothing there either (tried 2026-09-21). Resize the
                        // window with an idb drag on its corner handle instead.
                        NSLog("LANDSCAPE refused: %@", error.localizedDescription)
                    }
                }
                return true
            }
            if done { return }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
    }

    @MainActor
    private static func scenes() -> [UIWindowScene] {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    }

    @MainActor
    private static func pinWindowSize(_ size: CGSize) {
        for scene in scenes() {
            scene.sizeRestrictions?.minimumSize = size
            scene.sizeRestrictions?.maximumSize = size
        }
    }

    @MainActor
    private static func capture(name: String) {
        let all = scenes()
        guard let scene = all.first(where: { $0.activationState == .foregroundActive }) ?? all.first,
              let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first else {
            print("SELFSHOT \(name) no window"); exit(1)
        }
        let bounds = window.bounds
        let format = UIGraphicsImageRendererFormat()
        format.scale = window.screen.scale
        let image = UIGraphicsImageRenderer(bounds: bounds, format: format).image { _ in
            window.drawHierarchy(in: bounds, afterScreenUpdates: true)
        }
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("selfshots")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? image.pngData()?.write(to: dir.appendingPathComponent("\(name).png"))
        let info = "bounds=\(Int(bounds.width))x\(Int(bounds.height)) scale=\(format.scale) "
            + "idiom=\(UIDevice.current.userInterfaceIdiom.rawValue) "
            + "mac=\(ProcessInfo.processInfo.isiOSAppOnMac) "
            + "sizeClass=\(window.traitCollection.horizontalSizeClass.rawValue)/\(window.traitCollection.verticalSizeClass.rawValue)"
        try? info.write(to: dir.appendingPathComponent("\(name).txt"), atomically: true, encoding: .utf8)
        print("SELFSHOT \(name) \(info)")
        exit(0)
    }
}
#endif

#if DEBUG && os(iOS)
/// `-spellingProbe`: prints, for each query, what the Quran tab's surah search returns. `direct`
/// says whether the ordinary search answered or the spelling fold had to. Read with `--console-pty`.
enum SpellingProbe {
    @MainActor
    static func runIfRequested() async {
        guard ProcessInfo.processInfo.arguments.contains("-spellingProbe") else { return }
        let data = QuranData.shared
        let deadline = Date().addingTimeInterval(40)
        while data.quran.count < 114 || data.surahSearchIndex.count < 114, Date() < deadline {
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        let queries = [
            "yaseen", "yasin", "yacine", "bakara", "baqra", "rehman", "rahmaan", "alrahman", "kehf",
            "kausar", "kevser", "lail", "quraish", "yousuf", "meryem", "noor", "mulk", "waqia", "vakia",
            "zariyat", "zilzal", "ikhlaas", "ihlas", "falak", "naas", "mudassir", "muzammil", "takasur",
            "jumma", "cuma", "casiye", "hucurat", "ambiya", "dhuha", "zuha", "fatah", "fateh", "tauba",
            "tevbe", "baraah", "bani israil", "tabarak", "amma", "dahr", "lahab", "tabbat", "inshirah",
            "tawhid", "joseph", "jonah", "mary", "noah", "abraham", "hamim sajdah", "iqra", "ilaf",
            // Must stay what they were: a working query, a number, a filter, and junk.
            "baqarah", "cow", "36", "makki", "xyz", "pizza", "chicago", "coca cola", "pacific",
            // Prophets no surah is named after: nothing, not whatever starts with the same letters
            // once every vowel reads as "a" ("musa" was al-Masad, al-Fatihah's al-Mathani, ...).
            "musa", "mūsā", "isa", "adam", "harun", "dawud", "sulaiman", "ayyub", "zakariya",
            // Half-typed names: the as-you-type tier must still reach them.
            "baqa", "rahm", "rehm", "yus", "ekhl", "kah", "keh", "mol", "tevb", "ebra", "ibra", "hujur",
            "anka", "mary", "mer", "fus", "zum", "waq", "vak", "naz", "shu"
        ]
        print("SPELLPROBE surahs=\(data.quran.count) curated=\(SurahSpelling.latin.count)")
        for query in queries {
            let found = data.filteredSurahs(query: query)
            let names = found.prefix(4).map { "\($0.id) \($0.nameTransliteration)" }.joined(separator: ", ")
            print("SPELLPROBE \"\(query)\" -> \(found.count)\(found.count > 4 ? " (first 4)" : ""): \(names)")
        }
        // The paths that ACT on one result. A wrong surah here is opened or played, not just listed,
        // so an ambiguous or merely similar name must come back nil.
        let single = ["al mumin", "al muminun", "ghafir", "yaseen", "rehman", "cuma", "baraah", "fatah",
                      "tabarak", "bani israil", "sajdah", "ha mim sajdah", "xyz"]
        for query in single {
            let resolved = data.resolveSurahIdentifier(query)
            var line = "SPELLPROBE one \"\(query)\" resolve=\(resolved.map { "\($0.id) \($0.nameTransliteration)" } ?? "nil")"
            if #available(iOS 16.0, *) {
                let siri = QuranPlaybackRouter.matchedSurah(for: query.normalizedSurahIntentQuery)
                line += " siri=\(siri.map { "\($0.id) \($0.nameTransliteration)" } ?? "nil")"
            }
            print(line)
        }
        // Exhaustive: an alias table can steal a lookup it was never meant to touch, because the
        // ordinary search matches by substring. Every standard name must still resolve to its own
        // surah, and every curated alias to its owner, through the resolver that ACTS on the answer.
        var stolen = 0, listed = 0
        for surah in data.quran {
            let resolved = data.resolveSurahIdentifier(surah.nameTransliteration)
            if resolved?.id != surah.id {
                stolen += 1
                print("SPELLPROBE STOLEN standard \(surah.id) \(surah.nameTransliteration) -> \(resolved.map { "\($0.id) \($0.nameTransliteration)" } ?? "nil")")
            }
            if !data.filteredSurahs(query: surah.nameTransliteration).contains(where: { $0.id == surah.id }) { listed += 1 }
        }
        var wrong = 0, missing = 0, total = 0
        for surah in data.quran {
            for alias in (SurahSpelling.latin[surah.id] ?? []) + (SurahSpelling.arabic[surah.id] ?? []) {
                total += 1
                let resolved = data.resolveSurahIdentifier(alias)
                if resolved == nil { missing += 1; print("SPELLPROBE UNRESOLVED \(surah.id) \"\(alias)\"") }
                else if resolved?.id != surah.id {
                    wrong += 1
                    print("SPELLPROBE WRONG \(surah.id) \"\(alias)\" -> \(resolved!.id) \(resolved!.nameTransliteration)")
                }
            }
        }
        print("SPELLPROBE standard names: \(stolen) stolen, \(listed) missing from their own list search, of \(data.quran.count)")
        print("SPELLPROBE aliases: \(wrong) resolve to the WRONG surah, \(missing) unresolved, of \(total)")
        print("SPELLPROBE done")
    }
}
#endif

#if DEBUG
/// `-openSecondWindow`'s once-per-process flag (every window runs the root's `.task`s).
@MainActor
enum DebugSecondWindow {
    static var requested = false
}
#endif
