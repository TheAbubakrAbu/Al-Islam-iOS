import SwiftUI
import CoreLocation
import UserNotifications

struct AdhanView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Prayer times and the location publish from `LiveState`, not `Settings` (see its comment).
    @ObservedObject private var live = LiveState.shared
    #if os(iOS)
    /// The flight being followed, if any (FlightMode.swift): in the air its board stands where the
    /// sky and the prayer list do.
    @ObservedObject private var flight = FlightMode.shared
    #endif

    @Environment(\.scenePhase) private var scenePhase
    // False while this view is being built behind the launch/splash cover; holds prompts until we're on screen.
    @Environment(\.appRevealed) private var appRevealed

    #if os(iOS)
    /// The Adhan settings sheet, and which screen it opens on: the gear opens the root, the Prayer
    /// Calculation and Distance From Home glance tiles open their own screens (see `handleGlance`).
    /// An item sheet, not a Bool plus a separate target: the content closure of an `isPresented`
    /// sheet was built with the target still at its old value (logged 2026-09-05), whereas an item
    /// sheet hands the content the exact value that presented it.
    @State private var settingsSheet: SettingsSheetTarget?
    /// The sheet a glance tile opened, if any.
    @State private var glanceSheet: GlanceSheet?
    /// The Qiblah compass over the whole screen (`QiblaViewer`), and where it was opened from: holding
    /// the location row's compass grows it out of that compass; the glance tiles and the Control
    /// Center control raise it from below. DEBUG launch argument `-openQiblaSheet` opens it on launch,
    /// the same way `-showBigQibla` expands the row compass (taps are not scriptable in the simulator).
    @State private var qiblaCover: QiblaCoverOrigin? = {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-openQiblaSheet") ? .elsewhere : nil
        #else
        nil
        #endif
    }()
    @Namespace private var qiblaZoom
    /// The calendar a glance tile pushed, if any (the two calendars are pushes, like the toolbar's).
    @State private var pushedCalendar: GlancePush?
    /// The Earth over the whole screen, from the glance card's Earth tile (`EarthViewer`).
    @State private var showingEarth = false
    /// The moon over the whole screen (`MoonViewer`): tonight's from the glance card's Moon tile, or the
    /// one either moon on the sky card shows.
    @State private var glanceMoon: MoonViewerRequest?
    /// The sky over the whole screen (`SkyViewer`), from a tap on the sky card; and whether its Stats
    /// button closed it, since the charts can only be pushed once it has gone.
    @State private var showsFullSky = false
    @State private var fullSkyWantsDay = false
    /// The flight's globe over the whole screen (`FlightGlobeViewer`), from the globe on its card.
    /// Holds the flight it opened on: read from `flight` instead, a landing emptied the screen and took
    /// its X with it.
    @State private var flightGlobe: FlightTimeline?
    /// Where the Earth and Moon tiles' globes, the sky card and its moons are, for their viewers to grow
    /// out of.
    @Namespace private var globeZoom
    /// iPad and Mac: what goes where in this window (`SideBySideColumns` keeps it current).
    @State private var plan = AdhanColumnPlan(window: WideLayout.windowSize)
    #endif
    /// DEBUG launch argument `-showBigQibla`: the location row opens with the 100 pt compass expanded
    /// (a tap toggles it and taps are not scriptable in the simulator), which is the only state that
    /// starts the heading updates and the GPS refinement burst.
    #if os(iOS)
    /// About Prayer (TabAbout.swift), from the About capsule under the location.
    @State private var showAbout = false
    /// "Pause for Today" from a prayer notification's button: which notifications to pause.
    @State private var showPauseDialog = false
    /// The Islam-tab resource a capsule at the end of the row under the location opened (TabAbout.swift).
    @State private var openResource: TabResource?
    #endif
    @State private var showBigQibla: Bool = {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-showBigQibla")
        #else
        false
        #endif
    }()
    #if os(watchOS)
    @State private var showTraveling = false
    #endif
    @State private var showAlert: AlertType?
    /// Whether the list is in front (between `onAppear` and `onDisappear`): the flag-driven presentation
    /// in `autoChangeFlagsDidChange` only fires while it is.
    @State private var isOnScreen = false
    #if os(iOS)
    /// The scheme the list's content keeps while the sky does not fill the tab (`skyPageContent`).
    @Environment(\.colorScheme) private var colorScheme
    #endif

    enum AlertType: Identifiable {
        case travelTurnOnAutomatic
        case travelTurnOffAutomatic
        case calculationAutomaticChanged
        case locationAlert
        case notificationAlert
        /// "Flight Mode On": it turned itself on in the air, and may be turned back off
        /// (`FlightPlan.startedItself`).
        case flightStarted

        /// The cards that answer a standing auto-change flag (as opposed to the permission nags).
        var isAutoChangeCard: Bool {
            switch self {
            case .travelTurnOnAutomatic, .travelTurnOffAutomatic, .calculationAutomaticChanged: return true
            case .locationAlert, .notificationAlert, .flightStarted: return false
            }
        }

        var id: Int {
            switch self {
            case .travelTurnOnAutomatic: return 1
            case .travelTurnOffAutomatic: return 2
            case .calculationAutomaticChanged: return 3
            case .locationAlert: return 4
            case .notificationAlert: return 5
            case .flightStarted: return 6
            }
        }
    }

    /// DEBUG launch argument `-openPrayerTracker`: the tab's root becomes the tracker's History &
    /// Insights page, which is otherwise only reachable by a tap - the way to screenshot it headlessly
    /// (see the launch-arg notes in Settings.init).
    private var opensPrayerTrackerDirectly: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-openPrayerTracker")
        #else
        return false
        #endif
    }

    /// DEBUG launch argument `-openQada`: the tab's root becomes Qada Prayers, as `-openPrayerTracker`
    /// does for the tracker (its doors are rows two pushes down).
    private var opensQadaDirectly: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-openQada")
        #else
        return false
        #endif
    }

    private var hoistsTrackerForDebug: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-adhanTrackerFirst")
        #else
        return false
        #endif
    }

    @ViewBuilder
    private var adhanRoot: some View {
        #if os(iOS)
        if opensPrayerTrackerDirectly {
            PrayerTrackerView()
        } else if opensQadaDirectly {
            QadaView()
        } else {
            adhanContent
        }
        #else
        adhanContent
        #endif
    }

    var body: some View {
        #if DEBUG
        let _ = LaunchClock.markOnce("adhan root: first body")
        #endif
        let _ = RenderCounter.hit("AdhanView")
        let _ = ChangePrinter.hit(Self.self)
        Group {
            #if os(iOS)
            if #available(iOS 16.0, *) {
                NavigationStack {
                    adhanRoot
                }
            } else {
                NavigationView {
                    adhanRoot
                }
                .navigationViewStyle(.stack)
            }
            #else
            WatchTabNavigation {
                adhanContent
            }
            #endif
        }
        .confirmationDialog(
            dialogTitle,
            isPresented: Binding(
                // Hold the prompt until the app is actually revealed - otherwise a calc/travel change detected
                // while AdhanView is still building behind the launch screen would pop a dialog over it. The
                // pending `showAlert` (or the standing flag via `nextAlertToPresent`) still presents at reveal.
                get: { showAlert != nil && appRevealed },
                set: { presented in
                    guard !presented else { return }
                    // ANY dismissal counts as seen - the system Cancel button and a tap outside included.
                    // Only the two action buttons used to clear the standing travel/calculation flags, so
                    // cancelling left the flag armed and the same dialog re-presented on every refresh,
                    // forever. Cancelling now means "accept what was auto-detected, silently."
                    // (Clearing again after an action button is a harmless no-op.)
                    switch showAlert {
                    case .travelTurnOnAutomatic, .travelTurnOffAutomatic:
                        settings.confirmTravelAutomaticChange()
                    case .calculationAutomaticChanged:
                        settings.confirmAutomaticCalculationChange()
                    // Ignore, Open Settings or a tap outside: quiet for a day, not until the next
                    // app open. Never Ask Again has already set its permanent flag.
                    case .locationAlert:
                        settings.snoozePermissionAlert(location: true)
                    case .notificationAlert:
                        settings.snoozePermissionAlert(location: false)
                    case .flightStarted:
                        // A tap outside keeps it, as it keeps a traveling mode that turned itself on.
                        // After "Turn Off" there is no flight left and this is a no-op. A turn later, so
                        // that holds whichever of the two the system runs first: were this to come before
                        // the button's own action, "Turn Off" would find a flight already kept and do
                        // nothing (2026-12-26).
                        #if os(iOS)
                        DispatchQueue.main.async { flight.keepAutomaticStart() }
                        #endif
                    default:
                        break
                    }
                    showAlert = nil
                }
            ),
            titleVisibility: .visible
        ) {
            alertActions
        } message: {
            alertMessage
        }
    }

    /// The reader's own choice (Prayer Settings' ON THE ADHAN TAB switch, or the folded header's trash),
    /// else the default: shown, except that Simple Mode shows it only to someone who marked a prayer in
    /// the last `SimpleMode.trackerWindowDays` (TabSections.swift, `TabSection.simpleModeHides`). The
    /// watch has no tracker section.
    #if os(iOS)
    private var showsTracker: Bool {
        settings.showsTabSection(.adhanTracker)
    }

    private var showsGlance: Bool {
        settings.showsTabSection(.adhanGlance)
    }

    /// iPad and Mac, in a window with room: the sky and the times on the left, the tracker and At a
    /// Glance on the right, so the whole day is on screen at once. One column stretched over 1,376 pt
    /// held a prayer's name and its time a hand apart, and left the glance wall under the fold
    /// (2026-12-15). With neither section shown (Simple Mode) there is nothing to put beside the times.
    private var sideColumnShown: Bool {
        plan.isWide && (showsTracker || showsGlance)
    }

    /// The tracker heads the right-hand column, unless the window is tall enough to hold it under the
    /// times and At a Glance is there to fill the column instead.
    private var trackerIsBeside: Bool {
        sideColumnShown && !(plan.isTall && showsGlance)
    }

    /// The glance wall, which can be put away (TabSections.swift). Under the times on a phone it is one
    /// row that opens in place (`GlanceDoor`); beside them on a wide window it has the room, so it stands
    /// open there and folds from its header, as it does in the air, where its tiles are the plane's.
    /// Folded or closed, the card is not in the List at all.
    @ViewBuilder
    private var glanceSection: some View {
        if showsGlance, !sideColumnShown, flightBoard == nil {
            let isOpen = settings.tabSectionDoorOpen(.adhanGlance)
            Section {
                GlanceDoor(isOpen: isOpen)
                if isOpen { GlanceCard(onSelect: handleGlance, globeZoom: globeZoom) }
            }
        } else if showsGlance {
            Section(header: TabSectionHeader(.adhanGlance)) {
                if settings.tabSectionExpanded(.adhanGlance) {
                    // In the air its tiles are the plane's (`GlanceCard.flight`).
                    GlanceCard(onSelect: handleGlance, globeZoom: globeZoom, flight: flightBoard)
                }
            }
        }
    }
    #endif

    #if os(iOS)
    /// The sky under the whole tab (`Settings.skyFillsAdhanTab`, SkyPageBackground.swift): only with
    /// the sky on and something to paint it from, like the card itself.
    private var fillsSky: Bool {
        settings.showSkyView && settings.skyFillsAdhanTab && live.prayers != nil && live.currentLocation != nil
    }

    /// The prayer list's layout: the key `PrayerList` draws from and Prayer Settings' Prayer Times Layout
    /// row writes. The watch always draws tiles, so the choice is the phone's alone.
    @AppStorage("prayerDisplayModeV2") private var prayerDisplayModeRawValue: String = PrayerList.PrayerDisplayMode.standard.rawValue

    /// The Prayer and Hijri calendars as capsules under the location (Abu, 2026-12-01: "for adhan add the
    /// other two buttons from the top left"). They lived in the ⋯ menu from 2026-10-11 (he kept them there
    /// on 2026-11-24 when the other tabs' doors became capsules) and left it now, as those doors did: a
    /// door is offered once per screen. Pushed through `GlanceCalendarPushes`, the same doors the glance
    /// tiles use, so a capsule and a tile can never stack two pushes. The capsule gives the haptic.
    /// (Qada Prayers was a capsule here for an afternoon; Abu, 2026-12-06: "put it in prayer tracker".
    /// It is a row of the PRAYER TRACKER section now, `PrayerTrackerSection`.)
    ///
    /// Stats leads them (Abu, 2026-12-14: "make it easy to view the new screen u made maybe also
    /// make it as a top button with about and whatnot"): until then only the four day tiles in At a
    /// Glance opened it. Every tab's door to its charts has this one name and symbol since 2026-12-16 (Abu:
    /// "a consistent name for it everywhere", then "maybe call it charts or stats").
    ///
    /// AR leads them all (Abu, 2026-12-26: "have all 3 be in AR mode for where about and tutorial are"): the
    /// Qiblah's and the sky's AR views had only the doors on their full-screen pages, which nobody finds
    /// untold. The capsule opens the page that lists every AR view (ARHubPage.swift).
    private var calendarCapsules: [TabDoorCapsule] {
        [
            TabDoorCapsule(ARAvailability.doorTitle, systemImage: ARAvailability.doorSymbol, tint: settings.adhanInk(.place)) {
                if !showAbout, openResource == nil { openResource = .arViews }
            },
            TabDoorCapsule(String(localized: "Stats"), systemImage: "chart.bar.xaxis", tint: settings.adhanInk(.stats)) {
                if pushedCalendar == nil { pushedCalendar = .dayAndNight }
            },
            TabDoorCapsule(String(localized: "Prayer Calendar"), systemImage: "calendar", tint: settings.adhanInk(.calendar)) {
                if pushedCalendar == nil { pushedCalendar = .prayerCalendar }
            },
            TabDoorCapsule(String(localized: "Hijri Calendar"), systemImage: "moon.stars", tint: settings.adhanInk(.calendar)) {
                if pushedCalendar == nil { pushedCalendar = .hijriCalendar }
            },
        ]
    }

    /// The tab's ⋯ More menu: the Tutorial (also a capsule; the tutorial's closing card names this menu), then
    /// how the tab looks, open, each look under its own small picture: the prayer list's six layouts (a submenu
    /// from 2026-10-11 to 2026-12-22), with the countdown's three under them; then the notifications. The two
    /// calendars it held are capsules under the location now (`calendarCapsules`).
    @ViewBuilder
    private var adhanMoreItems: some View {
        TutorialMenuItem(tab: .adhan)

        Divider()

        MenuChoiceRows(
            String(localized: "Prayer Times Layout"),
            choices: PrayerList.PrayerDisplayMode.allCases.map {
                MenuChoice($0.rawValue, $0.displayName, systemImage: $0.menuSymbol)
            },
            selection: (PrayerList.PrayerDisplayMode(rawValue: prayerDisplayModeRawValue) ?? .standard).rawValue
        ) { prayerDisplayModeRawValue = $0 }

        countdownRow

        Divider()

        NotificationPauseMenu()

        Button {
            settings.hapticFeedback()
            if !isPresentingOver { settingsSheet = .notifications }
        } label: {
            Label("Notification Settings", systemImage: "bell.badge")
        }
    }

    /// The countdown's three looks in one row, as the reader's List, Pages and Printed PDF are (Abu, 2026-12-21:
    /// "instead of making it a menu just have the three of them be in the same row"). It led the menu for an hour;
    /// "put it at the bottom of the menu not the top": the card's own button goes through the same three, so the
    /// row sits low, above the notifications.
    private var countdownRow: some View {
        MenuChoiceRows(
            String(localized: "Countdown"),
            choices: SkyCountdownStyle.allCases.map { MenuChoice($0, $0.title, systemImage: $0.symbol) },
            selection: SkyCountdownStyle.chosen
        ) { style in
            withAnimation(.easeInOut(duration: 0.3)) { style.choose() }
        }
    }
    #endif

    #if os(iOS)
    /// Where you are, how long is left, the day's times (Abu, 2026-12-22, the motto on this tab first:
    /// "I like trial"). The tracker follows once a prayer has been marked, and At a Glance waits behind
    /// one row, so what most people open the tab for is on the first screen.
    @ViewBuilder
    private var phoneSections: some View {
                // Date/location and the sky are their own sections again - sharing one made the sky's rounded
                // card fight the rows above it. `compactListSectionSpacing` below closes the gap between them
                // so they still read as one stacked header rather than two floating islands.
                Section {
                    DateAndLocationSection(showBigQibla: $showBigQibla, isCovered: coversWholeScreen,
                                           qiblaZoom: qiblaZoom,
                                           openCityTimes: { handleGlance(.cityPrayerTimes) }) {
                        if !isPresentingOver { qiblaCover = .compass }
                    }

                    // The tab's doors under the location (Abu, 2026-12-01: "for adhan add something
                    // similar underneath location"): Tutorial and About first, as on every tab, then the
                    // two calendars, which left the ⋯ menu for it ("for adhan add the other two buttons
                    // from the top left").
                    TabCapsuleRow(tab: .adhan, doors: calendarCapsules, underTiles: true,
                                  openResource: { resource in if !showAbout, openResource == nil { openResource = resource } }) { showAbout = true }
                }

                if let board = flightBoard {
                    // In the air (FlightMode.swift): the sky, the countdown and the list below are
                    // all drawn for a place on the ground, and the aircraft is not at it. The
                    // flight's own board stands in their place until it lands, led by a countdown
                    // on the flight's own times.
                    FlightBoardSections(timeline: board, open: openFlightMode, learnMore: openFlightExplainer,
                                        globeZoom: globeZoom,
                                        openGlobe: { if !isPresentingOver { flightGlobe = board } })
                    travelingSection
                    if showsTracker, !trackerIsBeside { PrayerTrackerSection() }
                } else {
                    if settings.showSkyView, live.prayers != nil, live.currentLocation != nil {
                        Section {
                            SkyView(pageSky: fillsSky, height: plan.skyHeight, onOpenDay: {
                                if pushedCalendar == nil { pushedCalendar = .dayCharts }
                            }, zoom: globeZoom, isCovered: coversWholeScreen,
                            onOpenFullSky: { if !isPresentingOver { showsFullSky = true } },
                            onOpenMoon: { request in if !isPresentingOver { glanceMoon = request } })
                                .listRowBackground(Color.clear)
                        }
                    }

                    // The tracker is its own section directly beneath the times: marking prayers is a
                    // different activity from reading them, and it carries its own header, streak and
                    // history entry point (see PrayerTrackerView.swift). The DEBUG launch argument
                    // `-adhanTrackerFirst` hoists it above the times, so the card can be screenshotted
                    // without scrolling (there is no scroll tooling for the simulator).
                    // On a wide iPad or Mac window it heads the second column instead.
                    Group {
                        if hoistsTrackerForDebug, !trackerIsBeside {
                            if showsTracker { PrayerTrackerSection() }
                            prayersSection
                        } else {
                            prayersSection
                            if showsTracker, !trackerIsBeside { PrayerTrackerSection() }
                        }
                    }
                }

                // (Need a Hand? sat here, between the tracker and the glance wall, until 2026-12-01:
                // it is a capsule in the row under the location now, HelpDoors.swift.)

                if !sideColumnShown { glanceSection }
    }

    #endif

    private var adhanContent: some View {
        List {
            Group {
                #if os(iOS)
                phoneSections
                #else
                // Watch: the countdown and prayer times come first (that's the whole reason you raised your
                // wrist), then one compact card holding the date, the city and the Qibla - three separate
                // full-width rows was most of a screen's worth of scrolling for information you glance at.
                prayersSection

                Section {
                    watchPlaceCard
                        .listRowInsets(EdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 8))
                }
                #endif
            }
            .themedListRowBackground()
            #if os(iOS)
            // Under the whole-tab sky the rows are its glass and the content draws light-on-dark. On
            // the content, never the List: the sheets below would inherit the dark scheme otherwise.
            .skyPageContent(active: fillsSky, scheme: colorScheme)
            #endif
        }
        #if os(iOS)
        .modifier(SideBySideColumns(onResize: { size in
            let fitting = AdhanColumnPlan(window: size)
            if fitting != plan { plan = fitting }
        }, showsSide: sideColumnShown) {
            Group {
                if showsTracker, trackerIsBeside { PrayerTrackerSection() }
                glanceSection
            }
            .themedListRowBackground()
            .skyPageContent(active: fillsSky, scheme: colorScheme)
        })
        // Paused under a full-screen picture too: nothing takes a tab's page off screen when a cover goes
        // over it, so the page's stars went on turning under a sky nobody could see through (2026-12-26).
        .skyPageFill(active: fillsSky, paused: !isOnScreen || coversWholeScreen)
        .pushDestination(isPresented: $showAbout) { TabAboutView(tab: .adhan) }
        // The row's Adhan Resources capsule: the page listing the related resources (TabAbout.swift).
        .pushDestination(item: $openResource) { TabResourceScreen(resource: $0) }
        #endif
        // Sections stay separate but sit close together, so the header cards stack instead of drifting apart.
        #if os(watchOS)
        .watchTightSections()
        // The card, the traveling line and the tiles are each a row of their own height.
        .environment(\.defaultMinListRowHeight, 1)
        #endif
        .compactListSectionSpacing()
        // The prayer coming in, kept by the tab. The countdown's own timer did this alone, and a List
        // drops a row that has scrolled far off: with the page scrolled down to the tracker as Maghrib
        // came in, its circle stayed dimmed ("Can be marked once Maghrib begins") and the list's
        // highlight and the Hijri date stayed on the old prayer until the page was scrolled back up
        // (2026-12-26). A quarter second past the time, so current and next resolve on its far side;
        // ended with the tab, started again with it.
        .task(id: live.nextPrayer?.time) {
            guard let boundary = live.nextPrayer?.time else { return }
            let wait = boundary.timeIntervalSinceNow + 0.25
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            guard !Task.isCancelled else { return }
            settings.updateCurrentAndNextPrayer()
            settings.updateDates()
        }
        .refreshable {
            // A manual refresh means "where am I NOW" - force a fresh fix, not just a re-geocode of the
            // stored coordinates (which, after a flight, faithfully re-resolved the departure city).
            settings.refreshLocationIfStale(olderThan: 30)
            prayerTimeRefresh(force: true)
        }
        // No GPS burst from the tab any more. It used to start a 25 s `kCLLocationAccuracyBest` burst on
        // every appear and activation, and each fix it accepted published `currentLocation` inside an
        // animation. A stale fix gets one cheap one-shot `requestLocation` instead (no-op when the last
        // commit is under five minutes old); only the expanded Qibla compass starts the burst.
        .onAppear {
            isOnScreen = true
            if appRevealed {
                #if os(iOS)
                openPendingQiblaIfAny()
                #endif
                arrivalRefresh()
                settings.refreshLocationIfStale()
            } else {
                // Behind the launch cover (this is the initial tab): compute today's list from the
                // stored location so the tab is right when the cover lifts, but no notification
                // round trip or prompt (a system alert over the launch screen) and no location work
                // yet. `.onChange(of: appRevealed)` runs both the moment we are on screen.
                settings.fetchPrayerTimes()
            }
        }
        .onChange(of: appRevealed) { revealed in
            guard revealed else { return }
            LaunchClock.mark("adhan root: reveal refresh")
            // The watch's location question waits for this tab to be in front; the refresh runs either
            // way, as it always has (off screen: a learner's welcome lands on the Islam tab).
            if isOnScreen {
                #if os(iOS)
                openPendingQiblaIfAny()
                #endif
                arrivalRefresh()
            } else {
                prayerTimeRefresh(force: false)
            }
            settings.refreshLocationIfStale()
        }
        .onDisappear {
            isOnScreen = false
            settings.endLocationRefinement()
        }
        .onChange(of: scenePhase) { newScenePhase in
            // `AppLifecycle` already refreshes a stale fix on activation.
            if newScenePhase == .active {
                #if os(iOS) && HAS_WEATHER
                if isOnScreen, !settings.showSkyView { SkyWeatherStore.shared.refreshIfNeeded() }
                #endif
                prayerTimeRefresh(force: false)
            }
        }
        // The dialog is presented from two places: the completion of a prayer refresh (see
        // `prayerTimeRefresh`), a beat later, and - only while this list is in front - a change of the
        // standing travel/calculation flags (`autoChangeFlagsDidChange`). The second catches the common
        // case: the launch refresh completes on the STORED location, and the fresh fix that flips the
        // verdict lands a second later. Without it the card waited for the next refresh, and a card
        // already up kept showing the previous verdict (a "returned home" card in Las Vegas, reproduced
        // 2026-09-13). An earlier blanket `.onChange` re-presented forever because Cancel left the flag
        // armed; every dismissal clears the flags now, so a flag only ever changes on a real verdict, and
        // a change that happens while you're away still waits for the next refresh, announced once.
        .onChange(of: settings.travelTurnOnAutomatic) { _ in autoChangeFlagsDidChange() }
        .onChange(of: settings.travelTurnOffAutomatic) { _ in autoChangeFlagsDidChange() }
        .onChange(of: settings.calculationAutoChanged) { _ in autoChangeFlagsDidChange() }
        #if os(iOS)
        // Flight Mode turned itself on: whether to keep it is asked here, on the tab whose times it
        // changed, and only while the tab is in front (`flightStartedDidChange`).
        .onChange(of: flight.plan?.startedItself) { started in flightStartedDidChange(started == true) }
        // A card held back while a sheet or a full-screen picture was up is raised once that has gone.
        .onChange(of: isPresentingOver) { isUp in
            guard !isUp else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { presentStandingAlert() }
        }
        #endif
        .tabRootTitle("Al-Adhan")
        #if os(iOS)
        .toolbar {
            // The leading slot is the ⋯ More menu, in both modes (Abu, 2026-10-11: "for prayer have it
            // contain a menu to switch between tiles and grid and whatnot"): the two calendars, then the
            // prayer list's layout, which until then was a picker in the PRAYER TIMES header. The gear
            // keeps the trailing slot. Leading tints the first accent, trailing the second, the same
            // split the app uses for sections.
            ToolbarItem(placement: .navigationBarLeading) {
                TabMoreMenu(tint: settings.adhanInk(.words)) { adhanMoreItems }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    settings.hapticFeedback()
                    // One sheet at a time: the glance sheets and this one are two `.sheet` bridges on
                    // the same List, and raising this one while the Qibla sheet was coming up (a
                    // Control Center tap, then the gear within a second) left SwiftUI holding a second
                    // sheet it could never show ("only presenting a single sheet is supported", logged
                    // on every update for the rest of the session; the stress walk, 2026-10-12).
                    guard !isPresentingOver else { return }
                    settingsSheet = .root
                } label: {
                    Image(systemName: "gear")
                }
                .tint(settings.adhanInk(.words))
                .accessibilityLabel("Adhan Settings")
            }
        }
        // Closing a sheet opened from this tab is a natural break for the review prompt (AppReview.swift),
        // here and on the glance sheets below. Not the Qibla sheet: whoever closes that is about to pray.
        .sheet(item: $settingsSheet, onDismiss: { AppReviewManager.shared.notePause() }) { target in
            // Traveling Mode and Prayer Calculation open AS the sheet's page, already there as it slides
            // up. Pushed onto the settings root a beat after appear, the root showed first and the page
            // switched in mid-slide (Abu, 2026-10-31: "it opens glitchy").
            SheetNavigationContainer {
                if target == .travelingExplainer {
                    TravelingModeExplainer(answersCard: true)
                } else if target == .travelingGuide {
                    TravelingModeExplainer(asSheet: true)
                } else if target == .flightExplainer {
                    FlightModeExplainer(asSheet: true)
                } else if target == .notifications {
                    NotificationSettingsSheet()
                } else {
                    SettingsAdhanView(
                        showNotifications: true,
                        presentedAsSheet: true,
                        standalonePage: target.page
                    )
                }
            }
            .smallMediumSheetPresentation()
        }
        // On the List, not on the glance row: the row is lazy and sits at the bottom of the tab, so a
        // destination declared there does not exist until the row has scrolled on screen.
        .modifier(GlanceCalendarPushes(pushed: $pushedCalendar))
        // The Control Center Qibla control, on the List for the same reason (`openQiblaFromControl`).
        .onReceive(AppNavigation.shared.$pendingAdhan) { target in
            guard let target else { return }
            // The tab itself was asked for (a prayer widget, the Prayer Times control, a notice whose card waits
            // on the list): a page of this tab's own left open over it is closed, as the Quran tab does. The tap
            // landed on that old page (2026-12-26).
            if target == .tab {
                if appRevealed {
                    pushedCalendar = nil
                    showAbout = false
                    openResource = nil
                }
                return
            }
            // The tab switch (MainTabView) and this publish land in one update: with the tab not in
            // the window yet, a sheet raised now is deferred by SwiftUI with a fault ("A sheet was
            // presented but its presenter is not yet in the window"; the stress walk, 2026-10-13).
            // The target stays pending, and `onAppear` opens it once the tab is in front (behind the
            // launch cover, the reveal does).
            guard isOnScreen, appRevealed else {
                // A page of this tab's own is over the list (a calendar, About, a resource): back to the
                // list, whose return opens the request. Left pushed, the request waited under it, and
                // the compass or the pause dialog came up whenever the reader next went back, long after
                // the control was pressed (2026-12-25).
                if appRevealed, pushedCalendar != nil || showAbout || openResource != nil {
                    pushedCalendar = nil
                    showAbout = false
                    openResource = nil
                }
                return
            }
            openPendingQiblaIfAny()
        }
        .confirmationDialog(Text("Pause for Today"), isPresented: $showPauseDialog, titleVisibility: .visible) {
            ForEach(Settings.NotificationPause.offered, id: \.self) { kind in
                if settings.pauseEnd(kind) == nil {
                    Button(kind.pauseTitle) {
                        settings.hapticFeedback()
                        settings.pauseForToday(kind)
                    }
                } else {
                    Button(kind.resumeTitle) {
                        settings.hapticFeedback()
                        settings.resumePause(kind)
                    }
                }
            }
            Button("Notification Settings") {
                if !isPresentingOver { settingsSheet = .notifications }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Pauses until \(settings.formatDate(settings.endOfTodayForPause()))")
        }
        #if DEBUG
        // "-openHomeLocationMap": the Set Home City map as its sheet, after the reveal like a real tap
        // (screenshot runs of the map's floating bottom bar).
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-openHomeLocationMap") else { return }
            Task { @MainActor in
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 500_000_000)
                handleGlance(.homeLocation)
            }
        }
        #endif
        .sheet(item: $glanceSheet) { sheet in
            switch sheet {
            case .cityPrayerTimes:
                SheetNavigationContainer {
                    PrayerTimesMapView()
                        .environmentObject(settings)
                }
                .smallMediumSheetPresentation()
                .onDisappear { AppReviewManager.shared.notePause() }
            case .homeLocation:
                MapView(choosingPrayerTimes: false)
                    .environmentObject(settings)
                    .smallMediumSheetPresentation(startLarge: true)
                    .onDisappear { AppReviewManager.shared.notePause() }
            case .rakaahGuide:
                RakaahGuideSheet()
            case .weather:
                #if HAS_WEATHER
                WeatherDetailSheet()
                    .onDisappear { AppReviewManager.shared.notePause() }
                #else
                EmptyView()
                #endif
            }
        }
        // Full screen, like the moon (`MoonViewer`); on iOS 18 it grows out of the tile's globe.
        .fullScreenCover(isPresented: $showingEarth, onDismiss: { AppReviewManager.shared.notePause() }) {
            EarthViewer()
                .moonZoomTransition("earth", in: globeZoom)
        }
        // The Moon tile and the sky card's two moons open the same moon, grown out of the moon that was
        // touched (iOS 18).
        .fullScreenCover(item: $glanceMoon, onDismiss: { AppReviewManager.shared.notePause() }) { request in
            MoonViewer(date: request.date, isLive: request.isLive)
                .moonZoomTransition(request.source, in: globeZoom)
        }
        // The flight's globe full screen, grown out of the one on its card (EarthGlobe.swift).
        .fullScreenCover(item: $flightGlobe) { timeline in
            FlightGlobeViewer(timeline: timeline)
                .moonZoomTransition("flightGlobe", in: globeZoom)
        }
        // The sky full screen, grown out of the card (iOS 18). Raised here and not by the card: see
        // `SkyView.onOpenFullSky`.
        .fullScreenCover(isPresented: $showsFullSky, onDismiss: {
            if fullSkyWantsDay {
                fullSkyWantsDay = false
                if pushedCalendar == nil { pushedCalendar = .dayCharts }
            } else {
                AppReviewManager.shared.notePause()
            }
        }) {
            SkyViewer(onOpenDay: {
                fullSkyWantsDay = true
                showsFullSky = false
            })
            .moonZoomTransition("sky", in: globeZoom)
        }
        // The compass full screen. Held in the location row it grows out of the compass that was held
        // (iOS 18) and shrinks back into it; from a tile or Control Center it rises, since there is no
        // one compass on screen for it to come from.
        .fullScreenCover(item: $qiblaCover, onDismiss: { AppReviewManager.shared.notePause() }) { origin in
            if origin == .compass {
                QiblaViewer()
                    .moonZoomTransition("qibla", in: qiblaZoom)
            } else {
                QiblaViewer()
            }
        }
        #if DEBUG
        // "-glanceAction <name>": fire a glance tile's action after the reveal, since tiles are not
        // tappable from simctl. Names: city, calculation, qibla, prayerCalendar, dayAndNight,
        // hijriCalendar, home, traveling, weather, rakahs, earth, moon. "stats" is the capsule's road to
        // the same page as dayAndNight, where the person's progress leads.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            guard let i = args.firstIndex(of: "-glanceAction"), args.indices.contains(i + 1) else { return }
            let action: GlanceAction? = {
                switch args[i + 1] {
                case "city": return .cityPrayerTimes
                case "calculation": return .prayerCalculation
                case "qibla": return .qibla(bearing: "19° NNE", distance: "8,198 mi (13,193 km)")
                case "prayerCalendar": return .prayerCalendar
                case "dayAndNight": return .dayAndNight
                case "hijriCalendar": return .hijriCalendar
                case "home": return .homeLocation
                case "traveling": return .travelingMode
                case "weather": return .weather
                case "rakahs": return .rakaahGuide
                case "earth": return .earth
                case "moon": return .moon
                default: return nil
                }
            }()
            let opensStats = args[i + 1] == "stats"
            guard action != nil || opensStats else { return }
            Task { @MainActor in
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 700_000_000)
                // A launch dialog (the calculation or traveling card, a permission question) can be up
                // for the first second or two after the reveal, and a sheet raised under it is refused
                // by UIKit ("Attempt to present ... which is already presenting"): wait for the screen
                // to be free, as the real tap on a tile always is.
                for _ in 0..<40 where ModalPresence.isPresenting {
                    try? await Task.sleep(nanoseconds: 300_000_000)
                }
                if let action { handleGlance(action) } else { pushedCalendar = .dayAndNight }
            }
        }
        #endif
        #endif
        // The columns hold their own width (`SideBySideColumns`).
        .applyConditionalListStyle(readingWidth: false)
    }

    #if os(iOS)
    /// A glance tile was tapped: sheets for the place, compass and settings screens, pushes for the
    /// two calendars (the same destinations the tab's own controls reach, so a tile is a shortcut,
    /// never a second copy of a screen).
    /// A Control Center Qibla request that arrived while this tab was off screen or behind the launch
    /// cover (see the `.onReceive` on the List): opened the moment the tab is in front.
    /// Not in the same breath as the tab itself (until 2026-12-16 it was): coming from an open surah the
    /// tab is in front before it is in the window, and SwiftUI drops a cover raised then, so the compass
    /// never came. The wait also lets a compass that was already up, which a link closes first, finish
    /// leaving, so it is not mistaken for something in the way.
    private func openPendingQiblaIfAny() {
        Task { @MainActor in
            // Both asked live. `.onReceive` runs this before the property holds the request, and
            // `.onChange(of: appRevealed)` hands this closure the view from before the reveal.
            await AppReveal.waitUntilRevealed()
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard isOnScreen else { return }
            openPendingNow()
        }
    }

    private func openPendingNow() {
        switch AppNavigation.shared.pendingAdhan {
        case .qibla:
            openQiblaFromControl()
        case .pauseNotifications:
            AppNavigation.shared.pendingAdhan = nil
            if !isPresentingOver { showPauseDialog = true }
        case .notificationSettings:
            AppNavigation.shared.pendingAdhan = nil
            if !isPresentingOver { settingsSheet = .notifications }
        case .tab, nil:
            break
        }
    }

    /// The Control Center "Open Qibla" control (ControlIntents), answered on this always-mounted list:
    /// the glance card that used to answer it is not on screen in Simple Mode, and as the last row of a
    /// lazy list it was not always built in Full Mode either. Cleared on arrival, so the control works
    /// a second time.
    private func openQiblaFromControl() {
        AppNavigation.shared.pendingAdhan = nil
        handleGlance(.qibla(bearing: nil, distance: nil))
    }

    /// Anything this tab has raised over itself. One at a time (see the gear button): a second request
    /// while one is up is dropped, the way a second tap on a door is dropped everywhere else in the app.
    private var isPresentingOver: Bool {
        settingsSheet != nil || glanceSheet != nil || coversWholeScreen
    }

    /// One of the full-screen pictures is up, so nothing under it can be seen.
    private var coversWholeScreen: Bool {
        qiblaCover != nil || showingEarth || glanceMoon != nil || showsFullSky || flightGlobe != nil
    }

    private func handleGlance(_ action: GlanceAction) {
        let sheetIsUp = isPresentingOver
        switch action {
        case .cityPrayerTimes:
            if !sheetIsUp { glanceSheet = .cityPrayerTimes }
        case .homeLocation:
            if !sheetIsUp { glanceSheet = .homeLocation }
        case .qibla:
            // The compass works out its own bearing and distance, so what the tile showed is not passed.
            if !sheetIsUp { qiblaCover = .elsewhere }
        // One calendar at a time: flipping to the other mid-push swaps two isPresented flags on one stack.
        case .prayerCalendar:
            if pushedCalendar == nil { pushedCalendar = .prayerCalendar }
        case .dayAndNight:
            if pushedCalendar == nil { pushedCalendar = .dayCharts }
        case .hijriCalendar:
            if pushedCalendar == nil { pushedCalendar = .hijriCalendar }
        case .prayerCalculation:
            if !sheetIsUp { settingsSheet = .prayerCalculation }
        case .travelingMode:
            if !sheetIsUp { settingsSheet = .travelingMode }
        case .weather:
            if !sheetIsUp { glanceSheet = .weather }
        case .rakaahGuide:
            if !sheetIsUp { glanceSheet = .rakaahGuide }
        case .earth:
            guard !sheetIsUp else { return }
            // In the air the Earth is the one with the plane on it.
            if let board = flightBoard { flightGlobe = board } else { showingEarth = true }
        case .flight:
            openFlightMode()
        case .moon:
            if !sheetIsUp { glanceMoon = MoonViewerRequest(date: Date(), isLive: true, source: "glanceMoon") }
        }
    }

    #endif

    @ViewBuilder
    private var prayersSection: some View {
        #if os(iOS)
        if live.prayers != nil && live.currentLocation != nil {
            // With the sky on, the countdown rides inside its card (see `SkyView.countdownStrip`). With the
            // sky off, it returns to being its own section - nothing is lost by turning the drawing off.
            if !settings.showSkyView {
                // Equatable-gated: the countdown invalidates itself via its own timer and Settings
                // observation, so re-runs of this body (sheet flags, scroll state) can skip it.
                PrayerCountdown(isCovered: coversWholeScreen)
                    .equatable()
                    #if HAS_WEATHER
                    // The sky card asks for the weather; with it hidden the widgets and the glance tiles went
                    // without after three hours (2026-12-26).
                    .onAppear { SkyWeatherStore.shared.refreshIfNeeded() }
                    #endif
            }
            // The Islamic date under way or coming this week, first beneath the countdown (Abu,
            // 2026-10-25: "when an event is coming or its an event put it in adhan ... above or below
            // prayer countdown"). See IslamicEventBanner.swift.
            eventSection
            // Traveling Mode and Flight Mode sit right under the countdown, above the list they explain,
            // on or asking (Abu, 2026-10-19: "smaller and simpler ... before or after prayer countdown";
            // 2026-12-24, of the flight's question, which led the tab: "put it underneath countdown").
            // With the sky on, the countdown rides in the sky card, so they are beneath it either way.
            travelingSection
            flightSection
            // Simple Mode's tutorial nudge (elsewhere the nudge is the door leading Need a Hand?), in the
            // notices' slot above the list it explains (and, before there are times to show, where the
            // list would be): TabTutorials.swift.
            TutorialNudgeSection(tab: .adhan)
            // Whatever permission is still missing, asked for right here (PermissionsSheet.swift).
            AdhanPermissionSection(hasTimes: true) { prayerTimeRefresh(force: false) }
            PrayerList()
        } else {
            // No times yet: "Turn On Location" stands where they would be.
            AdhanPermissionSection(hasTimes: false) { prayerTimeRefresh(force: false) }
            travelingSection
            flightSection
            TutorialNudgeSection(tab: .adhan)
        }
        #else
        if live.prayers != nil {
            PrayerCountdown()
                .equatable()
                // Here and not on the card: from inside the equality gate neither reaches the row.
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            // Right over the combined prayers, which need their reason in sight.
            if settings.travelingMode {
                watchTravelingRow
            }
            PrayerList()
        } else if appRevealed {
            watchNoTimesCard
        }
        #endif
    }

    #if os(iOS)
    /// The event row: today's or this week's Islamic date, opening the Hijri calendar (the same push
    /// the Moon and Next Islamic Date tiles make). Nothing near, no row.
    @ViewBuilder
    private var eventSection: some View {
        let moment = eventMoment
        if let occurrence = IslamicEventBanner.occurrence(now: moment.reference, nightsBegun: moment.nightsBegun,
                                                          settings: settings) {
            Section {
                IslamicEventBanner(occurrence: occurrence) { handleGlance(.hijriCalendar) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    /// The Hijri reference moment the banner reads the day from: after Maghrib with the date switch
    /// on it is already tomorrow, as the date row above says, and tonight's night has begun
    /// (`nightsBegun`). `-adhanToday` stands in for now (DEBUG).
    private var eventMoment: (reference: Date, nightsBegun: Bool) {
        var now = Date()
        #if DEBUG
        if let today = AdhanDebugClock.today { now = today }
        #endif
        let reference = settings.effectiveHijriReferenceDate(now: now)
        // From midnight to Fajr the night that began at yesterday's Maghrib is still on, and the civil
        // day already reads the Hijri date it is listed under. Without this "27th Night of Ramadan,
        // Tonight" left the banner at midnight, in the middle of that very night, and each of the last
        // ten nights read one too high until Fajr (2026-12-26).
        let nightStillOn = !Calendar.current.isDate(settings.currentTrackerDay(now: now), inSameDayAs: now)
        return (reference, reference != now || nightStillOn)
    }

    /// The traveling card: what Qasr changed and how far home is, or, far from home with the mode off,
    /// the question (see TravelingModeBanner.swift). "View Full Prayers" stays under the list.
    @ViewBuilder
    private var travelingSection: some View {
        if settings.showsTabSection(.adhanTraveling), settings.travelingMode || asksAboutTraveling {
            Section {
                TravelingModeBanner(openTravelSettings: { if !isPresentingOver { settingsSheet = .travelingMode } },
                                    learnMore: { if !isPresentingOver { settingsSheet = .travelingGuide } },
                                    changeHome: { handleGlance(.homeLocation) })
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    private var asksAboutTraveling: Bool {
        TravelingModeBanner.asks(home: settings.homeLocation, here: live.currentLocation,
                                 traveling: settings.travelingMode, automatic: settings.travelAutomatic)
    }
    #endif

    #if os(iOS)
    /// The flight's board, while the aircraft is in the air and there is a timeline to show.
    private var flightBoard: FlightTimeline? {
        flight.status == .inFlight ? flight.timeline : nil
    }

    /// Flight Mode outside the flight itself, as one card: the question while it is off and most likely
    /// wanted, the landing until it is put away, or a flight set up and still to leave (within a day: a
    /// flight typed in a week ahead says nothing until then), waiting to be found, or paused.
    @ViewBuilder
    private var flightSection: some View {
        if settings.showsTabSection(.adhanFlight) {
            if let offer = flight.offer {
                flightRow {
                    FlightOfferCard(offer: offer, turnedOn: {
                        // Once the card has left the list: the page asks where it lands.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { openFlightMode() }
                    }, learnMore: openFlightExplainer)
                }
            }
            if flight.status == .off, let arrival = flight.arrival {
                flightRow {
                    FlightModeBanner(kind: .arrived(arrival)) {
                        withAnimation(.easeInOut) { flight.arrival = nil }
                    }
                }
            } else if let kind = flightBannerKind {
                flightRow { FlightModeBanner(kind: kind, action: openFlightMode) }
            }
        }
    }

    private var flightBannerKind: FlightModeBanner.Kind? {
        switch flight.status {
        case .waiting:
            // On with nothing typed, and no fix in the air yet: the list below is still the ground's.
            return flight.plan.map { .waiting($0) }
        case .upcoming:
            guard let timeline = flight.timeline, timeline.takeoff.timeIntervalSinceNow < 24 * 60 * 60 else { return nil }
            return .upcoming(timeline)
        case .paused:
            return flight.plan.map { .paused($0) }
        case .off, .inFlight:
            return nil
        }
    }

    private func flightRow<Card: View>(@ViewBuilder _ card: () -> Card) -> some View {
        Section { card() }
            .transition(.opacity.combined(with: .move(edge: .top)))
    }

    /// Opens the Flight Mode page in the tab's settings sheet. One sheet at a time, as everywhere here.
    private func openFlightMode() {
        guard !isPresentingOver else { return }
        settingsSheet = .flightMode
    }

    /// The Learn More button under the flight's board: How Flight Mode Works, in the same one sheet.
    private func openFlightExplainer() {
        guard !isPresentingOver else { return }
        settingsSheet = .flightExplainer
    }

    /// Flight Mode turned itself on, or that was answered elsewhere (the Flight Mode page).
    private func flightStartedDidChange(_ started: Bool) {
        if !started {
            if showAlert?.id == AlertType.flightStarted.id { showAlert = nil }
            return
        }
        guard isOnScreen, appRevealed, scenePhase == .active else { return }
        presentStandingAlert()
    }
    #endif

    /// Raises whichever card is waiting, unless something is up: a dialog raised from under a sheet
    /// closes the sheet, in the middle of whatever was being typed into it.
    private func presentStandingAlert() {
        guard showAlert == nil else { return }
        #if os(iOS)
        guard !isPresentingOver else { return }
        #endif
        showAlert = nextAlertToPresent
    }

    #if os(watchOS)
    /// Traveling mode on the watch: one line between the countdown and the combined prayers. A tap opens
    /// what it means and the switch to the full prayers, which were a paragraph and a button under the
    /// tiles, a screen of scrolling before the date.
    private var watchTravelingRow: some View {
        Section {
            Button {
                settings.hapticFeedback()
                showTraveling = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "airplane")
                        .rotationEffect(.degrees(-30))
                        .accessibilityHidden(true)

                    Text("Traveling Mode")
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: 4)

                    if !settings.travelingShowFullPrayers {
                        Text("QASR")
                            .fixedSize()
                    }

                    if !WatchScreen.isNarrow {
                        Image(systemName: "chevron.forward")
                            .font(.system(size: 9, weight: .bold))
                            .opacity(0.7)
                            .accessibilityHidden(true)
                    }
                }
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .foregroundColor(settings.accentColor.accent1)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Capsule().fill(settings.accentColor.accent1.opacity(0.2)))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .accessibilityLabel(settings.travelingShowFullPrayers ? "Traveling mode on" : "Traveling mode on, Qasr prayers")
            .sheet(isPresented: $showTraveling) { watchTravelingSheet }
        }
    }

    private var watchTravelingSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Traveling Mode")
                    .font(.headline)
                    .foregroundColor(settings.accentColor.accent1)

                Button(settings.travelingShowFullPrayers ? "View Qasr Prayers" : "View Full Prayers") {
                    settings.hapticFeedback()
                    withAnimation { settings.travelingShowFullPrayers.toggle() }
                    showTraveling = false
                }
                .font(.footnote.weight(.semibold))
                .buttonStyle(.glassAction)

                PrayerList.travelingModeDescription
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
        .accentWashedBackground()
    }

    /// Before there is a place to work the times out for: what is missing, in the times' own spot.
    private var watchNoTimesCard: some View {
        Section {
            VStack(spacing: 4) {
                Image(systemName: "location.slash")
                    .font(.title3)
                    .foregroundColor(settings.accentColor.accent1)
                    .accessibilityHidden(true)
                Text("Turn On Location")
                    .font(.caption2.weight(.semibold))
                Text("Please enable location services to accurately determine prayer times.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
    }

    /// Date, city and Qiblah in one row: tonight's moon beside the Hijri date, the place under it, the
    /// compass on the right. A tap opens the compass to the width of the card, with the moon's name and
    /// the spot the bearing is worked out from under it.
    private var watchPlaceCard: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    if let hijriDate = settings.hijriDate {
                        watchPlaceLine(hijriDate.interfaceLine, color: settings.accentColor.accent1) {
                            let moon = MoonPhase.on(Date())
                            MoonPhaseGlyph(illumination: moon.illumination, isWaxing: moon.isWaxing)
                                .frame(width: 11, height: 11)
                        }
                    }

                    watchPlaceLine((live.prayers != nil ? live.currentLocation?.displayCity : nil) ?? String(localized: "No location"),
                                   color: .primary) {
                        Image(systemName: live.currentLocation != nil ? "location.fill" : "location.slash")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(settings.accentColor.accent1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if !showBigQibla {
                    qiblaCompass(size: 38)
                }
            }

            if showBigQibla {
                qiblaCompass(size: 92)

                let moon = MoonPhase.on(Date())
                VStack(spacing: 1) {
                    Text("\(moon.name) · \(moon.illuminationPercent)%")

                    // The exact spot the bearing was computed from - useful precisely when you are questioning
                    // whether the compass is pointing where it should.
                    if let location = live.currentLocation,
                       location.latitude != 1000, location.longitude != 1000 {
                        Text(formatCoordinates(
                            latitude: location.latitude,
                            longitude: location.longitude
                        ))
                        .monospacedDigit()
                        .foregroundColor(settings.accentColor.accent1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    }

                    Text("The compass may not be accurate on Apple Watch")
                        .foregroundColor(.secondary)
                        .padding(.top, 2)
                }
                .font(.footnote)
                .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        // The WHOLE card toggles the big compass - the gesture used to live only on the 44pt compass
        // image, leaving the date/city column (most of the row) dead to taps.
        .contentShape(Rectangle())
        .onTapGesture {
            settings.hapticFeedback()
            withAnimation { showBigQibla.toggle() }
        }
        .animation(.easeInOut, value: showBigQibla)
    }

    /// One line of the place card: its mark in a column of its own, so the date and the city line up.
    /// One line while it fits, then two: shrunk to one line, a long Hijri date was too small to read.
    private func watchPlaceLine<Mark: View>(_ text: String, color: Color, @ViewBuilder mark: () -> Mark) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            mark()
                .frame(width: 12)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                .accessibilityHidden(true)

            Text(text)
                .font(.footnote.weight(.medium))
                .foregroundColor(color)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
    }

    private func qiblaCompass(size: CGFloat) -> some View {
        QiblaView(size: size)
    }
    #endif

    /// The refresh as the tab comes in front. The phone asks for nothing here: its two permissions are
    /// asked for by the welcome's page and, after it, by this tab's own cards (`AdhanPermissionSection`,
    /// PermissionsSheet.swift), which replaced the permissions sheet and the daily dialogs on 2026-11-05.
    /// The watch has no cards, so it still asks: location first, then the refresh, which is where its
    /// notification question is asked, one system prompt at a time.
    private func arrivalRefresh() {
        #if os(iOS)
        prayerTimeRefresh(force: false)
        #else
        settings.requestLocationIfUndetermined {
            prayerTimeRefresh(force: false)
        }
        #endif
    }

    private func prayerTimeRefresh(force: Bool) {
        #if os(iOS)
        // An unanswered permission is left alone (the Turn On Notifications card is the one door to
        // the system prompt), and the cards hear what the Settings app changed while we were away.
        let asksNotifications = false
        Task { await PermissionAsker.shared.refresh() }
        #else
        let asksNotifications = true
        #endif
        settings.requestNotificationAuthorization(askIfUndetermined: asksNotifications) {
            settings.fetchPrayerTimes(force: force) {
                // The one place the confirmation is raised: after the refresh has actually settled, a beat
                // later so the list isn't still animating. `nextAlertToPresent` reads the standing flags, and
                // the dialog's buttons clear them - so it appears once, when you're looking at this screen.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    presentStandingAlert()
                }
            }
        }
    }

    /// A standing auto-change flag changed: keep `showAlert` in step with the flags. A card not yet chosen
    /// is presented now, but only while this list is in front. A card already chosen but not yet visible
    /// (behind the launch cover - the launch refresh picks from the stored location, and the fresh fix
    /// that flips the verdict lands before the cover lifts) is simply swapped. A card already on screen
    /// is dismissed and re-presented a beat later, because a presented confirmation dialog does not
    /// re-render its title and buttons in place. Flags cleared under a card (its own button, or the
    /// retirement in `checkIfTraveling`) take the card down. Permission nags are never presented from here.
    private func autoChangeFlagsDidChange() {
        let next = nextAlertToPresent.flatMap { $0.isAutoChangeCard ? $0 : nil }
        switch showAlert {
        case nil:
            guard isOnScreen, appRevealed, scenePhase == .active, next != nil else { return }
            presentStandingAlert()
        case .travelTurnOnAutomatic, .travelTurnOffAutomatic, .calculationAutomaticChanged:
            guard next?.id != showAlert?.id else { return }
            guard appRevealed else {
                showAlert = next
                return
            }
            showAlert = nil
            guard next != nil else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                guard showAlert == nil, let again = nextAlertToPresent, again.isAutoChangeCard else { return }
                showAlert = again
            }
        default:
            break
        }
    }

    // Keep alert selection in one place so refresh behavior is easy to follow.
    private var nextAlertToPresent: AlertType? {
        // Travel dialogs only on the device that owns the auto-check - never on a paired watch, where
        // the phone decides and these buttons would flip the just-synced value straight back.
        if settings.ownsTravelingModeAutoCheck {
            if settings.travelTurnOnAutomatic {
                return .travelTurnOnAutomatic
            }
            if settings.travelTurnOffAutomatic {
                return .travelTurnOffAutomatic
            }
        }
        // Likewise the calculation card: only on the device that owns the region detection. A paired watch
        // takes the phone's method, so its buttons would fight the value it was just handed.
        if settings.ownsAutomaticCalculationCheck, settings.calculationAutoChanged {
            return .calculationAutomaticChanged
        }
        #if os(iOS)
        // Turned itself on while another card was up, or while the tab was not in front.
        if flight.plan?.startedItself == true { return .flightStarted }
        #endif
        // The permission dialogs are the watch's alone since 2026-11-05: the phone shows a card in the
        // tab instead (`AdhanPermissionSection`). A dismissed one waits a day before it asks again
        // (`snoozePermissionAlert`).
        #if !os(iOS)
        let now = Date()
        if !settings.locationNeverAskAgain && settings.showLocationAlert
            && !SimpleMode.isSnoozed(until: settings.locationAlertSnoozedUntil, now: now) {
            return .locationAlert
        }
        if !settings.notificationNeverAskAgain && settings.showNotificationAlert
            && !SimpleMode.isSnoozed(until: settings.notificationAlertSnoozedUntil, now: now) {
            return .notificationAlert
        }
        #endif
        return nil
    }

    #if os(iOS)
    /// The card's third button. The sheet waits for the card to finish leaving: raised under a
    /// dialog that is still on its way out, UIKit refuses it ("already presenting").
    private func openTravelingExplainer() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            guard !isPresentingOver else { return }
            settingsSheet = .travelingExplainer
        }
    }
    #endif

    /// The automatic-change cards' copy lives in `Settings.AutoChangeCard`, shared with the settings
    /// sheet's copy of these dialogs.
    private var autoChangeCard: Settings.AutoChangeCard? {
        switch showAlert {
        case .travelTurnOnAutomatic: return settings.autoChangeCard(.travelOn)
        case .travelTurnOffAutomatic: return settings.autoChangeCard(.travelOff)
        case .calculationAutomaticChanged: return settings.autoChangeCard(.calculation)
        default: return nil
        }
    }

    private var dialogTitle: String {
        if let card = autoChangeCard { return card.title }
        switch showAlert {
        case .locationAlert:
            return String(localized: "Location Access Needed")
        case .notificationAlert:
            return String(localized: "Notifications Off")
        case .flightStarted:
            return String(localized: "Flight Mode On")
        default:
            return ""
        }
    }

    @ViewBuilder
    private var alertActions: some View {
        switch showAlert {
        // Accept first, put back second, no destructive red (see `AutoChangeCard`).
        case .travelTurnOnAutomatic:
            Button(settings.autoChangeCard(.travelOn).confirmTitle) {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    settings.confirmTravelAutomaticChange()
                }
            }

            Button(settings.autoChangeCard(.travelOn).overrideTitle) {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    settings.overrideTravelingMode(keepOn: false)
                }
            }

            // The first card only (`travelingModeExplained`): the explanation, which ends in these
            // same two answers. Taking it leaves the mode on, as dismissing the card does.
            #if os(iOS)
            if let explain = settings.autoChangeCard(.travelOn).explainTitle {
                Button(explain) {
                    settings.hapticFeedback()
                    openTravelingExplainer()
                }
            }
            #endif

        case .travelTurnOffAutomatic:
            Button(settings.autoChangeCard(.travelOff).confirmTitle) {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    settings.confirmTravelAutomaticChange()
                }
            }

            Button(settings.autoChangeCard(.travelOff).overrideTitle) {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    settings.overrideTravelingMode(keepOn: true)
                }
            }

        case .calculationAutomaticChanged:
            Button(settings.autoChangeCard(.calculation).confirmTitle) {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    settings.confirmAutomaticCalculationChange()
                }
            }

            Button(settings.autoChangeCard(.calculation).overrideTitle) {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    settings.overrideAutomaticCalculationKeepingPrevious()
                }
            }

        // The watch's alone, and no app can open the watch's Settings: the button there did nothing.
        case .locationAlert:
            #if os(iOS)
            Button("Open Settings") {
                settings.hapticFeedback()
                openAppSettings()
            }
            #endif
            Button("Never Ask Again", role: .destructive) {
                settings.hapticFeedback()
                settings.locationNeverAskAgain = true
            }
            Button("Ignore") {
                settings.hapticFeedback()
            }

        case .notificationAlert:
            #if os(iOS)
            Button("Open Settings") {
                settings.hapticFeedback()
                openAppSettings()
            }
            #endif
            Button("Never Ask Again", role: .destructive) {
                settings.hapticFeedback()
                settings.notificationNeverAskAgain = true
            }
            Button("Ignore") {
                settings.hapticFeedback()
            }

        case .flightStarted:
            // Accept first, put back second, as on the traveling card; then the one thing worth saying
            // to a flight that started itself.
            #if os(iOS)
            Button(String(localized: "Keep On")) {
                settings.hapticFeedback()
                flight.keepAutomaticStart()
            }
            Button(String(localized: "Turn Off")) {
                settings.hapticFeedback()
                withAnimation(.easeInOut) { flight.revertAutomaticStart() }
            }
            Button(String(localized: "Choose Where You Land")) {
                settings.hapticFeedback()
                flight.keepAutomaticStart()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { openFlightMode() }
            }
            #else
            EmptyView()
            #endif

        case .none:
            EmptyView()
        }
    }

    @ViewBuilder
    private var alertMessage: some View {
        switch showAlert {
        case .travelTurnOnAutomatic, .travelTurnOffAutomatic, .calculationAutomaticChanged:
            Text(autoChangeCard?.message ?? "")
        case .locationAlert:
            Text("Please go to Settings and enable location services to accurately determine prayer times.")
        case .notificationAlert:
            Text("Please go to Settings and enable notifications to be notified of prayer times.")
        case .flightStarted:
            Text(flightStartedMessage)
        case .none:
            EmptyView()
        }
    }

    /// The card's sentence: the evidence (so the change does not come from nowhere), then what changed.
    private var flightStartedMessage: String {
        #if os(iOS)
        let what = String(localized: "Prayer times now follow the plane, and Traveling Mode is on with it.")
        guard let fix = flight.plan?.anchor else { return what }
        let reading = fix.altitude.map {
            String(localized: "You are moving at \(FlightFormat.speed(fix.speed)), \(FlightFormat.altitude($0)) up.")
        } ?? String(localized: "You are moving at \(FlightFormat.speed(fix.speed)).")
        return "\(reading) \(what)"
        #else
        return ""
        #endif
    }

    #if os(iOS)
    private func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
    #endif
}

#if os(iOS)
/// At a Glance on a phone: one row that opens its tiles in place and stays as it was left. The wall of
/// tiles stood open at the foot of the tab until 2026-12-22, each one a shortcut to something the tab
/// already has. A hold offers to take it off the tab, as a folded section's trash does.
private struct GlanceDoor: View {
    private let settings = Settings.shared
    /// Its chip wears the accent, and nothing handed to it changes when the accent does.
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let isOpen: Bool
    @State private var confirmingRemove = false

    var body: some View {
        let chip = settings.adhanChip(.quiet)
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { settings.setTabSectionDoorOpen(.adhanGlance, !isOpen) }
        } label: {
            HStack(spacing: 12) {
                AccentIconChip(systemImage: "square.grid.2x2", tint: chip.fill, glyph: chip.glyph)
                VStack(alignment: .leading, spacing: 2) {
                    Text("At a Glance")
                        .font(.subheadline.weight(.semibold))
                    Text("Daylight, fasting, the night, the moon", comment: "What the At a Glance tiles on the Adhan tab are about")
                        .font(.footnote)
                        .foregroundStyle(Color.primary.opacity(0.75))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.6))
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOpen ? String(localized: "Expanded") : String(localized: "Collapsed"))
        .contextMenu {
            Button(role: .destructive) {
                settings.hapticFeedback()
                confirmingRemove = true
            } label: {
                Label("Remove", systemImage: "trash")
            }
        }
        .confirmsTabSectionRemoval(.adhanGlance, isPresented: $confirmingRemove)
    }
}
#endif

private struct DateAndLocationSection: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    #if os(iOS)
    @ObservedObject private var flight = FlightMode.shared
    #endif
    @Binding var showBigQibla: Bool
    /// A full-screen picture is over the tab, so the row's compass rests (`QiblaView.isCovered`).
    var isCovered = false
    #if os(iOS)
    /// What the full-screen compass grows out of: the row's own compass (`QiblaViewer`).
    let qiblaZoom: Namespace.ID
    /// The city's prayer times, on the tab's own sheet, so two sheets are never asked for at once.
    let openCityTimes: () -> Void
    /// The row's hold menu: the compass full screen.
    let openQibla: () -> Void
    #endif

    var body: some View {
        #if os(iOS)
        if flight.status == .inFlight, let timeline = flight.timeline {
            // In the air the phone's last city is not where the reader is: the aircraft's own place
            // stands in (FlightModeView.swift), the compass points from it, and the same direction
            // from the nose stands right under the compass (Abu, 2026-12-21, on a real flight: the
            // two agreed).
            FlightLocationRow(timeline: timeline) {
                RowCompass(isBig: showBigQibla, toggle: toggleQibla, isCovered: isCovered, open: openQibla,
                           zoom: qiblaZoom)
            }
            .animation(.easeInOut, value: showBigQibla)
            .onTapGesture(perform: toggleQibla)
            FlightQiblaRow(timeline: timeline)
        } else {
            CurrentLocationRow(showBigQibla: showBigQibla, isCovered: isCovered, toggleQibla: toggleQibla,
                               openCityTimes: openCityTimes, openQibla: openQibla, qiblaZoom: qiblaZoom)
                .animation(.easeInOut, value: showBigQibla)
                .onTapGesture(perform: toggleQibla)
        }
        #else
        if let hijriDate = settings.hijriDate {
            HijriDateRow(hijriDate: hijriDate)
        }
        CurrentLocationRow(showBigQibla: showBigQibla, toggleQibla: toggleQibla)
            .animation(.easeInOut, value: showBigQibla)
        #endif
    }

    private func toggleQibla() {
        withAnimation {
            settings.hapticFeedback()
            showBigQibla.toggle()
        }
    }

}

#if os(watchOS)
/// The date in a row of its own, on the watch. A phone says it under the place (`CurrentLocationRow`,
/// 2026-12-22; `FlightLocationRow`, 2026-12-24), and the Hijri Calendar the row opened there is a capsule.
private struct HijriDateRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    let hijriDate: HijriDate

    var body: some View {
        Text(hijriDate.interfaceLine)
            .font(.footnote)
            .foregroundColor(settings.accentColor.color)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}
#endif

/// The compass at the end of the location row, on the ground and in the air: 50 points, or 100 once
/// the row has been tapped.
private struct RowCompass: View {
    let isBig: Bool
    let toggle: () -> Void
    var isCovered = false
    #if os(iOS)
    /// The compass full screen, which grows out of this one.
    let open: () -> Void
    let zoom: Namespace.ID
    #endif

    var body: some View {
        QiblaView(size: isBig ? 100 : 50, isCovered: isCovered)
            #if os(iOS)
            .moonZoomSource("qibla", in: zoom)
            #endif
            .padding(.leading)
            .padding(.trailing, 4)
            // The whole row toggles the big compass, which VoiceOver could not find: the
            // compass is the control it announces.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Qiblah Compass")
            .accessibilityValue(isBig ? "Expanded" : "Collapsed")
            .accessibilityHint(isBig ? "Shows the small compass" : "Shows the large compass and your coordinates")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { toggle() }
            #if os(iOS)
            // Holding the compass opens it full screen at once, before the row's menu can
            // (`QiblaHold`); VoiceOver gets the same as a named action.
            .modifier(QiblaHold {
                Settings.shared.hapticFeedback()
                open()
            })
            .accessibilityAction(named: Text("Full Screen")) { open() }
            #endif
    }
}

private struct CurrentLocationRow: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @Environment(\.appearance) private var appearance
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Prayer times and the location publish from `LiveState`, not `Settings` (see its comment).
    @ObservedObject private var live = LiveState.shared
    /// The altitude publishes by itself (`LiveAltitude`): this row is its one reader.
    @ObservedObject private var liveAltitude = LiveAltitude.shared
    @Environment(\.dynamicTypeSize) private var typeSize

    let showBigQibla: Bool
    var isCovered = false
    /// The row's tap (big compass on and off), handed down so VoiceOver can reach it from the compass.
    var toggleQibla: () -> Void = {}
    #if os(iOS)
    var openCityTimes: () -> Void = {}
    /// The compass full screen: the first item of the row's hold menu, and VoiceOver's action.
    var openQibla: () -> Void = {}
    /// The full-screen compass grows out of this one.
    let qiblaZoom: Namespace.ID
    /// Whether a location was refused or is only on its way.
    @ObservedObject private var asker = PermissionAsker.shared
    #endif
    #if DEBUG
    @State private var showingWidgetGallery = false
    private static var widgetGalleryOpened = false

    /// The `-widgetGallery <page>` argument, read when the cover is built rather than held in state: this
    /// row is re-created by the list between its first appearance and the reveal, and a fresh state
    /// presented its default page.
    private static var widgetGalleryPage: String {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-widgetGallery"),
              arguments.indices.contains(index + 1), !arguments[index + 1].hasPrefix("-") else { return "glance" }
        return arguments[index + 1]
    }
    #endif

    var body: some View {
        let _ = RenderCounter.hit("CurrentLocationRow")
        let _ = ChangePrinter.hit(Self.self)
        // The big compass goes under the words at the accessibility text sizes: beside them it left the city a
        // column so narrow that its name broke inside its words, "South ern Penin sula" (2026-12-25).
        let stacks = showBigQibla && typeSize.isAccessibilitySize
        let layout = stacks ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout())
        VStack(alignment: .leading, spacing: 8) {
            layout {
                VStack(alignment: .leading, spacing: 6) {
                    locationLabel
                    coordinatesLabel
                }

                if !stacks { Spacer() }

                Group {
                    #if os(iOS)
                    RowCompass(isBig: showBigQibla, toggle: toggleQibla, isCovered: isCovered, open: openQibla,
                               zoom: qiblaZoom)
                    #else
                    RowCompass(isBig: showBigQibla, toggle: toggleQibla)
                    #endif
                }
                .frame(maxWidth: stacks ? .infinity : nil)
            }
            .foregroundColor(.primary)
            .font(.subheadline)
            .contentShape(Rectangle())

            #if os(watchOS)
            Text("Compass may not be accurate on Apple Watch")
                .font(.caption2)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
            #endif
        }
        #if os(iOS)
        #if DEBUG
        // "-openCityPrayerTimes": open the City Prayer Times sheet on appear (screenshot runs).
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-openCityPrayerTimes") {
                // After the reveal, like a real tap: presenting during the under-cover tab walk
                // presents from a detached NavigationStack (UIKit assert in the log).
                Task { @MainActor in
                    await AppReveal.waitUntilRevealed()
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    openCityTimes()
                }
            }
        }
        // "-widgetGallery <page>": every Adhan widget layout at its real size, for screenshot runs
        // (see WidgetGalleryView for the pages and `-widgetCity`). Presented after the reveal, like
        // the sheet above; once, since this row re-appears as the list scrolls.
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-widgetGallery"), !Self.widgetGalleryOpened else { return }
            Self.widgetGalleryOpened = true
            Task { @MainActor in
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 500_000_000)
                showingWidgetGallery = true
            }
        }
        .fullScreenCover(isPresented: $showingWidgetGallery) {
            if #available(iOS 16.0, *) {
                WidgetGalleryView(page: Self.widgetGalleryPage)
            }
        }
        #endif
        #endif
    }

    #if os(iOS)
    /// The compass as the first item of the row's hold menus, where its own hold cannot beat the menu
    /// to the touch (before iOS 18, see `QiblaHold`).
    @ViewBuilder
    private var legacyFullscreenItem: some View {
        if #available(iOS 18.0, *) {
            EmptyView()
        } else {
            Button {
                settings.hapticFeedback()
                openQibla()
            } label: {
                Label("Full Screen", systemImage: "arrow.up.left.and.arrow.down.right")
            }

            Divider()
        }
    }
    #endif

    @ViewBuilder
    private var locationLabel: some View {
        #if os(iOS)
        // Where and when on one line: the city over the Hijri date, which had a row each until
        // 2026-12-22. A tap opens the city's prayer times; the compass beside it keeps its own tap.
        if let currentLoc = live.currentLocation {
            Button {
                settings.hapticFeedback()
                openCityTimes()
            } label: {
                placeAndDate(currentLoc.displayCity, symbol: "location.fill")
                    .contentShape(Rectangle())
                    // In a List a row's context menu answers a hold ANYWHERE on the row, the
                    // compass included. On iOS 18 and later the compass's own hold goes first and
                    // opens it full screen with no menu (`QiblaHold`; Abu, 2026-12-14: "why do i
                    // need a context menu I just want to hold it down then it opens large
                    // screen"). Before iOS 18 there is no way to beat the menu to the touch, so
                    // there the compass leads this menu as Full Screen.
                    .contextMenu {
                        legacyFullscreenItem

                        MenuRow(String(localized: "City Actions")) {
                            MenuRowButton(String(localized: "Copy City Name"), systemImage: "doc.on.doc", columns: 2) {
                                AppClipboard.copy(currentLoc.city.cityDisplay)
                            }

                            // The coordinates were only copyable from the pill that appears when the compass is
                            // enlarged, which is a strange place to have to go looking for them.
                            if currentLoc.latitude != 1000, currentLoc.longitude != 1000 {
                                MenuRowButton(String(localized: "Copy Coordinates"), systemImage: "location.circle", columns: 2) {
                                    // In Arabic the formatted line carries direction marks and Arabic
                                    // digits no other app can read: copy the plain pair there.
                                    AppClipboard.copy(AppLanguage.isArabicScript
                                        ? "\(currentLoc.latitude), \(currentLoc.longitude)"
                                        : formatCoordinates(latitude: currentLoc.latitude, longitude: currentLoc.longitude))
                                }
                            }
                        }

                        if let hijriDate = settings.hijriDate {
                            MenuRow(String(localized: "Date Actions")) {
                                MenuRowButton(hijriDate.companionCopyTitle, systemImage: "doc.on.doc", columns: 2) {
                                    AppClipboard.copy(hijriDate.companionLine)
                                }
                                // In Arabic every date on the row is Arabic: this one is named for its calendar.
                                MenuRowButton(AppLanguage.isArabicScript ? String(localized: "Copy Hijri Date") : String(localized: "Copy Arabic Date"),
                                              systemImage: "doc.on.doc", columns: 2) {
                                    AppClipboard.copy(hijriDate.arabic.sentTashkeel)
                                }
                            }
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityHint("City Prayer Times")
        } else {
            // Allowed, with the first fix on its way: "No location" read as if it were still refused (2026-12-26).
            placeAndDate(asker.locationAllowed ? String(localized: "Waiting for your location\u{2026}") : String(localized: "No location"),
                         symbol: asker.locationAllowed ? "location" : "location.slash")
        }
        #else
        Group {
            if live.prayers != nil, let currentLoc = live.currentLocation {
                Text(currentLoc.displayCity)
            } else {
                Text("No location")
            }
        }
        .font(.subheadline)
        .lineLimit(2)
        #endif
    }

    #if os(iOS)
    private func placeAndDate(_ place: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: symbol)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(settings.adhanInk(.place))
                    .accessibilityHidden(true)
                Text(place)
                    .font(.headline)
            }
            if let hijriDate = settings.hijriDate {
                // In an Arabic interface the companion is today's Gregorian date, so the Hijri one leads.
                Text(AppLanguage.isArabicScript ? appearance.tashkeel(hijriDate.arabic.localizedDigits) : hijriDate.companionLine)
                    .font(.subheadline)
                    .foregroundStyle(Color.primary.opacity(0.75))
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
    #endif

    /// The altitude the row draws: the live fix, or in DEBUG the `-fakeAltitude <metres>` override.
    /// CoreLocation in the simulator reports no vertical accuracy, so the real reading never arrives
    /// there and the row could not otherwise be screenshotted.
    private var displayedAltitude: (metres: Double, accuracy: Double)? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-fakeAltitude"), args.indices.contains(index + 1),
           let metres = Double(args[index + 1]) {
            return (metres, 10)
        }
        #endif
        return liveAltitude.reading
    }

    /// Both lines' words begin at one edge: the mountains are twice as wide as the globe.
    private static let readoutSymbolWidth: CGFloat = 20

    /// The device's actual latitude/longitude, and its elevation when the fix carries one, shown under
    /// the location (city) only while the big Qibla compass is expanded - a precise readout of "where
    /// you actually are" beneath the resolved place name.
    ///
    /// The elevation is a SECOND line rather than a third item on the first: the coordinate pair already
    /// fills the row's width at `caption2`, and appending to it pushed the whole thing into
    /// `minimumScaleFactor` territory. It appears only when CoreLocation reports a usable vertical
    /// reading (Abu, 2026-09-19) - see `LiveAltitude.reading`.
    @ViewBuilder
    private var coordinatesLabel: some View {
        if showBigQibla,
           let loc = live.currentLocation,
           loc.latitude != 1000, loc.longitude != 1000 {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: "globe")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(settings.adhanInk(.place))
                        .frame(width: Self.readoutSymbolWidth)

                    // Wraps rather than shrinking below the elevation line under it (2026-12-10).
                    Text(formatCoordinates(latitude: loc.latitude, longitude: loc.longitude))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(Color.primary.opacity(0.75))
                        .lineLimit(4)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let altitude = displayedAltitude {
                    HStack(spacing: 6) {
                        Image(systemName: NewerSymbol.named("mountain.2.fill"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(settings.adhanInk(.place))
                            .frame(width: Self.readoutSymbolWidth)

                        Text(formatElevation(metres: altitude.metres))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(Color.primary.opacity(0.75))
                            .lineLimit(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            // A card's corners, not a capsule's (Abu, 2026-12-23: "this should be rectangular rather than
            // round"): around three lines the capsule curved in on the words.
            .conditionalGlassEffect(rectangle: true, cornerRadius: WatchMetric.pick(14, watch: 10))
            .padding(.leading, 2)
            .padding(.top, 8)
            #if os(iOS)
            .contextMenu {
                // The row's hold menu while the compass is enlarged: before iOS 18 it leads with the
                // compass too (see the city's menu).
                legacyFullscreenItem

                Button {
                    settings.hapticFeedback()
                    AppClipboard.copy("\(loc.latitude), \(loc.longitude)")
                } label: {
                    Label("Copy Coordinates", systemImage: "doc.on.doc")
                }

                if let altitude = displayedAltitude {
                    Button {
                        settings.hapticFeedback()
                        AppClipboard.copy(formatElevation(metres: altitude.metres))
                    } label: {
                        Label("Copy Elevation", systemImage: NewerSymbol.named("mountain.2"))
                    }
                }
            }
            #endif
            .transition(.opacity)
        }
    }

}

/// Formats a coordinate pair as e.g. "21.4225° N, 39.8262° E".
///
/// Free function, not a static on `CurrentLocationRow`: that row is `private` and iOS-only, and the watch's
/// enlarged-compass card needs this too.
///
/// One localized key, so Arabic can put its own comma between the two halves; each number keeps its degree
/// sign on the correct side there (`SymbolNumber`: isolated, in the locale's digits). Every part is an
/// argument, so the line has no Arabic letter outside its isolates and is led right to left explicitly
/// (`SymbolNumber.rightToLeftLine`): without that, Arabic drew the longitude first.
func formatCoordinates(latitude: Double, longitude: Double) -> String {
    let latDir = latitude >= 0 ? String(localized: "N") : String(localized: "S")
    let lonDir = longitude >= 0 ? String(localized: "E") : String(localized: "W")
    let lat = SymbolNumber.degrees(abs(latitude), places: 4)
    let lon = SymbolNumber.degrees(abs(longitude), places: 4)
    return SymbolNumber.rightToLeftLine(String(localized: "\(lat) \(latDir), \(lon) \(lonDir)",
                  comment: "Coordinates: latitude with degree sign, N or S, then longitude with degree sign, E or W"))
}

/// An altitude in metres as e.g. "1,204 ft · 367 m above sea level". Both units, feet first: the one
/// other distance this app prints (the Kaaba, in `QiblaView`) is in miles, so feet is the unit that
/// matches it, and the metric value is what CoreLocation actually measured.
///
/// Rounded to whole units - GPS altitude is good to some tens of metres at best, so decimals here
/// would be invented precision. A negative reading (below sea level, the Dead Sea and the like) is
/// printed as "below sea level" rather than with a minus sign.
private let elevationNumberFormatter: NumberFormatter = {
    let number = NumberFormatter()
    number.numberStyle = .decimal
    number.maximumFractionDigits = 0
    return number
}()

func formatElevation(metres: Double) -> String {
    let feet = metres * 3.280839895
    // One formatter (Phase 10.8): this ran per render of the expanded compass's location row, where
    // the GPS burst publishes a fix about once a second.
    let number = elevationNumberFormatter
    let feetText = number.string(from: NSNumber(value: abs(feet).rounded())) ?? "0"
    let metresText = number.string(from: NSNumber(value: abs(metres).rounded())) ?? "0"
    return metres < 0
        ? String(localized: "\(feetText) ft · \(metresText) m below sea level")
        : String(localized: "\(feetText) ft · \(metresText) m above sea level")
}



#if os(iOS)
private enum SettingsSheetTarget: String, Identifiable {
    case root, prayerCalculation, travelingMode, flightMode
    /// Notification Settings itself, from the ⋯ menu, the bell's hold menu and a notification's button.
    case notifications
    /// "How Traveling Mode Works", from the first Traveling Mode On card: not a settings page, but
    /// it shares the one sheet this tab may have up at a time.
    case travelingExplainer
    /// The same page from the traveling card's Learn More, with nothing to answer.
    case travelingGuide
    /// "How Flight Mode Works", from the Learn More button under the flight's board.
    case flightExplainer

    var id: String { rawValue }

    /// The settings page the sheet IS, or nil for the whole Prayer Settings.
    var page: SettingsAdhanPage? {
        switch self {
        case .root, .travelingExplainer, .travelingGuide, .flightExplainer, .notifications: return nil
        case .prayerCalculation: return .prayerCalculation
        case .travelingMode: return .travelingMode
        case .flightMode: return .flightMode
        }
    }
}

private enum GlancePush {
    case prayerCalendar, hijriCalendar
    /// Not a calendar, but pushed the same way and one at a time with them: the day tiles' charts.
    /// iOS 16 only (Swift Charts), so the iOS 15 links below leave it out.
    case dayAndNight
    /// The same page from a day tile or the sky: the day leads, and the person's own progress follows it.
    case dayCharts
}

/// The two calendar pushes a glance tile can make. `navigationDestination(isPresented:)` on the
/// tab's `NavigationStack` (iOS 16+); hidden `isActive` links for iOS 15's `NavigationView`, where
/// the destination modifier does nothing.
private struct GlanceCalendarPushes: ViewModifier {
    @Binding var pushed: GlancePush?

    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            // Lazy (see `PushDestination`): built eagerly, both calendars were constructed on every
            // pass of the Adhan tab and laid out at launch, though neither is on screen until a tap.
            content
                .navigationDestination(isPresented: binding(.prayerCalendar)) { LazyDestination { PrayerCalendarView() } }
                .navigationDestination(isPresented: binding(.hijriCalendar)) { LazyDestination { CalendarView() } }
                .navigationDestination(isPresented: binding(.dayAndNight)) { LazyDestination { StatsHost(.adhan) } }
                .navigationDestination(isPresented: binding(.dayCharts)) { LazyDestination { StatsHost(.adhan, dayLeads: true) } }
        } else {
            content.background(GlanceCalendarLegacyLinks(pushed: $pushed))
        }
    }

    private func binding(_ target: GlancePush) -> Binding<Bool> {
        GlancePush.binding(target, in: $pushed)
    }
}

private extension GlancePush {
    /// True while `target` is the pushed calendar; a pop clears it, only if it is still the one shown.
    static func binding(_ target: GlancePush, in pushed: Binding<GlancePush?>) -> Binding<Bool> {
        Binding(
            get: { pushed.wrappedValue == target },
            set: { active in if !active, pushed.wrappedValue == target { pushed.wrappedValue = nil } }
        )
    }
}

/// The iOS 15 half of `GlanceCalendarPushes`: hidden `isActive` links, since a `NavigationView` ignores
/// `navigationDestination`. Its own view rather than a `ZStack` in the modifier's `else`, because a
/// several-child builder in that dead branch warned once Al-Islam's floor moved to iOS 16 (2026-10-09),
/// and marked deprecated there so the links' own iOS 16 deprecation stays inside it. Kept because
/// Al-Adhan still ships this file on iOS 15.
@available(iOS, deprecated: 16.0, message: "iOS 15 only; iOS 16 pushes through navigationDestination")
private struct GlanceCalendarLegacyLinks: View {
    @Binding var pushed: GlancePush?

    var body: some View {
        ZStack {
            NavigationLink(isActive: GlancePush.binding(.prayerCalendar, in: $pushed)) {
                PrayerCalendarView()
            } label: { EmptyView() }
            NavigationLink(isActive: GlancePush.binding(.hijriCalendar, in: $pushed)) {
                CalendarView()
            } label: { EmptyView() }
        }
        .hidden()
    }
}

private enum GlanceSheet: Identifiable {
    case cityPrayerTimes
    case homeLocation
    case weather
    case rakaahGuide

    var id: String {
        switch self {
        case .cityPrayerTimes: return "city"
        case .homeLocation: return "home"
        case .weather: return "weather"
        case .rakaahGuide: return "rakaah"
        }
    }
}

/// The Rakahs tile's sheet: the Rakaah Guide the prayer list's footer opens, on its own page.
private struct RakaahGuideSheet: View {
    var body: some View {
        SheetNavigationContainer {
            ScrollView {
                RakaahGuideTable()
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
            }
            // The reading theme's ground, as the Qiblah sheet beside it.
            .accentWashedBackground()
            .navigationTitle("Rakaah Guide")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        .smallMediumSheetPresentation()
    }
}

/// Where the full-screen compass was opened from, which decides how it arrives (see the cover).
/// Holding the location row's compass opens it full screen at once (Abu, 2026-12-14: "For qibla why
/// do i need a context menu I just want to hold it down then it opens large screen").
///
/// A SwiftUI `onLongPressGesture` never fires there: in a List, the row's context menu (City Actions)
/// answers a hold anywhere on the row and takes the touch. A UIKit hold can go first, by making every
/// other recognizer on the touch wait for it to fail (`FirstHoldGestureRecognizer`); SwiftUI takes one
/// from iOS 18. Earlier, the compass stays the menu's first item instead.
private struct QiblaHold: ViewModifier {
    let action: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.gesture(QiblaHoldGesture(action: action))
        } else {
            content
        }
    }
}

@available(iOS 18.0, *)
private struct QiblaHoldGesture: UIGestureRecognizerRepresentable {
    let action: () -> Void

    func makeUIGestureRecognizer(context: Context) -> FirstHoldGestureRecognizer {
        let recognizer = FirstHoldGestureRecognizer()
        // Shorter than the menu's own hold, which lifts the row at about half a second.
        recognizer.minimumPressDuration = 0.35
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: FirstHoldGestureRecognizer, context: Context) {
        guard recognizer.state == .began else { return }
        action()
    }
}

/// A hold everything else on the touch waits for: the row's tap (which still fires the moment the
/// finger lifts, since a lift fails the hold) and its context menu (which never starts while the
/// finger stays on the compass). Scrolling does not wait: a pan that moves past the hold's slack
/// fails it, as any hold in a scroll view.
final class FirstHoldGestureRecognizer: UILongPressGestureRecognizer {
    override func shouldBeRequiredToFail(by otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        !(otherGestureRecognizer is UIPanGestureRecognizer)
    }
}

private enum QiblaCoverOrigin: String, Identifiable {
    /// Held in the location row: it grows out of that compass.
    case compass
    /// A glance tile or the Control Center control: it rises from below.
    case elsewhere

    var id: String { rawValue }
}

/// The Qiblah compass over the whole screen: the dial as large as the screen allows, the turn line under
/// it, and the place it is reckoned from with the bearing and the distance, as the Earth's panel shows
/// them (`EarthViewer`). Reached by holding the location row's compass, from the Qiblah and Distance to
/// Makkah glance tiles, and from the Control Center control; it replaced their medium sheet, whose
/// 220 pt dial was half the screen at most. At this size `QiblaView` starts the heading updates and the
/// GPS refinement burst by itself.
private struct QiblaViewer: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    /// Prayer times and the location publish from `LiveState`, not `Settings` (see its comment).
    @ObservedObject private var live = LiveState.shared
    @Environment(\.dismiss) private var dismiss
    /// What the words under the dial take up at most (`QiblaView.words`), and the gap above them. This view
    /// stands outside the limit it puts on its text size (`body`), so the room has that limit of its own.
    @ScaledMetric(relativeTo: .body) private var scaledRoom: CGFloat = 130
    private var roomForWords: CGFloat { min(scaledRoom, 176) }
    /// The Qiblah in AR (iPhone/AR), over this page: the line on the floor, where the dial is an arrow.
    @State private var showsAR = false

    private func close() {
        settings.hapticFeedback()
        dismiss()
    }

    /// The AR door is offered where the phone can tell which way it points, once it knows where it is.
    private var offersAR: Bool {
        guard ARExperienceKind.qibla.isOffered else { return false }
        if FlightMode.shared.aircraftLocation() != nil { return true }
        guard let here = live.currentLocation else { return false }
        return here.latitude != 1000 && here.longitude != 1000
    }

    var body: some View {
        GeometryReader { root in
            let wide = root.size.width > root.size.height * 1.1
            VStack(spacing: 0) {
                topBar

                if wide {
                    HStack(alignment: .center, spacing: 20) {
                        dial
                        panel
                            .frame(width: 340)
                    }
                } else {
                    dial
                    panel
                        .frame(maxWidth: 560)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        // The reading theme's ground, as the sheet had: the dial is drawn for it (unlike the Earth and
        // the moon, which are scenes in the dark).
        .accentWashedBackground()
        // The panel has to leave the dial most of the screen.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .closesOnBackgroundTap(close)
        .statusBarHidden()
        .countsOpening(.qibla)
        .fullScreenCover(isPresented: $showsAR) {
            ARExperienceView(kind: .qibla)
        }
        #if DEBUG
        // `-qiblaAR` (with `-openQiblaSheet`): the AR view over this page, once the page is up.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-qiblaAR") else { return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            showsAR = true
        }
        #endif
    }

    private var topBar: some View {
        HStack {
            if offersAR {
                // The sky's own Stats capsule, in the same place.
                Button {
                    settings.hapticFeedback()
                    showsAR = true
                } label: {
                    Label("AR", systemImage: "arkit")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .contentShape(Capsule())
                        .conditionalGlassEffect()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Qiblah in AR")
                .accessibilityIdentifier("qiblaViewerAR")
            }

            Spacer()

            // Where every full-screen overlay in the app keeps its X (`FocusOverlay`).
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(settings.accentColor.color)
                    .frame(width: 36, height: 36)
                    .contentShape(Circle())
                    .conditionalGlassEffect(circle: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
            // The tab under the cover keeps its own Close buttons (the cards' X) in the tree.
            .accessibilityIdentifier("qiblaViewerClose")
        }
        .padding(.top, 8)
    }

    /// The compass, as large as its space allows with room left under it for its words. That room is the
    /// same whatever they say, so the dial stays where it is when a warning comes or goes. Capped so it
    /// stays a compass on an iPad rather than a wall.
    private var dial: some View {
        GeometryReader { slot in
            let size = max(120, min(slot.size.width - 32, slot.size.height - roomForWords, 380))
            // Under the page's own Qiblah in AR the dial rests (2026-12-26): its compass, its gyroscope
            // and its haptics ran on behind the camera, which reads the heading for itself.
            QiblaView(size: size, showsDistance: false, isCovered: showsAR)
                // The dial and its words; everything round them closes the page.
                .onTapGesture {}
                .frame(width: slot.size.width, height: slot.size.height)
        }
    }

    private var panel: some View {
        // In the air, the aircraft's place: the one the dial above points from.
        let aircraft = FlightMode.shared.aircraftLocation()
        let location = aircraft ?? live.currentLocation.flatMap { $0.latitude == 1000 || $0.longitude == 1000 ? nil : $0 }
        let qibla = location.map { GlanceCard.qiblaValues(latitude: $0.latitude, longitude: $0.longitude) }
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(location?.displayCity ?? String(localized: "No location"))
                    .font(.title3.weight(.bold))
                    .foregroundColor(.primary)

                if let location {
                    Text(formatCoordinates(latitude: location.latitude, longitude: location.longitude))
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            if let qibla, let bearing = qibla.bearing, let distance = qibla.distance {
                // Both tiles as tall as the taller, like the Earth's.
                HStack(spacing: 10) {
                    valueTile(String(localized: "Qiblah"), bearing)
                    valueTile(String(localized: "Distance to Makkah"), distance)
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            if aircraft != nil, let relative = FlightMode.shared.timeline?.qiblaFromNose(at: Date()) {
                Text(String(localized: "By the plane's route: \(FlightFormat.qiblaPhrase(relative: relative)).").localizedDigits)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(String(localized: "Hold the phone flat and turn until the arrow points straight up.").namingThisDevice)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Content, not a floating control: it sits in the layout rather than over anything.
        .contentSurface(rectangle: true)
        .isNotBackground(Rectangle())
    }

    private func valueTile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.localizedUppercase)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(value.localizedDigits)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
        }
        // Wraps at large text rather than each tile shrinking on its own (Abu, 2026-12-10: "it's chopped").
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.06)))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Pause for Today

/// The words for each pause, shared by the menu, the dialog and the row under the times.
extension Settings.NotificationPause {
    var pauseTitle: String {
        switch self {
        case .nagging: return String(localized: "Pause Nagging")
        case .preNotifications: return String(localized: "Pause Pre-Notifications")
        case .all: return String(localized: "Pause All Notifications")
        }
    }

    var resumeTitle: String {
        switch self {
        case .nagging: return String(localized: "Resume Nagging")
        case .preNotifications: return String(localized: "Resume Pre-Notifications")
        case .all: return String(localized: "Resume All Notifications")
        }
    }

    var symbol: String {
        switch self {
        case .nagging: return "exclamationmark.bubble"
        case .preNotifications: return "bell.badge"
        case .all: return "bell.slash"
        }
    }

    /// The pauses a person can choose right now: nagging only while it is on, the pre-notifications
    /// only while one is set, and all of them always.
    static var offered: [Settings.NotificationPause] {
        let settings = Settings.shared
        var kinds: [Settings.NotificationPause] = []
        if settings.naggingMode { kinds.append(.nagging) }
        if settings.hasPreNotifications { kinds.append(.preNotifications) }
        kinds.append(.all)
        return kinds
    }
}

/// "Pause for Today", a menu inside a menu (Abu, 2026-12-14: "can we have a menu in a menu? So can
/// I have an option pause nagging (if on) pause pre notifications, pause all notifications for the
/// day"): in the bell's hold menu and the tab's ⋯ menu. A pause runs to the next Fajr
/// (`Settings.endOfTodayForPause`); choosing a running one again resumes it.
struct NotificationPauseMenu: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    var body: some View {
        Menu {
            Section(String(localized: "Pauses until \(settings.formatDate(settings.endOfTodayForPause()))")) {
                ForEach(Settings.NotificationPause.offered, id: \.self) { kind in
                    let paused = settings.pauseEnd(kind) != nil
                    Button {
                        settings.hapticFeedback()
                        if paused { settings.resumePause(kind) } else { settings.pauseForToday(kind) }
                    } label: {
                        Label(paused ? kind.resumeTitle : kind.pauseTitle, systemImage: paused ? "bell" : kind.symbol)
                    }
                }
            }
        } label: {
            Label("Pause for Today", systemImage: "moon.zzz")
            if !settings.activePauses.isEmpty {
                Text("On")
            }
        }
    }
}

/// Notification Settings as its own sheet, with the X the tab's other settings sheets carry.
private struct NotificationSettingsSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NotificationView()
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        settings.hapticFeedback()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                    }
                    .tint(settings.accentColor.color)
                    .accessibilityLabel("Close")
                }
            }
    }
}

/// Under the prayer times while something is paused: what is paused, until when, and the way back.
struct NotificationPauseFooter: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        let pauses = settings.activePauses
        if !pauses.isEmpty {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "moon.zzz.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(settings.accentColor.accent2)
                    .frame(width: 24, alignment: .center)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    ForEach(pauses, id: \.self) { kind in
                        Text(line(for: kind))
                            .font(kind == pauses.first ? .subheadline.weight(.semibold) : .caption)
                            .foregroundColor(kind == pauses.first ? .primary : .secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    settings.hapticFeedback()
                    settings.resumeAllPauses()
                } label: {
                    Text("Resume")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .tint(settings.accentColor.accent2)
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
        }
    }

    private func line(for kind: Settings.NotificationPause) -> String {
        let until = settings.pauseEnd(kind).map { settings.formatDate($0) } ?? ""
        switch kind {
        case .nagging: return String(localized: "Nagging paused until \(until)")
        case .preNotifications: return String(localized: "Pre-notifications paused until \(until)")
        case .all: return String(localized: "Prayer notifications paused until \(until)")
        }
    }
}

#endif

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        AdhanView()
    }
}


