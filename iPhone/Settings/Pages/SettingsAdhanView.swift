import SwiftUI
import Adhan
import UserNotifications
#if os(iOS)
import AVFoundation
#endif

struct SettingsAdhanView: View {
    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The Adhan tab's prayer layout (TILES / GRID / LIST / SPLIT), the same key the PRAYER TIMES
    /// header's picker writes. That header picker was its only home until Simple Mode hid it there.
    @AppStorage("prayerDisplayModeV2") private var prayerDisplayModeRawValue: String = PrayerList.PrayerDisplayMode.standard.rawValue
    @Environment(\.dismiss) private var dismiss

    @State private var showingMap = false
    /// "How Traveling Mode Works", raised by the first Traveling Mode On card's third button.
    @State private var showTravelingExplainer = false

    @State private var showAlert: AlertType?
    enum AlertType: Identifiable {
        case travelTurnOnAutomatic, travelTurnOffAutomatic, calculationAutomaticChanged

        var id: Int {
            switch self {
            case .travelTurnOnAutomatic: return 1
            case .travelTurnOffAutomatic: return 2
            case .calculationAutomaticChanged: return 3
            }
        }
    }

    @State var showNotifications: Bool
    private let presentedAsSheet: Bool
    /// One sub-screen shown ON ITS OWN, as the root of its stack: how every programmatic entrance opens
    /// a sub-screen (Traveling Mode from its banner, the prayer list's row and its glance tile, Prayer
    /// Calculation from its tile, a search result, a tip, a Need a Hand? door). This root with the page
    /// pushed a beat after appear showed the root first and switched mid-slide in a sheet (Abu,
    /// 2026-10-31). The dialogs and the change handlers below stay attached, so Traveling Mode's
    /// confirmation still presents from there.
    private let standalonePage: SettingsAdhanPage?

    init(showNotifications: Bool, presentedAsSheet: Bool = false, standalonePage: SettingsAdhanPage? = nil) {
        self._showNotifications = State(initialValue: showNotifications)
        self.presentedAsSheet = presentedAsSheet
        self.standalonePage = standalonePage
    }

    /// The card's copy, shared with the Adhan tab's copy of these dialogs (`Settings.AutoChangeCard`).
    private var autoChangeCard: Settings.AutoChangeCard? {
        switch showAlert {
        case .travelTurnOnAutomatic: return settings.autoChangeCard(.travelOn)
        case .travelTurnOffAutomatic: return settings.autoChangeCard(.travelOff)
        case .calculationAutomaticChanged: return settings.autoChangeCard(.calculation)
        case .none: return nil
        }
    }

    private var dialogTitle: String {
        autoChangeCard?.title ?? ""
    }

    var body: some View {
        Group {
            if let standalonePage {
                adhanPageDestination(standalonePage)
            } else {
                rootList
            }
        }
        .navigationTitle(standalonePage?.title ?? String(localized: "Prayer Settings"))
        #if os(iOS)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if presentedAsSheet {
                    Button {
                        settings.hapticFeedback()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                    }
                    .tint(settings.accentColor.color)
                }
            }
        }
        #endif
        // The confirmation is raised only in response to something the USER just did here - changing the home
        // location, or switching one of the automatic modes on - and only once the resulting refresh has
        // settled. It is deliberately NOT driven by an `.onChange` on the travel/calculation flags themselves:
        // watching those means the dialog fires the moment a background location update flips one, over and
        // over, whether or not this screen is on screen. The dialog's buttons clear the flags.
        .onChange(of: settings.homeLocation) { _ in
            settings.fetchPrayerTimes {
                presentAutoChangeDialogIfPending()
            }
        }
        .onChange(of: settings.travelAutomatic) { newValue in
            guard newValue else { return }
            settings.fetchPrayerTimes {
                if settings.homeLocation == nil {
                    settings.setTravelingModeManually(false)
                } else {
                    presentAutoChangeDialogIfPending()
                }
            }
        }
        .onChange(of: settings.calculationAutomatic) { newValue in
            guard newValue else { return }
            settings.fetchPrayerTimes(force: true) {
                presentAutoChangeDialogIfPending()
            }
        }
        .onChange(of: settings.prayerCalculation) { _ in
            guard settings.calculationAutoChanged else { return }
            presentAutoChangeDialogIfPending()
        }
        // NOTE: Confirmation-dialog buttons intentionally avoid `role: .cancel`. On iOS 26+ a `.cancel`
        // button is hidden from the action sheet (the system expects you to cancel by tapping outside / the
        // dim background instead), so a meaningful "Confirm: Keep On"-style choice would silently disappear.
        // Plain buttons always render; tapping outside still cancels. Applies to all confirmation dialogs.
        .confirmationDialog(dialogTitle, isPresented: autoChangeDialogBinding, titleVisibility: .visible) {
            autoChangeDialogButtons
        } message: {
            autoChangeDialogMessage
        }
    }

    /// A dialog anchored only to the root list cannot present while the user is on a *pushed* sub-screen - 
    /// which is exactly why the Traveling Mode confirmation never appeared (the toggle lives on the pushed
    /// "Traveling Mode" screen). The binding and content are shared so the same dialog can also be attached
    /// to the sub-screens, and whichever one is actually on screen presents it.
    private var autoChangeDialogBinding: Binding<Bool> {
        Binding(
            get: { showAlert != nil },
            set: { if !$0 { showAlert = nil } }
        )
    }

    /// Raise the auto-change confirmation if one is pending. Deferred a beat, so the dialog doesn't try to
    /// present while the toggle that triggered it is still animating - presenting into a mid-flight layout is
    /// how a confirmation ends up silently dropped.
    private func presentAutoChangeDialogIfPending() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            guard showAlert == nil else { return }
            // Travel dialogs only on the device that owns the auto-check - never on a paired watch, where
            // the phone decides and these buttons would flip the just-synced value straight back.
            if settings.ownsTravelingModeAutoCheck, settings.travelTurnOnAutomatic {
                showAlert = .travelTurnOnAutomatic
            } else if settings.ownsTravelingModeAutoCheck, settings.travelTurnOffAutomatic {
                showAlert = .travelTurnOffAutomatic
            } else if settings.ownsAutomaticCalculationCheck, settings.calculationAutoChanged {
                // Same rule for the calculation card: a paired watch takes the phone's method, so its
                // buttons would fight the value it was just handed.
                showAlert = .calculationAutomaticChanged
            }
        }
    }

    /// Accept first, put back second, no destructive red (see `AutoChangeCard`).
    @ViewBuilder
    private var autoChangeDialogButtons: some View {
        switch showAlert {
        case .travelTurnOnAutomatic:
            Button(settings.autoChangeCard(.travelOn).confirmTitle) {
                settings.hapticFeedback()
                settings.confirmTravelAutomaticChange()
            }

            Button(settings.autoChangeCard(.travelOn).overrideTitle) {
                settings.hapticFeedback()
                settings.overrideTravelingMode(keepOn: false)
            }

            // The first card only: the explanation, which ends in these same two answers (see the
            // Adhan tab's copy of this card). Asking keeps the mode on, as "Keep On" does.
            #if os(iOS)
            if let explain = settings.autoChangeCard(.travelOn).explainTitle {
                Button(explain) {
                    settings.hapticFeedback()
                    settings.confirmTravelAutomaticChange()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { showTravelingExplainer = true }
                }
            }
            #endif

        case .travelTurnOffAutomatic:
            Button(settings.autoChangeCard(.travelOff).confirmTitle) {
                settings.hapticFeedback()
                settings.confirmTravelAutomaticChange()
            }

            Button(settings.autoChangeCard(.travelOff).overrideTitle) {
                settings.hapticFeedback()
                settings.overrideTravelingMode(keepOn: true)
            }

        case .calculationAutomaticChanged:
            Button(settings.autoChangeCard(.calculation).confirmTitle) {
                settings.hapticFeedback()
                settings.confirmAutomaticCalculationChange()
            }

            Button(settings.autoChangeCard(.calculation).overrideTitle) {
                settings.hapticFeedback()
                settings.overrideAutomaticCalculationKeepingPrevious()
            }

        case .none:
            EmptyView()
        }
    }

    @ViewBuilder
    private var autoChangeDialogMessage: some View {
        if let card = autoChangeCard {
            Text(card.message)
        } else {
            EmptyView()
        }
    }

    /// Shared scaffold for each Adhan settings sub-screen: themed list + standard style + title.
    @ViewBuilder
    private func adhanSettingsSubList<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        List {
            Group {
                content()
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(title)
    }

    // The confirmation is attached to these pushed screens as well as the root list. The toggles that trigger
    // it live *here*, and a dialog anchored only to the (now off-screen) root list could never present - 
    // which is why the Traveling Mode confirmation appeared to do nothing.
    private var prayerCalculationDestination: some View {
        PrayerCalculationListView()
            .confirmationDialog(dialogTitle, isPresented: autoChangeDialogBinding, titleVisibility: .visible) {
                autoChangeDialogButtons
            } message: {
                autoChangeDialogMessage
            }
    }

    private var travelingModeDestination: some View {
        adhanSettingsSubList(title: String(localized: "Traveling Mode")) {
            travelingModeSection
        }
        .confirmationDialog(dialogTitle, isPresented: autoChangeDialogBinding, titleVisibility: .visible) {
            autoChangeDialogButtons
        } message: {
            autoChangeDialogMessage
        }
        #if os(iOS)
        .sheet(isPresented: $showTravelingExplainer) {
            SheetNavigationContainer {
                TravelingModeExplainer(answersCard: true)
            }
            .smallMediumSheetPresentation()
        }
        #endif
    }

    private var optionalTimesDestination: some View {
        adhanSettingsSubList(title: String(localized: "Optional Prayers")) {
            optionalTimesSection
            countdownStopsSection
        }
    }

    private var prayerOffsetsDestination: some View {
        adhanSettingsSubList(title: String(localized: "Manual Offsets")) {
            prayerOffsetsSection
        }
    }

    private var customPrayerNamesDestination: some View {
        adhanSettingsSubList(title: String(localized: "Custom Prayer Names")) {
            CustomPrayerNamesSection()
        }
    }

    /// The root's sections, on the page-search scaffold (iOS) or a plain list (the watch).
    @ViewBuilder
    private var rootList: some View {
        #if os(iOS)
        SettingsScopedSearch(scope: .prayer, resolve: resolveSearchDestination) { rootSections }
        #else
        List {
            Group { rootSections }
                .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        #endif
    }

    /// ESSENTIALS first (Docs/Product/Settings Redesign Design.md, 2026-12-13): Notifications, which
    /// is what the Adhan tab's gear is opened for most and led the page from 2026-09-16, then the four
    /// choices that decide the times and how they sound and look. Then the doors (Calculation Method
    /// has left PRAYER TIMES for ESSENTIALS: one door per setting), ON THE ADHAN TAB, and Help & Tips,
    /// which holds what DISCOVER and NEED A HAND? held at the foot of the page.
    @ViewBuilder
    private var rootSections: some View {
        #if os(iOS)
        EssentialsSection {
            NavigationLink(destination: LazyDestination { NotificationView() }) {
                SettingsRowLabel(title: String(localized: "Notifications"), systemImage: "bell.badge.fill",
                                 tint: SettingsTint.notifications,
                                 value: settings.notificationsEnabled ? String(localized: "On") : String(localized: "Off"))
            }

            NavigationLink(destination: LazyDestination { prayerCalculationDestination }) {
                SettingsRowLabel(title: String(localized: "Calculation Method"),
                                 systemImage: SettingsAdhanPage.prayerCalculation.systemImage,
                                 tint: SettingsTint.prayer, value: calculationMethodValue)
            }

            // The Hanafi switch on Prayer Calculation, as the choice it is.
            SettingsMenuRow(String(localized: "Asr Time"), systemImage: "sun.max.fill", tint: SettingsTint.prayer,
                            selection: $adhanSettings.hanafiMadhab) {
                // Keyed: a bare "Standard" or "Hanafi" means something else on other screens.
                Text(String(localized: "asr.standard", defaultValue: "Standard")).tag(false)
                Text(String(localized: "asr.hanafi", defaultValue: "Hanafi")).tag(true)
            }

            SettingsMenuRow(String(localized: "Adhan Sound"), systemImage: "speaker.wave.2.fill",
                            tint: SettingsTint.notifications, selection: $adhanSettings.adhanNotificationSound) {
                AdhanSoundOptions()
            }

            // The watch always draws tiles, so the choice is the phone's alone. A door onto the six
            // layouts drawn small, not a menu of their names: "Simple Grid" beside "Two Columns" says
            // little until you see them (Abu, 2026-12-14).
            NavigationLink(destination: LazyDestination { prayerLayoutDestination }) {
                SettingsRowLabel(title: String(localized: "Layout"), systemImage: "square.grid.2x2.fill",
                                 tint: SettingsTint.prayer, value: prayerLayout.displayName)
            }
        }
        #endif

        Section(header: Text("PRAYER TIMES").phoneHeader()) {
            #if !os(iOS)
            adhanPageLink(.prayerCalculation) { prayerCalculationDestination }
            #endif
            adhanPageLink(.travelingMode) { travelingModeDestination }
            #if os(iOS)
            adhanPageLink(.flightMode) { FlightModeView() }
            #endif
            adhanPageLink(.optionalPrayers) { optionalTimesDestination }
            adhanPageLink(.manualOffsets) { prayerOffsetsDestination }
            adhanPageLink(.customPrayerNames) { customPrayerNamesDestination }
            #if os(iOS)
            adhanPageLink(.timeFormat) { TimeFormatView() }
            #endif
        }

        #if os(iOS)
        // What is neither a prayer time nor a notification, named for what it is (MORE until 2026-12-21,
        // Design Grammar section 8a): the sky, and the
        // tracker's own page (History & Insights). Simple Mode shows the tab's tracker only to
        // someone who marked a prayer in the last fourteen days, and ON THE ADHAN TAB below can put
        // it away in either mode, so this is its door the rest of the time (Docs/Product/Simple Mode
        // Guide.md, rule 3); with the tracker on the tab it is a second way in.
        Section(header: Text("SKY AND TRACKER")) {
            adhanPageLink(.sky, tint: SettingsTint.sky) { skyDestination }

            NavigationLink(destination: LazyDestination { PrayerTrackerView() }) {
                SettingsRowLabel(title: String(localized: "Prayer Tracker"), systemImage: "checklist",
                                 subtitle: String(localized: "History, streaks and insights"), tint: SettingsTint.prayer)
            }
            .tint(settings.accentColor.color)
        }

        // The tab's optional sections, a switch each (TabSections.swift): the Traveling Mode and Flight
        // Mode cards, PRAYER TRACKER and AT A GLANCE. In Simple Mode too, where this is the way At a Glance comes back.
        TabSectionsSettingsSection(area: .adhan)

        // No PRAYER TRACKER section here: the tracker's one switch ("Mark Only After the Time
        // Begins") moved onto the tracker itself in September 2026 and became its only behaviour on
        // 2026-10-19 (see `Settings.canMarkPrayer`); the tracker explains itself on its history page.

        HelpAndTipsRow(area: .adhan, resolve: resolveSearchDestination)
        #endif
    }

    #if os(iOS)
    /// The Calculation Method row's value: the short name where a method has one ("ISNA"), else its
    /// whole name ("Muslim World League").
    private var calculationMethodValue: String {
        PrayerCalculationCatalog.shortName(of: PrayerCalculationCatalog.methods
            .first { $0.id == settings.prayerCalculation }?.name ?? settings.prayerCalculation)
    }
    #endif

    /// The Skyline row's one value: "off" while the skyline is hidden, else the style's raw value.
    /// Picking a style also turns the skyline on, so one menu covers both settings.
    private var skylineChoice: Binding<String> {
        Binding(
            get: { settings.showSkyScene ? settings.skySceneStyle : "off" },
            set: { choice in
                if choice == "off" {
                    settings.showSkyScene = false
                } else {
                    settings.skySceneStyle = choice
                    if !settings.showSkyScene {
                        settings.showSkyScene = true
                    }
                }
            }
        )
    }

    private func adhanPageLink<Destination: View>(
        _ page: SettingsAdhanPage,
        tint: Color? = SettingsTint.prayer,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink(destination: LazyDestination(build: destination)) {
            SettingsRowLabel(title: page.title, systemImage: page.systemImage, subtitle: page.caption, tint: tint)
        }
        .tint(settings.accentColor.color)
    }

    #if os(iOS)
    private var prayerLayout: PrayerList.PrayerDisplayMode {
        PrayerList.PrayerDisplayMode(rawValue: prayerDisplayModeRawValue) ?? .standard
    }

    /// How the Adhan tab arranges the prayer times and draws the countdown over them, each look as a
    /// picture of itself.
    private var prayerLayoutDestination: some View {
        List {
            Section(header: Text("PRAYER TIMES")) {
                SettingsChoiceTiles(PrayerList.PrayerDisplayMode.allCases.map { .init($0, $0.displayName) },
                                    selected: prayerLayout, columns: 2,
                                    choose: { prayerDisplayModeRawValue = $0.rawValue }) { mode in
                    PrayerLayoutPicture(layout: mode)
                }
            }
            .themedListRowBackground()

            // None is the Sky page's Show Sky turned off: the countdown on a plain card.
            Section(header: Text("COUNTDOWN")) {
                SettingsChoiceTiles(SkyCountdownStyle.allCases.map { .init($0, $0.title) },
                                    selected: SkyCountdownStyle.chosen,
                                    choose: { $0.choose() }) { style in
                    SkyCountdownPicture(style: style)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Layout")
    }

    /// The Sky Fills the Screen caption, one line in every app (the weather is Al-Islam's alone).
    private static var skyFillsCaption: String {
        String(localized: "The whole Adhan tab wears the sky")
    }

    /// Sky: whether the Adhan tab draws it, its skyline, and the door to its colors.
    private var skyDestination: some View {
        List {
            Group {
                Section(header: Text("SKY")) {
                    SettingsPictureToggle(String(localized: "Show Sky"), caption: String(localized: "Today's sun, moon and stars above the times"), isOn: $adhanSettings.showSkyView, picture: .sky)

                    if settings.showSkyView {
                        SettingsPictureToggle(String(localized: "Sky Fills the Screen"), caption: Self.skyFillsCaption, isOn: $adhanSettings.skyFillsAdhanTab, picture: .skyFills)
                    }
                }

                // Nothing to color, and no ground for a skyline, when the sky isn't drawn.
                if settings.showSkyView {
                    #if HAS_WEATHER
                    // What the switch sends, and where, stays whole: the section's footer, not a caption.
                    Section {
                        SettingsPictureToggle(String(localized: "Weather"), isOn: $adhanSettings.skyShowsWeather, picture: .weather)

                        if settings.skyShowsWeather {
                            weatherAttributionRow
                        }
                    } header: {
                        Text("WEATHER")
                    } footer: {
                        Text("Clouds, rain, snow and fog on the sky; temperature, UV, humidity and wind on the card and the widgets. Sends your location to Apple Weather about twice an hour while the tab is open.")
                    }
                    #endif
                    Section(header: Text("HORIZON"),
                            footer: Text("Pyramids to the west, a mosque to the east, the sun by day and the moon by night. Choose the pair, only pyramids, or only mosques. Also on the sky widgets.")) {
                        // One row for off / which structures: "off" is the old Skyline switch,
                        // the three styles set it on and pick the shapes (Abu, 2026-09-21). Each
                        // drawn as itself, on the reader's own sunset (2026-12-14); a menu until then.
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Skyline")
                            SettingsChoiceTiles([.init("off", String(localized: "Off"))]
                                                    + SkySceneStyle.allCases.map { .init($0.rawValue, $0.title) },
                                                selected: skylineChoice.wrappedValue, columns: 2,
                                                choose: { skylineChoice.wrappedValue = $0 }) { choice in
                                SkylinePicture(style: SkySceneStyle(rawValue: choice))
                            }
                        }
                    }

                    Section(header: Text("COLORS")) {
                        adhanPageLink(.skyColors, tint: SettingsTint.sky) { SkyColorsView() }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Sky")
    }
    #endif

    #if os(iOS) && HAS_WEATHER
    /// Apple's mark and legal link, as the WeatherKit terms require wherever its data shows.
    private var weatherAttributionRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "apple.logo")
                .accessibilityHidden(true)
            Text("Weather")
            Spacer()
            Link("Legal", destination: SkyWeatherStore.shared.legalURL)
                .foregroundColor(settings.accentColor.color)
        }
        .font(.footnote)
        .foregroundColor(.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Weather data by Apple Weather. Legal attribution.")
    }
    #endif

    /// The sub-screen behind each root row, for the deep links and the page search.
    @ViewBuilder
    private func adhanPageDestination(_ page: SettingsAdhanPage) -> some View {
        switch page {
        case .prayerCalculation: prayerCalculationDestination
        case .travelingMode: travelingModeDestination
        case .flightMode:
            #if os(iOS)
            FlightModeView()
            #else
            EmptyView()
            #endif
        case .optionalPrayers: optionalTimesDestination
        case .manualOffsets: prayerOffsetsDestination
        case .customPrayerNames: customPrayerNamesDestination
        case .timeFormat:
            #if os(iOS)
            TimeFormatView()
            #else
            EmptyView()
            #endif
        case .sky:
            #if os(iOS)
            skyDestination
            #else
            EmptyView()
            #endif
        case .layout:
            #if os(iOS)
            prayerLayoutDestination
            #else
            EmptyView()
            #endif
        case .skyColors:
            #if os(iOS)
            SkyColorsView()
            #else
            EmptyView()
            #endif
        }
    }

    #if os(iOS)
    /// The page search's results land on THIS page's sub-screens; the app-wide mapping would push a
    /// second Prayer Settings root first.
    private func resolveSearchDestination(_ destination: SettingsSearchEntry.Destination) -> AnyView? {
        switch destination {
        case .prayerPage(let page): return AnyView(adhanPageDestination(page))
        case .travelingMode: return AnyView(travelingModeDestination)
        case .prayerCalculation: return AnyView(prayerCalculationDestination)
        case .skyColors: return AnyView(SkyColorsView())
        case .notifications: return AnyView(NotificationView())
        default: return nil
        }
    }
    #endif

    @ViewBuilder
    private var optionalTimesSection: some View {
        Section(header: Text("OPTIONAL PRAYERS").phoneHeader()) {
            optionalPrayerToggle(
                title: "Duhaa".prayerDisplay,
                subtitle: String(localized: "Voluntary, between sunrise and Dhuhr"),
                icon: "sun.haze.fill",
                isOn: $adhanSettings.showDuha
            )

            optionalPrayerToggle(
                title: String(localized: "Islamic Midnight"),
                subtitle: String(localized: "Halfway to Fajr, when Isha ends"),
                icon: "moon.fill",
                isOn: $adhanSettings.showIslamicMidnight
            )

            optionalPrayerToggle(
                title: String(localized: "Last Third of Night"),
                subtitle: String(localized: "A blessed time for dua, before Fajr"),
                icon: "moon.stars.fill",
                isOn: $adhanSettings.showLastThird
            )
        }
    }

    /// One switch that lets the widgets count to the optional times turned on above, without listing them
    /// (`Settings.nextIncludesOptionalPrayers`).
    private var countdownStopsSection: some View {
        Section {
            optionalPrayerToggle(
                title: String(localized: "Include Optional Prayers in Widgets"),
                subtitle: String(localized: "Widgets and the watch count to them too"),
                icon: "timer",
                isOn: $adhanSettings.nextIncludesOptionalPrayers
            )
        }
    }

    private func optionalPrayerToggle(title: String, subtitle: String, icon: String, isOn: Binding<Bool>) -> some View {
        SettingsToggle(title, caption: subtitle, systemImage: icon, isOn: isOn)
    }

    // The madhab + high-latitude controls moved INTO PrayerCalculationListView (they are calculation
    // choices; inline on this root they read as a stray orphan section). Kept nowhere else - the
    // settings-search index deep-links both to that screen.

    /// Three groups, each with the sentence that explains it as its footer (Abu, 2026-11-25:
    /// "make sure there's transparency and explanation for combined traveling prayers"):
    /// HOME CITY says where the city came from and how far away this is, TRAVELING MODE says what
    /// the mode does to the list and to the notifications, and LEARN MORE holds the explanation
    /// page and the three guides, over the ruling itself. The watch has no home city and never
    /// decides the mode for itself, so it keeps the one group.
    @ViewBuilder
    private var travelingModeSection: some View {
        #if os(iOS)
        Section(header: Text("HOME CITY"), footer: TravelingHomeCityFooter()) {
            homeCityButton
        }

        Section(header: Text("TRAVELING MODE"), footer: Text(Self.travelingModeFooter.localizedDigits)) {
            automaticTravelToggle
            travelingModeGroup
            TabSectionToggle(section: .adhanTraveling)
        }

        TravelingGuideDoors(explainer: .traveling, footer: Self.travelingFooter)
        #else
        Section(footer: Text(Self.travelingFooter.localizedDigits)) {
            travelingModeGroup
        }
        #endif
    }

    /// The ruling, in the guides' own terms: shortening (Qasr) is one thing and combining another.
    /// It used to read "it is obligatory to pray Qasr: Dhuhr and Asr combined", which ran the two
    /// together and stated as settled what the app's own travel guide gives as a difference among
    /// the scholars. The ayah is Saheeh International's wording, as everywhere else in the app.
    private static let travelingFooter = String(localized: "More than 48 mi (77 km) from home you are a traveler: Dhuhr, Asr and Isha are shortened to 2 rakahs (Qasr), and Dhuhr may be combined with Asr and Maghrib with Isha. Allah says, \u{201C}And when you travel throughout the land, there is no blame upon you for shortening the prayer\u{201D} [Quran 4:101].")

    #if os(iOS)
    /// What the mode does in THIS app, which no ruling tells a reader: one row and one notification
    /// for each pair, and at whose time.
    private static let travelingModeFooter = String(localized: "While Traveling Mode is on, Dhuhr and Asr share one row and one notification, at Dhuhr's time, and Maghrib and Isha share another, at Maghrib's. Asr and Isha do not ring on their own.")
    #endif

    @ViewBuilder
    private var homeCityButton: some View {
        #if os(iOS)
        // The city itself, as a door like the app's others (2026-12-23). It was a green "Set Home City" beside a
        // glass capsule with the city in it, the only row in Settings drawn that way.
        Button {
            settings.hapticFeedback()
            showingMap = true
        } label: {
            SettingsRowLabel(
                title: homeCity ?? String(localized: "Set Home City"),
                systemImage: "house.fill",
                subtitle: homeCity == nil ? String(localized: "No home city yet") : String(localized: "Change Home City"),
                tint: SettingsTint.prayer,
                titleLineLimit: 2,
                showsChevron: true
            )
        }
        .foregroundStyle(.primary)
        .sheet(isPresented: $showingMap) {
            MapView(choosingPrayerTimes: false)
                .environmentObject(settings)
                .smallMediumSheetPresentation(startLarge: true)
        }
        #endif
    }

    #if os(iOS)
    private var homeCity: String? {
        settings.homeLocation.flatMap { $0.city.isEmpty ? nil : $0.displayCity }
    }
    #endif

    @ViewBuilder
    private var automaticTravelToggle: some View {
        #if os(iOS)
        SettingsToggle(String(localized: "Automatic Traveling Mode"),
                       caption: String(localized: "On past 48 mi (77 km) from home, off once back"),
                       isOn: $adhanSettings.travelAutomatic)
        #endif
    }

    /// A row each (2026-11-25): the two shared one row, so no line ran between them, unlike every
    /// other pair of switches on the settings pages.
    @ViewBuilder
    private var travelingModeGroup: some View {
        SettingsPictureToggle(String(localized: "Traveling Mode"),
                              caption: travelingModeCaption,
                              isOn: travelingModeBinding, picture: .traveling)
            .disabled(settings.travelAutomatic && !isWatch)

        // The only door to full prayers for a Simple traveler: Simple hides the prayer list's travel
        // footer, which held the View Full / View Qasr button. Same key the footer writes.
        #if os(iOS)
        if settings.travelingMode {
            SettingsPictureToggle(String(localized: "Show Full Prayers"), caption: String(localized: "Each prayer at its own time, not combined"), isOn: $adhanSettings.travelingShowFullPrayers, picture: .fullPrayers)
                .settingsDependent()
        }
        #endif
    }

    /// What the switch does, and who holds it. On the phone the automatic switch locks this one
    /// (`.disabled` above), so the caption says how to free it: it used to read "you can also set
    /// it here" beside a switch that would not move. The watch's is never locked and never turns by itself
    /// (`ownsTravelingModeAutoCheck`), so it only says what the switch does (2026-12-26).
    private var travelingModeCaption: String {
        guard settings.travelAutomatic, !isWatch else {
            return String(localized: "Shortens and combines the prayers while away")
        }
        return String(localized: "Set by Automatic Traveling Mode above")
    }

    private var travelingModeBinding: Binding<Bool> {
        Binding(
            get: { settings.travelingMode },
            set: {
                settings.setTravelingModeManually($0)
            }
        )
    }

    // Not iOS-only. The whole body used to sit inside `#if os(iOS)`, but the "Manual Offsets" link that pushes
    // it (see `adhanSettingsLink` above) was never guarded - so on the watch the link pushed a List with a
    // title and zero rows. Both the Hijri stepper and `PrayerOffsetsView` are plain Steppers that work fine on
    // watchOS, so the fix is to actually show them rather than to hide the link.
    /// The Hijri offset as "+2 days", "-1 day" or "0 days" (the watch writes "+0 days"). One key per sign
    /// with the count as its only argument, so a plural key can make Arabic's noun agree with the number:
    /// "%@%lld days" carried the sign as an argument of its own.
    private func hijriOffsetText(plusAtZero: Bool) -> String {
        let offset = settings.hijriOffset
        let count = abs(offset)
        if offset > 0 || (offset == 0 && plusAtZero) {
            return count == 1 ? String(localized: "+\(count) day") : String(localized: "+\(count) days")
        }
        if offset < 0 {
            return count == 1 ? String(localized: "-\(count) day") : String(localized: "-\(count) days")
        }
        return String(localized: "\(count) days")
    }

    @ViewBuilder
    private var prayerOffsetsSection: some View {
        // The prayers lead, as the page's name and its door's caption have them ("Nudge each prayer
        // and the Hijri date"), then everything about the Hijri date in ONE section (2026-11-25): the
        // day offset, today's date as it leaves it, and the switch for when the date turns over. They
        // were two sections, HIJRI OFFSET above the prayers and HIJRI DATE under it.
        PrayerOffsetsView()

        Section(header: Text("HIJRI DATE"),
                footer: Text("In Islam, the day begins at sunset (Maghrib). Keeping this on follows that Islamic tradition, while turning it off matches the usual midnight-to-midnight day.")) {
            #if os(watchOS)
            // Watch: one short line ("+2 days") in small type - the phone's "Hijri Offset: X days" row
            // truncated to a couple of letters on the small screen.
            Stepper(value: $adhanSettings.hijriOffset, in: -3...3) {
                Text(hijriOffsetText(plusAtZero: true))
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .font(.footnote)

            if let hijriDate = settings.hijriDate {
                VStack(alignment: .leading, spacing: 2) {
                    Text(hijriDate.companionLine)
                    Text(appearance.tashkeel(hijriDate.arabic.localizedDigits))
                }
                .font(.caption2)
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.vertical, 2)
            }
            #else
            // The date the offset lands on is the row's own second line, so the stepper's effect is under the
            // finger. (An Arabic interface pairs the Arabic date with the Gregorian one.)
            Stepper(value: $adhanSettings.hijriOffset, in: -3...3) {
                VStack(alignment: .leading, spacing: 2) {
                    OffsetStepperLabel(title: String(localized: "Hijri Offset"), result: settings.hijriDate?.companionLine,
                                       shift: settings.hijriOffset == 0 && settings.hijriDate != nil
                                           ? nil : hijriOffsetText(plusAtZero: false)) { EmptyView() }

                    if let hijriDate = settings.hijriDate {
                        Text(appearance.tashkeel(hijriDate.arabic.localizedDigits))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
            }
            #endif

            SettingsPictureToggle(String(localized: "Switch Hijri Date at Maghrib"), caption: String(localized: "The Hijri date turns over at Maghrib"), isOn: $adhanSettings.switchHijriDateAtMaghrib, picture: .hijriAtMaghrib)
        }
        .onAppear {
            settings.fetchPrayerTimes()
        }
    }

    private var isWatch: Bool {
        #if os(iOS)
        false
        #else
        true
        #endif
    }
}


#if os(iOS)
/// The adhan choices in two groups, not one run of nineteen names: the tones (with Default, the same
/// six the ALERT TONE picker offers) and then the calls to prayer. The one list behind both Adhan
/// Sound rows, on Notifications and in Prayer Settings' ESSENTIALS.
struct AdhanSoundOptions: View {
    var body: some View {
        Section {
            ForEach(Settings.supportedAlertTones) { option in
                Text(option.title).tag(option.id)
            }
        } header: {
            Text("Tones")
                .foregroundStyle(.secondary)
        }
        Section {
            ForEach(Settings.supportedAdhanRecordings) { option in
                Text(option.title.localizedDigits).tag(option.id)
            }
        } header: {
            Text("Adhans")
                .foregroundStyle(.secondary)
        }
    }
}
#endif

/// A row whose stepper moves a time or a date: what it is, where it stands today with the move in it, and how
/// far it was moved. Its value sat between the name and the buttons until 2026-12-23, three things crowded on
/// one line with nothing to say what they came to (Abu: "manual offsets look chopped too").
struct OffsetStepperLabel<Symbol: View>: View {
    let title: String
    /// Today's time or date, the offset included. Nil before there is a location.
    let result: String?
    /// "+5 min", or nil at zero, which needs no words.
    let shift: String?
    @ViewBuilder var symbol: () -> Symbol

    @Environment(\.appearance) private var appearance

    var body: some View {
        HStack(spacing: 12) {
            symbol()

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundColor(.primary)

                // One line for both, so every row keeps its height as its value changes. Without a time to
                // show, "0 min" holds the line.
                HStack(spacing: 6) {
                    if let result {
                        Text(result)
                            .foregroundColor(.secondary)
                    }
                    if let shift {
                        Text(shift)
                            .fontWeight(.semibold)
                            .foregroundColor(appearance.accent)
                    }
                }
                .font(.subheadline)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

struct PrayerOffsetsView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    private struct Row: Identifiable {
        let key: String
        let title: String
        let value: Binding<Int>
        var id: String { key }
    }

    private var rows: [Row] {
        [
            Row(key: "Fajr", title: "Fajr".prayerDisplay, value: $adhanSettings.offsetFajr),
            Row(key: "Shurooq", title: String(localized: "Sunrise"), value: $adhanSettings.offsetSunrise),
            Row(key: "Dhuhr", title: "Dhuhr".prayerDisplay, value: $adhanSettings.offsetDhuhr),
            Row(key: "Asr", title: "Asr".prayerDisplay, value: $adhanSettings.offsetAsr),
            Row(key: "Maghrib", title: "Maghrib".prayerDisplay, value: $adhanSettings.offsetMaghrib),
            Row(key: "Isha", title: "Isha".prayerDisplay, value: $adhanSettings.offsetIsha),
        ]
    }

    /// "+5 min" or "-5 min". The minus comes with the number.
    private func shiftText(_ minutes: Int) -> String {
        let text = String(localized: "\(minutes) min")
        return minutes > 0 ? "+" + text : text
    }

    // Wide enough to follow a local mosque that runs well off the calculated time, not just to nudge it.
    private func stepper(_ row: Row, time: Date?) -> some View {
        #if os(watchOS)
        // Without its symbol, which left "Maghrib" two thirds of the room between the buttons and cut it.
        Stepper(value: row.value, in: -190...190) {
            SettingsStepperLabel(title: row.title, value: String(localized: "\(row.value.wrappedValue) min"))
        }
        #else
        let minutes = row.value.wrappedValue
        return Stepper(value: row.value, in: -190...190) {
            OffsetStepperLabel(title: row.title, result: time.map { ClockFormat.string($0) },
                               shift: minutes == 0 && time != nil ? nil : shiftText(minutes)) {
                Image(systemName: Settings.prayerSymbol(for: row.key))
                    .foregroundColor(settings.adhanInk(.prayer(row.key)))
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .frame(width: 26)
                    .accessibilityHidden(true)
            }
        }
        .rowSeparatorAtTitle(inset: 38)
        #endif
    }

    /// Today's times with the offsets in them, by the row's key. Friday's Dhuhr is Jumuah.
    private var today: [String: Date] {
        #if os(watchOS)
        return [:]
        #else
        let prayers = settings.getPrayerTimes(for: Date(), fullPrayers: true) ?? []
        return Dictionary(prayers.map { ($0.nameTransliteration == "Jumuah" ? "Dhuhr" : $0.nameTransliteration, $0.time) },
                          uniquingKeysWith: { first, _ in first })
        #endif
    }

    var body: some View {
        let today = today

        Section(header: Text("PRAYER OFFSETS").phoneHeader(), footer: offsetsFooter) {
            ForEach(rows) { stepper($0, time: today[$0.key]) }
        }

        #if os(iOS)
        if rows.contains(where: { $0.value.wrappedValue != 0 }) {
            Section {
                Button(role: .destructive) {
                    settings.hapticFeedback()
                    withSettingsPageAnimation {
                        for row in rows where row.value.wrappedValue != 0 { row.value.wrappedValue = 0 }
                    }
                } label: {
                    SettingsActionLabel(title: String(localized: "Reset Prayer Offsets"),
                                        systemImage: "arrow.counterclockwise", tint: .red)
                }
            }
        }
        #endif
    }

    /// The notes under the steppers, as the section's footer (one grammar, 2026-10-25). Not on the
    /// watch, where they put a screen of reading between the prayers and the Hijri date: a name, its
    /// minutes and the two buttons say it there. The traveling note is for someone traveling.
    @ViewBuilder
    private var offsetsFooter: some View {
        #if os(iOS)
        VStack(alignment: .leading, spacing: 6) {
            Text("Use these offsets to shift the calculated prayer times earlier or later. Negative values move the time earlier, positive values move it later.")
            if settings.travelingMode {
                Text("In traveling mode, Dhuhr offset also affects the combined Dhuhr/Asr prayer, and Maghrib offset also affects the combined Maghrib/Isha prayer.")
            }
        }
        #endif
    }
}

struct NotificationView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.appearance) private var appearance
    #if os(iOS)
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #endif

    @Environment(\.scenePhase) private var scenePhase

    @State private var showAlert: Bool = false
    @State private var notifSettings: UNNotificationSettings?
    @State private var requestAccessAlertMessage: String?
    #if os(iOS)
    @State private var previewPlayer: AVAudioPlayer?
    @State private var isPreviewingAdhan = false
    #endif
    #if os(iOS) && HAS_QURAN
    @ObservedObject private var sunnahReminders = SunnahReminderStore.shared
    #endif

    private var notificationSoundsDisabled: Bool {
        notifSettings?.soundSetting == .disabled
    }

    var body: some View {
        notificationList
        .task { await refresh() }
        #if os(iOS) && HAS_QURAN
        // A recitation started from the bar, the lock screen or a headset ends the preview, as it ends an adhan
        // (2026-12-26). On the next turn: `$isPlaying` is announced before it is stored, and `handBackSession` asks for it.
        .onReceive(QuranPlayer.shared.$isPlaying.receive(on: DispatchQueue.main)) { playing in
            if playing { stopAdhanPreview() }
        }
        #endif
        .onAppear {
            settings.normalizeAdhanSoundSelection()
            requestAuthorizationAndFetchPrayerTimes()
        }
        .onDisappear {
            #if os(iOS)
            stopAdhanPreview()
            #endif
        }
        // Only on becoming ACTIVE (the return from the system Settings app after turning notifications
        // on, which is what this exists for). It used to run on every phase change, so a pulled-down
        // Control Center (`.inactive`) and the backgrounding itself each re-requested authorization,
        // re-fetched the prayer times and could re-present the "Notifications Off" dialog.
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            requestAuthorizationAndFetchPrayerTimes()
        }
        .confirmationDialog("Notifications Off", isPresented: $showAlert, titleVisibility: .visible) {
            // The phone's alone: no app can open the watch's Settings, so the button did nothing there.
            #if os(iOS)
            Button("Open Settings") {
                settings.hapticFeedback()
                openSystemSettings()
            }
            #endif
            Button("Ignore") { }
        } message: {
            Text("Please go to Settings and enable notifications to be notified of prayer times.")
        }
        #if !os(iOS)
        .applyConditionalListStyle()
        #endif
        .navigationTitle("Notifications")
    }

    /// Request Access's answer, on the card (the watch's row) that holds the button, so the dialog
    /// comes out of it rather than the middle of the page (Abu, 2026-12-12).
    private func requestAccessDialog<Anchor: View>(on anchor: Anchor) -> some View {
        anchor.confirmationDialog("Notifications", isPresented: Binding(
            get: { requestAccessAlertMessage != nil },
            set: { if !$0 { requestAccessAlertMessage = nil } }
        ), titleVisibility: .visible) {
            Button("OK") { requestAccessAlertMessage = nil }
            #if os(iOS)
            Button("Open Settings") {
                settings.hapticFeedback()
                requestAccessAlertMessage = nil
                openSystemSettings()
            }
            #endif
        } message: {
            if let msg = requestAccessAlertMessage {
                Text(msg)
            }
        }
    }

    /// The sections on the page-search scaffold (iOS) or a plain list (the watch).
    @ViewBuilder
    private var notificationList: some View {
        #if os(iOS)
        SettingsScopedSearch(scope: .notifications, resolve: resolveSearchDestination) { notificationSections }
        #else
        List {
            Group { notificationSections }
                .themedListRowBackground()
        }
        #endif
    }

    /// The master switch first, then everything it governs. Off, the page is the switch and its note
    /// alone (the iOS Settings app's own Allow Notifications grammar) and every choice under it is kept.
    @ViewBuilder
    private var notificationSections: some View {
        Section(header: Text("ALL NOTIFICATIONS").phoneHeader(), footer: allNotificationsNote) {
            SettingsToggle(String(localized: "Allow Notifications"), isOn: $adhanSettings.notificationsEnabled)
        }
        if adhanSettings.notificationsEnabled {
            enabledNotificationSections
        }
    }

    /// On the watch only once the switch is off, when it says what that did: on, its eight lines stood
    /// between the switch and everything the page is for.
    @ViewBuilder
    private var allNotificationsNote: some View {
        if WatchMetric.pick(true, watch: !adhanSettings.notificationsEnabled) {
            Text(allNotificationsFooter)
        }
    }

    private var allNotificationsFooter: String {
        adhanSettings.notificationsEnabled
            ? String(localized: "Off, the app sends nothing: no prayer alerts or adhan, no nagging, no Islamic dates, and no reminders of any kind. Every choice below is kept for when it comes back on.")
            : String(localized: "Every notification from the app is off. Your choices are kept; turn this on to bring them back.")
    }

    /// The door rows' caption (Settings, Prayer Settings): what the page holds, or that it is all off.
    static var doorSubtitle: String {
        Settings.shared.notificationsEnabled
            ? String(localized: "Prayer alerts, adhan sounds, reminders")
            : String(localized: "All notifications are off")
    }

    @ViewBuilder
    private var enabledNotificationSections: some View {
                #if os(iOS)
                Section(header: Text("PERMISSION")) {
                    permissionCard
                }
                #else
                // watchOS has no detailed permission card UI; offer a simple request-access row instead,
                // and only while the watch has not allowed them.
                // Not on a paired Watch, which schedules nothing and so never asks: the row did nothing there.
                if settings.shouldScheduleNotificationsLocally,
                   let status = notifSettings?.authorizationStatus, status != .authorized, status != .provisional {
                    Section {
                        requestAccessDialog(on: Label("Request Access", systemImage: "checkmark.seal")
                            .foregroundColor(settings.accentColor.color)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                settings.hapticFeedback()
                                Task { @MainActor in await onRequestAccessTapped() }
                            })
                    }
                }
                #endif

                #if os(iOS)
                // ESSENTIALS (Docs/Product/Settings Redesign Design.md, 2026-12-13): the prayers'
                // notifications, which most people come here for, with where they stand as the value,
                // and the adhan they play. What a chosen adhan does follows under ADHAN. Nagging Mode is
                // on Prayer Notifications since 2026-12-22 (a door beside it read as a second system for
                // the same prayers), which left Sunnah Reminders alone under REMINDERS: it sits here.
                EssentialsSection {
                    NavigationLink(destination: LazyDestination { MoreNotificationView() }) {
                        SettingsRowLabel(title: String(localized: "Prayer Notifications"), systemImage: "bell.fill",
                                         tint: SettingsTint.notifications, value: prayerNotificationsSummary.localizedDigits)
                    }

                    SettingsMenuRow(String(localized: "Adhan Sound"), systemImage: "speaker.wave.2.fill",
                                    tint: SettingsTint.notifications, selection: $adhanSettings.adhanNotificationSound) {
                        AdhanSoundOptions()
                    }
                    .onChange(of: settings.adhanNotificationSound) { _ in stopAdhanPreview() }

                    #if HAS_QURAN
                    // The Sunnah Reminders schedule recitations in the Quran reader, so they ship with it.
                    NavigationLink(destination: LazyDestination { SunnahRemindersView() }) {
                        SettingsRowLabel(title: String(localized: "Sunnah Reminders"), systemImage: "bell.and.waves.left.and.right.fill",
                                         tint: SettingsTint.notifications, value: sunnahRemindersSummary.localizedDigits)
                    }
                    #endif
                }
                #else
                // The door first, in a card of its own: it is what most people come here for, and it
                // says where the prayers stand, so the common check needs no push.
                Section {
                    NavigationLink(destination: LazyDestination { MoreNotificationView() }) {
                        SettingsRowLabel(title: String(localized: "Prayer Notifications"), systemImage: "bell.fill",
                                         subtitle: prayerNotificationsSummary.localizedDigits, tint: SettingsTint.notifications)
                    }
                    .tint(settings.accentColor.color)
                }
                #endif

                #if os(iOS)
                if notificationSoundsDisabled || settings.adhanNotificationSound != "default" {
                    Section(header: Text("ADHAN"),
                            footer: Text("A notification can play 30 seconds of the adhan; the app plays it in full.")) {
                        if notificationSoundsDisabled {
                            Label {
                                SettingsCaption(String(localized: "Notification sounds are off in iPhone Settings, so the adhan will be silent.").namingThisDevice)
                            } icon: {
                                Image(systemName: "speaker.slash.fill")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 2)
                        }

                        if settings.adhanNotificationSound != "default" {
                            Label(isPreviewingAdhan ? String(localized: "Stop Preview") : String(localized: "Preview Sound"),
                                  systemImage: isPreviewingAdhan ? "stop.circle.fill" : "play.circle.fill")
                                .foregroundColor(settings.accentColor.color)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    settings.hapticFeedback()
                                    if isPreviewingAdhan {
                                        stopAdhanPreview()
                                    } else {
                                        playAdhanPreview()
                                    }
                                }

                            // The in-app adhan's two switches, together and in plain sight (Abu,
                            // 2026-10-19). With "Default" chosen there is no recording for either to
                            // act on, so they stay out of the way.
                            SettingsToggle(String(localized: "Play Automatically"), caption: String(localized: "The full adhan when the app is open at the time"), isOn: $adhanSettings.adhanAutoPlayInApp)

                            if settings.adhanAutoPlayInApp {
                                SettingsToggle(String(localized: "Play in Silent Mode"), caption: String(localized: "Plays even when the phone is silenced").namingThisDevice, isOn: $adhanSettings.adhanOverridesSilentMode)
                                .settingsDependent()
                            }
                        }
                    }
                }

                Section(header: Text("ALERT TONE"),
                        footer: Text("For prenotifications, the optional times and any prayer with the adhan off. Chime, Ring and Alarm carry through noise.")) {
                    Picker("Alert Tone", selection: $adhanSettings.alertToneSound) {
                        Section {
                            // Tones only, no adhans: this sound plays exactly where the adhan was
                            // declined (prenotifications, optional times, adhan-off prayers).
                            ForEach(Settings.supportedAlertTones) { option in
                                Text(option.title).tag(option.id)
                            }
                        } header: {
                            Text("Alert Tone")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: settings.alertToneSound) { _ in
                        settings.hapticFeedback()
                        stopAdhanPreview()
                    }

                    if settings.alertToneSound != "default" {
                        Label(isPreviewingAdhan ? String(localized: "Stop Preview") : String(localized: "Preview Tone"),
                              systemImage: isPreviewingAdhan ? "stop.circle.fill" : "play.circle.fill")
                            .foregroundColor(settings.accentColor.color)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                settings.hapticFeedback()
                                if isPreviewingAdhan {
                                    stopAdhanPreview()
                                } else {
                                    playAlertTonePreview()
                                }
                            }
                    }
                }
                #endif

                Section(header: Text("THE ISLAMIC CALENDAR").phoneHeader()) {
                    SettingsToggle(String(localized: "Islamic Calendar Notifications"), isOn: $adhanSettings.dateNotifications)

                    if settings.dateNotifications {
                        SettingsToggle(String(localized: "Remind a Day Before"), caption: String(localized: "The evening before each Islamic date"), isOn: $adhanSettings.dateNotificationsDayBefore)
                        .settingsDependent()
                    }
                }

                #if os(iOS)
                // Last on the page: the tips, the tutorial lists, behind one door (2026-12-13). No
                // ADVANCED switch since 2026-10-25: it hid the alert tone and the day-before reminder.
                HelpAndTipsRow(area: .notifications, resolve: resolveSearchDestination)
                #endif
    }

    /// What the Prayer Notifications door leads to, at a glance: "All 5 prayers \u{00B7} 10 min before",
    /// "All 5 prayers \u{00B7} Nagging", "3 of 5 prayers", or "Off". Nagging Mode takes the lead's place: it is
    /// the louder of the two, and the row has room for one.
    private var prayerNotificationsSummary: String {
        let switches = [settings.notificationFajr, settings.notificationDhuhr, settings.notificationAsr,
                        settings.notificationMaghrib, settings.notificationIsha]
        let on = switches.filter { $0 }.count
        let nags = settings.naggingMode && settings.naggingPauseEnd == nil
        guard on > 0 else { return nags ? String(localized: "Nagging") : String(localized: "Off") }
        let prayers = on == 5 ? String(localized: "All 5 prayers") : String(localized: "\(on) of 5 prayers")
        if nags { return [prayers, String(localized: "Nagging")].joined(separator: JoinSeparator.dot) }
        let leads = Set([settings.preNotificationFajr, settings.preNotificationDhuhr, settings.preNotificationAsr,
                         settings.preNotificationMaghrib, settings.preNotificationIsha])
        if leads.count == 1, let lead = leads.first, lead > 0 {
            return String(localized: "\(prayers) \u{00B7} \(lead) min before")
        }
        return prayers
    }

    #if os(iOS)
    @ViewBuilder
    private func notificationPageDestination(_ page: SettingsNotificationsPage) -> some View {
        switch page {
        case .prayerReminders: MoreNotificationView()
        case .prayerRemindersMore: PrayerNotificationWordingView()
        case .naggingMode: MoreNotificationView()
        case .naggingOptions: NaggingOptionsView()
        #if HAS_QURAN
        case .sunnahReminders: SunnahRemindersView()
        #endif
        }
    }

    #if HAS_QURAN
    /// "3 on", or "Off": how many Sunnah reminders are set.
    private var sunnahRemindersSummary: String {
        let count = sunnahReminders.enabledCount
        return count == 0 ? String(localized: "Off") : String(localized: "\(count) on")
    }
    #endif

    private func resolveSearchDestination(_ destination: SettingsSearchEntry.Destination) -> AnyView? {
        switch destination {
        case .notificationsPage(let page): return AnyView(notificationPageDestination(page))
        case .notificationReminders: return AnyView(MoreNotificationView())
        default: return nil
        }
    }
    #endif

    #if os(iOS)
    /// At the accessibility sizes the card stacks: side by side, the pill hyphenated the title
    /// ("Per-mission") and the two buttons shrank their text to "Request A..." and "Open Sett...".
    private var permissionCardStacks: Bool { dynamicTypeSize.isAccessibilitySize }

    /// One quiet row while everything is as it should be, the full card only when something is wrong
    /// (Abu, 2026-10-10: the card's status rows and buttons led the page even when all was well).
    /// Before the status arrives the row stands in, redacted, so the page opens at its usual height and
    /// grows only in the case that needs the card.
    private var permissionCard: some View {
        Group {
            if notifSettings == nil || notificationsFullyAllowed {
                allowedRow
            } else {
                // Request Access lives on this card, so its answer comes out of it.
                requestAccessDialog(on: fullPermissionCard)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: notifSettings?.authorizationStatus.rawValue)
    }

    /// Allowed, with alerts and sounds on. Provisional or quiet delivery still gets the full card.
    private var notificationsFullyAllowed: Bool {
        guard let notifSettings else { return false }
        return notifSettings.authorizationStatus == .authorized
            && notifSettings.alertSetting == .enabled
            && notifSettings.soundSetting == .enabled
    }

    /// The card's Open Settings, as the whole row.
    private var allowedRow: some View {
        Button {
            settings.hapticFeedback()
            openSystemSettings()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundColor(settings.accentColor.color)
                    .accessibilityHidden(true)

                Text("Notifications Allowed")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)

                Spacer(minLength: 8)

                Image(systemName: "arrow.up.forward.app")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .redacted(reason: notifSettings == nil ? .placeholder : [])
        .accessibilityHint("Opens this app's notification settings")
    }

    private var fullPermissionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
                if permissionCardStacks {
                    VStack(alignment: .leading, spacing: 8) {
                        permissionTitle
                        permissionPill
                    }
                } else {
                    HStack {
                        permissionTitle

                        Spacer()

                        permissionPill
                            .padding(.trailing, -6)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.25), value: permissionPillText)

            // Always present - not gated on the async fetch - so the card renders at its final
            // height from the FIRST frame. The rows used to appear only once the notification
            // settings arrived, which visibly grew the card (and the sheet around it) right after
            // opening. Redacted placeholders hold the exact space while the fetch is in flight.
            VStack(spacing: 8) {
                infoRow(String(localized: "Status"), notifSettings.map { statusText($0.authorizationStatus) } ?? String(localized: "Allowed"))
                infoRow(String(localized: "Alerts"), notifSettings.map { notificationSettingText($0.alertSetting) } ?? String(localized: "On"))
                infoRow(String(localized: "Sounds"), notifSettings.map { notificationSettingText($0.soundSetting) } ?? String(localized: "On"))
            }
            .font(.footnote)
            .redacted(reason: notifSettings == nil ? .placeholder : [])

            if permissionCardStacks {
                stackedPermissionButtons
            } else {
                // Side by side at the reader's text size or a size or two smaller, both together, and
                // past that stacked as at the accessibility sizes: each title used to shrink to half on
                // its own (2026-12-10).
                ShrinkTogether {
                    HStack(spacing: 10) {
                        requestAccessButton(stacked: false)
                        openSettingsButton(stacked: false)
                    }
                } fallback: {
                    stackedPermissionButtons
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                // The reading theme's card color when there is one (the system card was white on Sepia).
                .fill(appearance.themeRowBackground ?? Color(UIColor.secondarySystemBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                )
        )
        .animation(.easeInOut(duration: 0.25), value: notifSettings?.authorizationStatus.rawValue)
    }

    private var permissionTitle: some View {
        Label("Permission", systemImage: "bell.badge")
            .font(.headline)
            .foregroundColor(settings.accentColor.color)
    }

    private var permissionPill: some View {
        Text(permissionPillText)
            .font(.caption.weight(.semibold))
            .foregroundColor(.white)
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(ChipShape(.caption).fill(permissionPillColor))
            .overlay(ChipShape(.caption).stroke(Color.primary.opacity(0.12), lineWidth: 1))
    }

    // Plain-style Buttons, which a List row lets each answer its own taps (default-style ones in one
    // row all fire together). They were tap gestures, which VoiceOver read as the symbol's name
    // ("Verified") and a caption rather than as a button.
    private func requestAccessButton(stacked: Bool) -> some View {
        Button {
            settings.hapticFeedback()
            Task { @MainActor in
                await onRequestAccessTapped()
            }
        } label: {
            smallButton(String(localized: "Request Access"), systemImage: "checkmark.seal", stacks: stacked)
        }
        .buttonStyle(.plain)
    }

    private func openSettingsButton(stacked: Bool) -> some View {
        Button {
            settings.hapticFeedback()
            openSystemSettings()
        } label: {
            smallButton(String(localized: "Open Settings"), systemImage: "gear", stacks: stacked)
        }
        .buttonStyle(.plain)
    }

    private var stackedPermissionButtons: some View {
        VStack(spacing: 10) {
            requestAccessButton(stacked: true)
            openSettingsButton(stacked: true)
        }
    }
    #endif

    private var permissionPillText: String {
        statusText(notifSettings?.authorizationStatus ?? .notDetermined)
    }

    private var permissionPillColor: Color {
        guard let status = notifSettings?.authorizationStatus else { return .secondary }
        switch status {
        case .authorized, .provisional, .ephemeral:
            return settings.accentColor.color
        case .denied:
            return .red
        case .notDetermined:
            return .orange
        @unknown default:
            return .secondary
        }
    }

    private func infoRow(_ left: String, _ right: String) -> some View {
        HStack {
            Text(left)
                .foregroundColor(.secondary)

            Spacer()

            Text(right)
                .foregroundColor(.primary)
        }
        // "Status, Not asked": one stop, not the label and the value apart.
        .accessibilityElement(children: .combine)
    }

    private func statusText(_ s: UNAuthorizationStatus) -> String {
        switch s {
        case .notDetermined: return String(localized: "Not asked")
        case .denied: return String(localized: "Denied")
        case .authorized: return String(localized: "Allowed")
        case .provisional: return String(localized: "Provisional")
        case .ephemeral: return String(localized: "Ephemeral")
        @unknown default: return String(localized: "Unknown")
        }
    }

    private func notificationSettingText(_ s: UNNotificationSetting) -> String {
        switch s {
        case .enabled: return String(localized: "On")
        case .disabled: return String(localized: "Off")
        case .notSupported: return String(localized: "N/A")
        @unknown default: return String(localized: "Unknown")
        }
    }

    /// The watch never stacks these. A function rather than the literal `false`: with the literal,
    /// the watchOS compile of this shared file warned "will never be executed" (Quality Guide T1).
    private var smallButtonsStack: Bool {
        #if os(iOS)
        return permissionCardStacks
        #else
        return false
        #endif
    }

    /// `stacks`: one of a column of full-width buttons; nil, as the card is laid out (`smallButtonsStack`).
    private func smallButton(_ title: String, systemImage: String, stacks: Bool? = nil) -> some View {
        let stacks = stacks ?? smallButtonsStack
        return HStack(spacing: 6) {
            // Hidden: SF Symbols carry their own traits, and checkmark.seal made the button
            // "Request Access, selected".
            Image(systemName: systemImage)
                .accessibilityHidden(true)

            // No shrinking of its own: side by side the pair steps down together (`permissionCard`).
            Text(title)
                .font(.footnote.weight(.semibold))
                .lineLimit(stacks ? nil : 1)
        }
        // Full width once the buttons stack, so the pair reads as one column of equal targets.
        .frame(maxWidth: stacks ? .infinity : nil, minHeight: 44, alignment: .leading)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(settings.accentColor.color.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(settings.accentColor.color.opacity(0.35), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func openSystemSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
        #endif
    }

    @MainActor
    private func refresh() async {
        let center = UNUserNotificationCenter.current()
        notifSettings = await center.notificationSettings()
    }

    private func requestAuthorizationAndFetchPrayerTimes() {
        settings.requestNotificationAuthorization {
            // Answered just now, or changed in the Settings app: the card on this page says which (2026-12-26).
            Task { await refresh() }
            settings.fetchPrayerTimes {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    if settings.showNotificationAlert {
                        showAlert = true
                    }
                }
            }
        }
    }

    @MainActor
    private func onRequestAccessTapped() async {
        let center = UNUserNotificationCenter.current()
        let current = await center.notificationSettings()
        switch current.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            requestAccessAlertMessage = String(localized: "Notifications are already turned on.")
        case .denied:
            requestAccessAlertMessage = String(localized: "Notifications are turned off. Open Settings to enable them.")
        case .notDetermined:
            _ = await settings.requestNotificationAuthorization()
            await refresh()
        @unknown default:
            requestAccessAlertMessage = String(localized: "Unable to change notification settings.")
        }
    }

    #if os(iOS)
    /// Previews the full adhan rather than the 30-second notification cut, so it can run for several
    /// minutes - hence the stop control instead of a fire-and-forget tap.
    private func playAdhanPreview() {
        playPreview(resource: settings.adhanFullSoundResource(for: settings.adhanNotificationSound))
    }

    /// Previews the alert tone, using the same `-short` cut a notification actually plays rather than the
    /// full recording - the point of the preview is to hear what the notification will sound like.
    private func playAlertTonePreview() {
        let filename = settings.alertToneSoundFilename(for: settings.alertToneSound)
        playPreview(resource: filename.map { String($0.dropLast(4)) })   // strip ".caf"
    }

    private func playPreview(resource: String?) {
        stopAdhanPreview()

        guard let resource,
              let path = Bundle.main.path(forResource: resource, ofType: "caf") else { return }

        // One sound at a time: a recitation pauses, and an adhan or a voice reading aloud ends.
        ArabicSpeech.quietOtherAudio?()
        ArabicSpeech.giveWay()
        ForegroundAdhanPlayer.giveWay()

        do {
            // Decoding the file touches no audio hardware, so the player is made here; it is prepared
            // on the lane below, because `prepareToPlay()` activates the session itself when nothing
            // has yet (AVAudioSession_iOS.mm:978), the same hang risk as the activation (2026-10-12).
            let player = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
            previewPlayer = player
            isPreviewingAdhan = true
            ArabicSpeech.sessionHolders.insert("preview")

            let duration = player.duration
            DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.25) {
                if previewPlayer === player {
                    stopAdhanPreview()
                }
            }

            // Configuring and activating the session blocks the caller for hundreds of milliseconds -
            // a visible hang on the main thread (Xcode's "AVAudioSession Hang Risk"). It runs on the
            // shared serial lane and the preview starts in its completion, so the order (category,
            // activation, play) is unchanged; the identity check drops the start if the preview was
            // stopped while we were activating.
            AudioSessionLane.queue.async {
                do {
                    let session = AVAudioSession.sharedInstance()
                    try session.setCategory(.playback, mode: .default, options: [.duckOthers])
                    try session.setActive(true)
                } catch {
                    // Still play: a failed activation usually means another app holds the session,
                    // and a quiet preview beats a swallowed one.
                    logger.error("Adhan preview session failed: \(error.localizedDescription)")
                }
                // Preload the buffers here, off the main thread, with the session already active.
                player.prepareToPlay()
                DispatchQueue.main.async {
                    guard previewPlayer === player else { return }   // stopped while we activated
                    player.play()
                }
            }
        } catch {
            logger.error("Adhan preview playback failed: \(error.localizedDescription)")
        }
    }

    private func stopAdhanPreview() {
        // With no preview playing the session is somebody else's: leaving this page or choosing another
        // sound switched it off under a recitation (2026-12-25).
        guard let previewPlayer else { return }
        previewPlayer.stop()
        self.previewPlayer = nil
        isPreviewingAdhan = false
        ArabicSpeech.sessionHolders.remove("preview")
        // Same lane as the activation, so a stop that lands while the preview is still activating is
        // applied after it rather than racing ahead of it and leaving the session live.
        ArabicSpeech.handBackSession()
    }
    #endif
}

struct MoreNotificationView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.scenePhase) private var scenePhase

    @State private var showAlert: Bool = false

    /// A prayer with a row on this screen: its switch and its lead time, by key path, so one list
    /// serves the five prayers, Shurooq and whichever optional times the Adhan tab shows.
    private struct PrayerRow: Identifiable {
        let name: String
        let notification: ReferenceWritableKeyPath<Settings, Bool>
        let lead: ReferenceWritableKeyPath<Settings, Int>
        var id: String { name }
    }

    /// In the day's order. The optional times appear only while they are shown on the Adhan tab,
    /// since a notification for a time the app does not display would be a surprise.
    private var rows: [PrayerRow] {
        var list: [PrayerRow] = [
            .init(name: "Fajr", notification: \.notificationFajr, lead: \.preNotificationFajr),
            .init(name: "Shurooq", notification: \.notificationSunrise, lead: \.preNotificationSunrise),
        ]
        if settings.showDuha {
            list.append(.init(name: "Duhaa", notification: \.notificationDuha, lead: \.preNotificationDuha))
        }
        list += [
            .init(name: "Dhuhr", notification: \.notificationDhuhr, lead: \.preNotificationDhuhr),
            .init(name: "Asr", notification: \.notificationAsr, lead: \.preNotificationAsr),
            .init(name: "Maghrib", notification: \.notificationMaghrib, lead: \.preNotificationMaghrib),
            .init(name: "Isha", notification: \.notificationIsha, lead: \.preNotificationIsha),
        ]
        if settings.showIslamicMidnight {
            list.append(.init(name: "Islamic Midnight", notification: \.notificationIslamicMidnight, lead: \.preNotificationIslamicMidnight))
        }
        if settings.showLastThird {
            list.append(.init(name: "Last Third", notification: \.notificationLastThird, lead: \.preNotificationLastThird))
        }
        return list
    }

    /// The five obligatory prayers, which the All Prayers switch and lead govern. Shurooq and the
    /// optional times keep their own rows: nobody wants a Shurooq alert because they wanted Fajr's.
    private static let obligatory = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]

    private var obligatoryRows: [PrayerRow] { rows.filter { Self.obligatory.contains($0.name) } }

    private var allPrayersOn: Bool { obligatoryRows.allSatisfy { settings[keyPath: $0.notification] } }

    private var allPrayersBinding: Binding<Bool> {
        Binding(
            get: { allPrayersOn },
            set: { newValue in
                withAnimation {
                    for row in obligatoryRows { settings[keyPath: row.notification] = newValue }
                }
            }
        )
    }

    /// The lead every obligatory prayer shares, or Fajr's when they differ (the stepper then moves
    /// them all onto one value, which is what a stepper on an "all" row means).
    private var allLeadsBinding: Binding<Int> {
        Binding(
            get: { settings.preNotificationFajr },
            set: { newValue in
                withAnimation {
                    for row in obligatoryRows { settings[keyPath: row.lead] = newValue }
                }
            }
        )
    }

    /// What the switch does, or which prayers while it is only some of them: it reads off then, and "off" alone
    /// said nothing about the four that were still on. Nagging Mode's caption does the same.
    private var allPrayersCaption: String {
        let on = obligatoryRows.filter { settings[keyPath: $0.notification] }
        guard !on.isEmpty, on.count < obligatoryRows.count else { return String(localized: "A notification when each prayer begins") }
        let names = on.map(\.name.prayerDisplay)
        return String(localized: "On for \(names.sentenceList { list in list.formatted(.list(type: .and)) })")
    }

    /// The reminder the five share, or that they differ, as Start Nagging says.
    private var allLeadsText: String {
        let leads = Set(obligatoryRows.map { settings[keyPath: $0.lead] })
        return leads.count == 1 ? Self.leadText(settings.preNotificationFajr) : String(localized: "Differs")
    }

    private func binding<T>(_ keyPath: ReferenceWritableKeyPath<Settings, T>) -> Binding<T> {
        Binding(get: { settings[keyPath: keyPath] }, set: { settings[keyPath: keyPath] = $0 })
    }

    /// A reminder's lead as its stepper says it. None is "Off": "At the time" beside Remind Before read as a
    /// second notification at the same minute.
    static func leadText(_ minutes: Int) -> String {
        minutes == 0 ? String(localized: "Off") : String(localized: "\(minutes) min before")
    }

    /// The symbol each prayer's row wears: the Manual Offsets steppers' for the daily prayers, the
    /// Optional Prayers switches' for the optional times.
    private static func symbol(for prayer: String) -> String {
        switch prayer {
        case "Fajr": return "sunrise"
        case "Shurooq": return "sunrise.fill"
        case "Duhaa": return "sun.haze.fill"
        case "Dhuhr": return "sun.max"
        case "Asr": return "sun.min"
        case "Maghrib": return "sunset"
        case "Isha": return "moon"
        case "Islamic Midnight": return "moon.fill"
        case "Last Third": return "moon.stars.fill"
        default: return "bell.fill"
        }
    }

    /// The row's trailing read-out: "10 min before \u{00B7} Adhan", "Tone", "On", "Off".
    private func summary(for row: PrayerRow) -> String {
        let nagging = naggingPart(for: row)
        guard settings[keyPath: row.notification] else { return nagging ?? String(localized: "Off") }
        let lead = settings[keyPath: row.lead]
        var parts = lead > 0 ? [Self.leadText(lead)] : []
        if Settings.adhanEligiblePrayerNames.contains(row.name), settings.adhanNotificationSound != "default" {
            if settings.playsAdhanSound(forPrayer: row.name) {
                parts.append(settings.adhanClipLength(forPrayer: row.name) == .short ? String(localized: "Short adhan") : String(localized: "Adhan"))
            } else {
                parts.append(String(localized: "Tone"))
            }
        }
        if let nagging { parts.append(nagging) }
        return parts.isEmpty ? String(localized: "On") : parts.joined(separator: JoinSeparator.dot)
    }

    /// Nagging in a row's read-out, only while some prayers are nagged and some are not: with all five on, the
    /// switch above already says so. When it starts is on the prayer's page (it wrapped to a third line here).
    private func naggingPart(for row: PrayerRow) -> String? {
        guard settings.isNagged(row.name), settings.naggedPrayers.count < Settings.naggablePrayers.count else { return nil }
        return String(localized: "Nagging")
    }

    var body: some View {
        notificationBody
    }

    // Revamped 2026-10-19 (Abu: "too complicated and ugly"). It was a Nagging Mode door (its third),
    // a wording switch, an all-prayers switch that read OFF while five of six were on (Shurooq counted),
    // and then nine identical four-control blocks behind Advanced Settings, five of which vanished
    // whenever a nagging deadline was on, so Isha's adhan could not be turned off while Isha was being
    // nagged about. Now: the all-prayers controls, one row per prayer with its state as the value and
    // its own page behind it, and the wording switch. Nothing hides, so no Advanced switch.
    //
    // 2026-12-22 (Abu: nagging mode is "too confusing and too separate from normal prayer time
    // notifications"): Nagging Mode came back as a row, not a door. Everything one prayer sends, from the
    // reminder before it to the last "Did you pray?", is set here for the five and on the prayer's own
    // page for one, and the first section draws the day it makes: every prayer, every notification, at
    // today's times (the same day, later: "have like a preview showing all prayer notifications and allow
    // me to turn it off"; it was one prayer's timeline, standing for the rest).
    private var notificationBody: some View {
        List {
            Group {
            #if os(iOS)
            PausedNotificationsSection()
            PrayerNotificationsPreview()
            #endif

            Section(header: Text("ALL PRAYERS").phoneHeader(), footer: Text("Sets the five prayers at once. Each one can differ below.")) {
                SettingsToggle(String(localized: "All Prayers"), caption: allPrayersCaption, isOn: allPrayersBinding)

                // Nothing to remind about before a prayer that sends nothing.
                if obligatoryRows.contains(where: { settings[keyPath: $0.notification] }) {
                    Stepper(value: allLeadsBinding, in: 0...120, step: 1) {
                        SettingsStepperLabel(title: String(localized: "Remind Before"), value: allLeadsText)
                    }
                }

                NaggingModeRows()
            }

            Section(header: Text("EACH PRAYER")) {
                ForEach(rows) { row in
                    NavigationLink(destination: LazyDestination {
                        PrayerNotificationDetailView(prayerName: row.name,
                                                     preNotificationTime: binding(row.lead),
                                                     isNotificationOn: binding(row.notification))
                    }) {
                        // The row grammar every settings link uses (chip, title, value), with the
                        // Manual Offsets page's symbol for each prayer.
                        SettingsRowLabel(title: row.name.prayerDisplay, systemImage: Self.symbol(for: row.name),
                                         tint: SettingsTint.notifications, value: summary(for: row))
                    }
                    .tint(settings.accentColor.color)
                }
            }

            // How every prayer notification is worded, one door down (Settings Redesign Design.md: the
            // page ran three screens). The watch keeps it on the page.
            #if os(iOS)
            MoreOptionsSection(caption: SettingsNotificationsPage.prayerRemindersMore.caption,
                               tint: SettingsTint.notifications) {
                PrayerNotificationWordingView()
            }
            #else
            PrayerNotificationWordingSection()
            #endif
            }
            .themedListRowBackground()
        }
        .onAppear {
            settings.requestNotificationAuthorization {
                settings.fetchPrayerTimes() {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        if settings.showNotificationAlert {
                            showAlert = true
                        }
                    }
                }
            }
        }
        // Same rule as the notifications root above: on becoming active only, never on `.inactive`
        // (Control Center, a banner) or on the way to the background.
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            settings.requestNotificationAuthorization {
                settings.fetchPrayerTimes() {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        if settings.showNotificationAlert {
                            showAlert = true
                        }
                    }
                }
            }
        }
        .onDisappear {
            settings.fetchPrayerTimes(notification: true)
        }
        .confirmationDialog("Notifications Off", isPresented: $showAlert, titleVisibility: .visible) {
            #if os(iOS)
            Button("Open Settings") {
                settings.hapticFeedback()
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                }
            }
            #endif
            Button("Ignore") { }
        } message: {
            Text("Please go to Settings and enable notifications to be notified of prayer times.")
        }
        .applyConditionalListStyle()
        .navigationTitle("Prayer Notifications")
    }
}

/// Prayer Notifications' More Options: how every prayer notification is worded. `-settingsOpen
/// prayerRemindersMore` opens it on launch (DEBUG).
struct PrayerNotificationWordingView: View {
    var body: some View {
        List {
            PrayerNotificationWordingSection()
                .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("More Options")
    }
}

/// The wording switches. The gloss is part of every prayer notification's wording, and a nag body
/// names the prayer too, so this applies whatever else is on.
struct PrayerNotificationWordingSection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    var body: some View {
        Section(header: Text("WORDING")) {
            // Today's Maghrib notification, worded by the switches under it (Abu, 2026-12-13:
            // previews everywhere); a sample one before the app has a place and its prayer times.
            #if os(iOS)
            PrayerNotificationPreview(text: settings.prayerNotificationPreviewBody())
            #endif

            SettingsToggle(String(localized: "Show English Meanings"), caption: String(localized: "Adds each prayer's meaning in English after its name, like \u{201C}Maghrib (sunset)\u{201D}."), isOn: $adhanSettings.prayerNotificationEnglishNames)

            SettingsToggle(String(localized: "Say When Each Prayer Ends"), caption: String(localized: "Adds to each notification the time that prayer's window closes."), isOn: $adhanSettings.prayerNotificationEndTimes)

            // Scholars differ on where Isha's time ends; the notification follows the reader's view.
            // Two choices, so two segments under the title, the Hijazi Marks picker's shape: a
            // menu picker under a two-line caption dropped its value onto a line of its own.
            if settings.prayerNotificationEndTimes {
                VStack(alignment: .leading, spacing: 10) {
                    // The watch's picker row draws its own title (and `labelsHidden` does not hide it).
                    #if os(iOS)
                    SettingsControlLabel(title: String(localized: "Isha Ends At"), caption: String(localized: "Scholars differ on when Isha's time runs out: at Islamic midnight, per Sahih Muslim, or at Fajr."))
                    #endif
                    Picker(String(localized: "Isha Ends At"), selection: $adhanSettings.prayerNotificationIshaEndsAtFajr) {
                        Text("Islamic Midnight").tag(false)
                        Text("Fajr".prayerDisplay).tag(true)
                    }
                    #if os(iOS)
                    .pickerStyle(.segmented)
                    #endif
                    .labelsHidden()
                }
                .padding(.vertical, WatchMetric.pick(4, watch: 0))
                .onChange(of: settings.prayerNotificationIshaEndsAtFajr) { _ in settings.hapticFeedback() }
            }
        }
    }
}

#if os(iOS)
/// A prayer notification as the Lock Screen shows it: the app's icon and name, "now", and the text.
/// The WORDING section's preview, so the switches there show what they change.
private struct PrayerNotificationPreview: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(AppIdentifiers.appName)
                .resizable()
                .scaledToFit()
                .frame(width: 38, height: 38)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(AppIdentifiers.displayName)
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    Text("now")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Text(text.localizedDigits)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.primary.opacity(0.06)))
        .padding(.vertical, 4)
        .rowSeparatorAtTitle(inset: 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Notification preview: \(text)"))
    }
}
#endif

#if os(iOS)
/// What one prayer sends today, in the order it arrives: the reminder before it, the prayer itself, the check-in,
/// the "Did you pray?" reminders, and the time they run up to. Real times and the current choices, so a switch
/// under it shows what it does as it is flipped. Nothing to show before the app has a place.
struct PrayerNotificationDay: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let prayer: String
    let notifies: Bool
    let lead: Int

    struct Moment: Identifiable {
        let id: String
        let systemImage: String
        let title: String
        let detail: String
        let time: Date
        /// False for a moment that sends nothing: the prayer with its notification off, and its end.
        let sends: Bool
    }

    /// The moments of `prayer`, which begins at `begins`, against the times that end it. Pure, so a test can
    /// read the story for any set of choices.
    /// `second`: the prayer a traveler joins to this one. The pair is one prayer, asked about at the second's end.
    static func moments(prayer: String, pairedWith second: String? = nil, begins: Date, ends: [(name: String, time: Date)],
                        notifies: Bool, lead: Int, settings: Settings) -> [Moment] {
        let asked = second ?? prayer
        let name = (second.map { "\(prayer)/\($0)" } ?? prayer).prayerDisplay
        var list: [Moment] = []
        if notifies, lead > 0, settings.pauseEnd(.preNotifications) == nil {
            list.append(Moment(id: "lead", systemImage: "bell.fill", title: String(localized: "Reminder"),
                               detail: String(localized: "\(lead) min before"),
                               time: begins.addingTimeInterval(-Double(lead) * 60), sends: true))
        }
        let calls = notifies && settings.adhanNotificationSound != "default" && settings.playsAdhanSound(forPrayer: prayer)
        list.append(Moment(id: "begins", systemImage: calls ? "speaker.wave.2.fill" : (notifies ? "bell.fill" : "bell.slash"),
                           title: String(localized: "\(name) begins"),
                           detail: calls ? String(localized: "Adhan") : (notifies ? String(localized: "Notification") : String(localized: "No notification")),
                           time: begins, sends: notifies))
        let nags = settings.isNagged(asked) && settings.naggingPauseEnd == nil
        // As the scheduler has it (`Settings.nagFollowUpTime`): none once the closing reminders have begun
        // (2026-12-26: a long start and a late check-in promised one that never came).
        let checkIn = begins.addingTimeInterval(Double(settings.naggingFollowUpMinutes) * 60)
        let closing = ends.map { $0.time.addingTimeInterval(-Double(settings.naggingStart(forPrayer: asked)) * 60) }.min()
        if nags, settings.naggingFollowUpMinutes > 0, closing.map({ checkIn < $0 }) ?? true {
            let after = settings.naggingFollowUpMinutes
            list.append(Moment(id: "checkin", systemImage: "questionmark.bubble.fill", title: String(localized: "Have you prayed yet?"),
                               detail: String(localized: "\(after) min after"),
                               time: begins.addingTimeInterval(Double(after) * 60), sends: true))
        }
        for end in ends {
            if nags {
                let start = settings.naggingStart(forPrayer: asked)
                list.append(Moment(id: "nag.\(end.name)", systemImage: "exclamationmark.bubble.fill",
                                   title: String(localized: "Did you pray \(name)?"),
                                   detail: settings.naggingScheduleLine(forStart: start),
                                   time: end.time.addingTimeInterval(-Double(start) * 60), sends: true))
            }
            list.append(Moment(id: "end.\(end.name)", systemImage: "flag.fill", title: end.name.prayerDisplay,
                               detail: String(localized: "\(name)\u{2019}s time ends"), time: end.time, sends: false))
        }
        return list
    }

    /// Today's, or an empty list with no place to work the times out for.
    private var moments: [Moment] {
        let now = Date()
        guard let today = settings.getPrayerTimes(for: now, fullPrayers: true),
              let begins = today.first(where: { $0.nameTransliteration == prayer || (prayer == "Dhuhr" && $0.nameTransliteration == "Jumuah") })?.time
        else { return [] }
        // With nagging off the story still names the end, by the first of the times that could end it.
        // While traveling the second of a pair sends nothing of its own, as the caption under its switch says.
        if settings.travelingMode, prayer == "Asr" || prayer == "Isha",
           settings.travelingGapPrayer(now: now)?.gap.nameTransliteration != prayer { return [] }
        let second = settings.travelingMode ? ["Dhuhr": "Asr", "Maghrib": "Isha"][prayer] : nil
        let all = NaggingDeadline.asking(second ?? prayer)
        let asked = settings.isNagged(second ?? prayer) ? all.filter { settings[keyPath: $0.key] } : Array(all.prefix(1))
        let ends = asked.compactMap { deadline in endTime(of: deadline, today: today, now: now).map { (name: deadline.endName, time: $0) } }
        return Self.moments(prayer: prayer, pairedWith: second, begins: begins, ends: ends, notifies: notifies, lead: lead, settings: settings)
    }

    private func endTime(of deadline: NaggingDeadline, today: [Prayer], now: Date) -> Date? {
        switch deadline.id {
        case "midnight":
            guard let here = settings.currentLocation else { return nil }
            return settings.optionalPrayers(for: now, at: here, duha: false, islamicMidnight: true, lastThird: false).first?.time
        case "fajr":
            guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) else { return nil }
            return settings.getPrayerTimes(for: tomorrow, fullPrayers: true)?.first { $0.nameTransliteration == "Fajr" }?.time
        default:
            return today.first { $0.nameTransliteration == deadline.endName }?.time
        }
    }

    var body: some View {
        let moments = moments
        if !moments.isEmpty {
            Section {
                if !settings.notificationPreviewHidden {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(moments) { moment in
                            NotificationMomentRow(moment: moment, isLast: moment.id == moments.last?.id)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                NotificationPreviewHeader(title: String(localized: "TODAY\u{2019}S \(prayer.prayerDisplay)"))
            }
        }
    }
}

/// One moment of a prayer's timeline: its symbol in a circle, what arrives, and when. Nagging Options draws its
/// schedule with the same row (no time: it is every prayer's).
struct NotificationMomentRow: View {
    private let settings = Settings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let moment: PrayerNotificationDay.Moment
    var isLast = true
    var showsTime = true

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            NotificationMomentSymbol(systemImage: moment.systemImage, sends: moment.sends)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(alignment: .top) {
                    // The line from this moment to the next.
                    if !isLast {
                        Rectangle()
                            .fill(Color.primary.opacity(0.12))
                            .frame(width: 2)
                            .padding(.top, 28)
                    }
                }
                .accessibilityHidden(true)

            let words = VStack(alignment: .leading, spacing: 1) {
                Text(moment.title)
                    .font(.subheadline.weight(moment.sends ? .semibold : .regular))
                    .foregroundColor(moment.sends ? .primary : .secondary)
                Text(moment.detail.localizedDigits)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            let time = Text(settings.formatDate(moment.time))
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
                .foregroundColor(moment.sends ? .primary : .secondary)

            // At the accessibility sizes the time goes under the words, as every settings row stacks there.
            if !showsTime {
                words.frame(maxWidth: .infinity, alignment: .leading)
            } else if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) { words; time }
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                words.frame(maxWidth: .infinity, alignment: .leading)
                time.fixedSize()
            }
        }
        .padding(.bottom, isLast ? 0 : 10)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// The circle a notification's symbol sits in, in the accent while it sends something.
struct NotificationMomentSymbol: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let systemImage: String
    let sends: Bool

    var body: some View {
        Image(systemName: systemImage)
            // A fixed size, as the row chips' symbols: scaled, it outgrew its circle at the large sizes.
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(sends ? settings.accentColor.color : .secondary)
            .frame(width: 28, height: 28)
            .background(Circle().fill(sends ? settings.accentColor.color.opacity(0.18) : Color.primary.opacity(0.08)))
    }
}

/// The header of every preview of what the prayers will send, with its Hide. Hidden, the header stays with
/// Show, so the way back is where the preview was; the choice is one for all of them.
struct NotificationPreviewHeader: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    let title: String

    var body: some View {
        let hidden = settings.notificationPreviewHidden
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .textCase(.uppercase)
            Spacer(minLength: 8)
            SectionHeaderAction(hidden ? String(localized: "Show") : String(localized: "Hide")) {
                withAnimation(.easeInOut) { settings.notificationPreviewHidden = !hidden }
            }
            .accessibilityLabel(hidden ? Text("Show Preview") : Text("Hide Preview"))
        }
    }
}

/// Every notification the prayers will send today, a line for each prayer: the reminder before it, the prayer,
/// and "Did you pray?", each in its own column, so a switch under it shows what it does to the whole day. A
/// column nobody uses is not drawn. The symbol is that prayer's own switch.
struct PrayerNotificationsPreview: View {
    private let settings = Settings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Room for "Maghrib" and "Shurooq"; a longer name ("Islamic Midnight") takes a second line.
    @ScaledMetric(relativeTo: .subheadline) private var nameWidth: CGFloat = 64
    /// Shurooq and the optional times are listed while they are on. One turned off here keeps its line until the
    /// page is left, so the tap that did it can be taken back.
    @State private var turnedOffHere: Set<String> = []

    var body: some View {
        let rows = settings.notificationDay(keeping: turnedOffHere)
        if !rows.isEmpty {
            Section {
                if !settings.notificationPreviewHidden {
                    Group {
                        if dynamicTypeSize.isAccessibilitySize {
                            stacked(rows)
                        } else {
                            // The table while it fits, drawn closer on a small phone; a line for each notification
                            // where neither does (a large text size, a language with longer words).
                            ViewThatFits(in: .horizontal) {
                                table(rows)
                                table(rows, tight: true)
                                stacked(rows)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                    // Every one of them is held back: the times are the day's, but none will sound.
                    .opacity(settings.pauseEnd(.all) == nil ? 1 : 0.4)
                }
            } header: {
                NotificationPreviewHeader(title: String(localized: "TODAY\u{2019}S NOTIFICATIONS"))
            } footer: {
                if !settings.notificationPreviewHidden {
                    // "+3" beside a time is said only while one is drawn.
                    Text("Tap a symbol to turn that prayer on or off.")
                        + (rows.contains { $0.questions.count > 1 }
                           ? Text(verbatim: " ") + Text("The + is how many more times it asks, until you answer.")
                           : Text(verbatim: ""))
                }
            }
        }
    }

    private static var before: String { String(localized: "Before", comment: "Column: the reminder before a prayer") }
    private static var onTime: String { String(localized: "On Time", comment: "A prayer's notification: when its time starts") }
    private static var question: String { String(localized: "Did you pray?") }

    private func table(_ rows: [Settings.NotificationDayRow], tight: Bool = false) -> some View {
        let reminds = rows.contains { $0.reminder != nil }
        let asks = rows.contains { !$0.questions.isEmpty }
        return Grid(alignment: .leading, horizontalSpacing: tight ? 8 : 12, verticalSpacing: 0) {
            // One column needs no name.
            if reminds || asks {
                GridRow {
                    // One blank for the symbols and one for the names: a single cell across both kept the names'
                    // column from filling the row, and left a strip on the right.
                    Color.clear.frame(width: 0, height: 0)
                    Color.clear.frame(width: 0, height: 0)
                    if reminds { columnTitle(Self.before) }
                    columnTitle(Self.onTime)
                    if asks { columnTitle(Self.question) }
                }
                .padding(.bottom, 2)
            }

            ForEach(rows) { row in
                GridRow {
                    symbolSwitch(row)

                    Text(row.displayName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(row.isOn || !row.questions.isEmpty ? .primary : .secondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .frame(minWidth: nameWidth, idealWidth: nameWidth, maxWidth: .infinity, alignment: .leading)

                    if reminds { time(row.reminder, tight: tight) }
                    if row.isOn {
                        time(row.begins, prominent: true, tight: tight)
                    } else {
                        Text("Off")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .gridColumnAlignment(.trailing)
                    }
                    if asks { questionTime(row.questions, tight: tight) }
                }
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func columnTitle(_ title: String) -> some View {
        Text(title)
            .font(.caption2.weight(.medium))
            .foregroundColor(.secondary)
            .lineLimit(1)
            .fixedSize()
            .gridColumnAlignment(.trailing)
            .accessibilityHidden(true)
    }

    /// Never narrower than its words: a time that could shrink let the grid give each column its header's width,
    /// so "10:42 PM" was cut short beside an empty strip.
    private func time(_ date: Date?, prominent: Bool = false, tight: Bool = false) -> some View {
        Text(date.map { settings.formatDate($0) } ?? "")
            .font((tight ? Font.caption : .footnote).weight(prominent ? .semibold : .regular))
            .monospacedDigit()
            .foregroundColor(.primary)
            .lineLimit(1)
            .fixedSize()
            .gridColumnAlignment(.trailing)
    }

    /// The first question's time, and how many follow it.
    private func questionTime(_ questions: [Date], tight: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            time(questions.first, tight: tight)
            if questions.count > 1 {
                Text("+\(questions.count - 1)")
                    .font(.caption2.weight(.medium))
                    .monospacedDigit()
                    .foregroundColor(.secondary)
            }
        }
        .fixedSize()
        .gridColumnAlignment(.trailing)
    }

    /// The same day, a line for each notification under its prayer.
    private func stacked(_ rows: [Settings.NotificationDayRow]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(rows) { row in
                HStack(alignment: .top, spacing: 12) {
                    symbolSwitch(row)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(row.isOn || !row.questions.isEmpty ? .primary : .secondary)
                            .frame(minHeight: 28)
                        if row.reminder != nil { stackedLine(Self.before) { time(row.reminder) } }
                        stackedLine(Self.onTime) {
                            if row.isOn {
                                time(row.begins, prominent: true)
                            } else {
                                Text("Off").font(.footnote).foregroundColor(.secondary)
                            }
                        }
                        if !row.questions.isEmpty { stackedLine(Self.question) { questionTime(row.questions) } }
                    }
                    .accessibilityHidden(true)
                }
            }
        }
    }

    private func stackedLine<Value: View>(_ title: String, @ViewBuilder value: () -> Value) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.footnote)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            value()
        }
    }

    /// The prayer's symbol: a speaker for the adhan, a bell for the tone, a crossed bell for off; and its switch.
    /// It speaks for the whole line, whose words are drawn for the eye alone.
    private func symbolSwitch(_ row: Settings.NotificationDayRow) -> some View {
        Button {
            settings.hapticFeedback()
            if row.isOn { turnedOffHere.insert(row.name) }
            withAnimation(.easeInOut) { settings.setNotification(!row.isOn, forPrayer: row.name) }
        } label: {
            NotificationMomentSymbol(systemImage: !row.isOn ? "bell.slash" : (row.playsAdhan ? "speaker.wave.2.fill" : "bell.fill"),
                                     sends: row.isOn)
                .padding(.vertical, 5)
                .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(spoken(row))
        .accessibilityValue(row.isOn ? Text("On") : Text("Off"))
        .accessibilityHint("Turns this prayer\u{2019}s notification on or off")
    }

    private func spoken(_ row: Settings.NotificationDayRow) -> String {
        var parts = [row.displayName]
        if let reminder = row.reminder { parts.append("\(Self.before) \(settings.formatDate(reminder))") }
        if row.isOn { parts.append("\(Self.onTime) \(settings.formatDate(row.begins))") }
        if !row.questions.isEmpty {
            parts.append("\(Self.question) \(row.questions.map { settings.formatDate($0) }.joined(separator: ", "))")
        }
        return parts.joined(separator: ". ")
    }
}

/// "Pause for Today", chosen on the Adhan tab, said where the notifications are set: why it is quiet, until when,
/// and the way back. A nagging pause has its own line beside its switch (`NaggingPausedRow`).
private struct PausedNotificationsSection: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    var body: some View {
        let all = settings.pauseEnd(.all)
        let reminders = settings.pauseEnd(.preNotifications)
        if all != nil || reminders != nil {
            Section(header: Text("PAUSED")) {
                if let all {
                    PausedRow(text: String(localized: "Every prayer notification, until \(NaggingPausedRow.words(for: all))")) {
                        settings.resumePause(.all)
                    }
                }
                if let reminders {
                    PausedRow(text: String(localized: "The reminders before prayers, until \(NaggingPausedRow.words(for: reminders))")) {
                        settings.resumePause(.preNotifications)
                    }
                }
            }
        }
    }
}
#endif

/// One prayer's page: what it sends today, its switch, its lead time, (for the five prayers, with a recording
/// chosen) whether its notification calls the adhan, in full or short, and its own nagging. What used to be one
/// of nine identical blocks stacked on Prayer Notifications.
struct PrayerNotificationDetailView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let prayerName: String

    @Binding var preNotificationTime: Int
    @Binding var isNotificationOn: Bool

    private var travelNotificationCaption: String? {
        switch prayerName {
        case "Dhuhr":
            return String(localized: "Also the combined traveling Dhuhr/Asr prayer.")
        case "Maghrib":
            return String(localized: "Also the combined traveling Maghrib/Isha prayer.")
        // The other half of each pair: its own switch rests while traveling, which nothing said
        // (2026-11-25). The one exception is the turn-on between a pair (`travelingGapPrayer`).
        case "Asr":
            return String(localized: "While traveling, Asr arrives with Dhuhr's notification, not on its own.")
        case "Isha":
            return String(localized: "While traveling, Isha arrives with Maghrib's notification, not on its own.")
        default:
            return nil
        }
    }

    /// Only the five daily prayers carry an adhan. Shurooq and the optional times always use the alert
    /// tone (see `prayerNotificationSound`), so they get no adhan controls at all.
    private var adhanSound: ReferenceWritableKeyPath<Settings, Bool>? {
        switch prayerName {
        case "Fajr":    return \.adhanSoundFajr
        case "Dhuhr":   return \.adhanSoundDhuhr
        case "Asr":     return \.adhanSoundAsr
        case "Maghrib": return \.adhanSoundMaghrib
        case "Isha":    return \.adhanSoundIsha
        default:        return nil
        }
    }

    private var shortAdhan: ReferenceWritableKeyPath<Settings, Bool>? {
        switch prayerName {
        case "Fajr":    return \.shortAdhanFajr
        case "Dhuhr":   return \.shortAdhanDhuhr
        case "Asr":     return \.shortAdhanAsr
        case "Maghrib": return \.shortAdhanMaghrib
        case "Isha":    return \.shortAdhanIsha
        default:        return nil
        }
    }

    /// With "Default" chosen there is no recording to play or shorten, so the adhan controls have
    /// nothing to act on and are hidden rather than shown doing nothing.
    private var hasAdhanRecording: Bool { settings.adhanNotificationSound != "default" }

    private func binding(_ keyPath: ReferenceWritableKeyPath<Settings, Bool>) -> Binding<Bool> {
        Binding(get: { settings[keyPath: keyPath] }, set: { settings[keyPath: keyPath] = $0 })
    }

    /// The five prayers can be nagged about; Shurooq and the optional times cannot (nothing is owed then).
    private var isObligatory: Bool { Settings.naggablePrayers.contains(prayerName) }

    var body: some View {
        List {
            Group {
                #if os(iOS)
                if isObligatory {
                    PrayerNotificationDay(prayer: prayerName, notifies: isNotificationOn, lead: preNotificationTime)
                }
                #endif

                Section {
                    SettingsToggle(String(localized: "Notification"), isOn: $isNotificationOn)

                    if isNotificationOn {
                        Stepper(value: $preNotificationTime, in: 0...120, step: 1) {
                            SettingsStepperLabel(title: String(localized: "Remind Before"),
                                                 value: MoreNotificationView.leadText(preNotificationTime))
                        }
                    }

                    // The same three the page above sets for all five, in the same order.
                    if isObligatory {
                        PrayerNaggingRows(prayer: prayerName)
                    }
                } header: {
                    Text("NOTIFICATION").phoneHeader()
                } footer: {
                    let notes = [travelNotificationCaption, PrayerNaggingRows.note(for: prayerName, settings)].compactMap { $0 }
                    if !notes.isEmpty {
                        Text(notes.joined(separator: " "))
                    }
                }

                if isNotificationOn, hasAdhanRecording, let adhanSound {
                    Section(header: Text("SOUND")) {
                        SettingsToggle(String(localized: "Play Adhan"), caption: String(localized: "Off, this prayer gets the alert tone"), isOn: binding(adhanSound))

                        // Nothing to shorten once the adhan itself is off.
                        if settings[keyPath: adhanSound], let shortAdhan {
                            SettingsToggle(String(localized: "Short Adhan"), caption: String(localized: "A brief excerpt, not the first 30 seconds"), isOn: binding(shortAdhan))
                            .settingsDependent()
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(prayerName.prayerDisplay)
    }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: true) {
        SettingsAdhanView(showNotifications: true)
    }
}

#if os(iOS)
// MARK: - Settings-search entries (kept in THIS file, next to the screens they describe)
extension SettingsSearchEntry {
    static let notificationEntries: [SettingsSearchEntry] = sunnahReminderEntries + [
        .init(title: "Notifications", path: "Al-Adhan", keywords: "notification settings alerts permission bell", destination: .notifications),
        .init(title: "Allow Notifications", path: "Notifications", keywords: "all notifications off on master switch mute silence everything turn off disable stop none", destination: .notifications),
        .init(title: "Notification Permission", path: "Notifications", keywords: "allow access permission status sounds badges denied", destination: .notifications),
        .init(title: "Adhan Sound", path: "Notifications", keywords: "athan azan sound mecca madinah preview", destination: .notifications),
        .init(title: "Play Adhan Automatically", path: "Notifications", keywords: "automatic auto play in-app adhan full recording open app five minutes play button offer", destination: .notifications),
        .init(title: "Play in Silent Mode", path: "Notifications", keywords: "silent mode ringer switch mute action button in-app adhan sound", destination: .notifications),
        .init(title: "Alert Tone", path: "Notifications", keywords: "tone chime ding sound reminder alert", destination: .notifications),
        .init(title: "Hijri Calendar Notifications", path: "Notifications", keywords: "islamic events eid ramadan reminders", destination: .notifications),
        .init(title: "Remind a Day Before", path: "Notifications", keywords: "islamic dates day before tomorrow ramadan eid heads up early", destination: .notifications),
        .init(title: "Prayer Reminders & Pre-Notifications", path: "Notifications → Prayer Notifications", keywords: "before minutes early alert all prayers prenotification remind", destination: .notificationsPage(.prayerReminders)),
        .init(title: "Per-Prayer Notifications & Adhan", path: "Notifications → Prayer Notifications", keywords: "per prayer each fajr dhuhr asr maghrib isha own sound short adhan play adhan prenotification duhaa midnight last third", destination: .notificationsPage(.prayerReminders)),
        .init(title: "Today's Notifications", path: "Notifications → Prayer Notifications", keywords: "preview today day schedule times list every prayer notification what will i get hide show", destination: .notificationsPage(.prayerReminders)),
        .init(title: "Nagging Mode", path: "Notifications → Prayer Notifications", keywords: "nag repeat reminders pray on time cascade did you pray tracker deadline window closes midnight isha fajr shurooq struggle lazy miss prayers accountability", destination: .notificationsPage(.naggingMode)),
        .init(title: "Start Nagging", path: "Notifications → Prayer Notifications", keywords: "nag lead start time minutes before hour when begin", destination: .notificationsPage(.naggingMode)),
        .init(title: "Nagging Repeat Interval & Last Calls", path: "Notifications → Prayer Notifications → Nagging Options", keywords: "nag repeat every interval spacing how often frequency last calls final reminders 10 5", destination: .notificationsPage(.naggingOptions)),
        .init(title: "Different Nagging Start for Each Prayer", path: "Notifications → Prayer Notifications", keywords: "nag per prayer custom lead fajr shurooq asr maghrib isha midnight individual", destination: .notificationsPage(.naggingMode)),
        .init(title: "Check In After the Adhan", path: "Notifications → Prayer Notifications → Nagging Options", keywords: "nag follow up after adhan have you prayed yet early start of time beginning reminder later", destination: .notificationsPage(.naggingOptions)),
        .init(title: "Nag Tone & Louder Last Call", path: "Notifications → Prayer Notifications → Nagging Options", keywords: "nag sound tone alarm loud louder final last call escalate chime ring echo takbir", destination: .notificationsPage(.naggingOptions)),
        .init(title: "Add a Verse to the Last Call", path: "Notifications → Prayer Notifications → Nagging Options", keywords: "nag ayah verse quran wording reminder motivation last call", destination: .notificationsPage(.naggingOptions)),
        .init(title: "Pause Nagging", path: "Notifications → Prayer Notifications → Nagging Options", keywords: "pause snooze silence hold sick travel flight day week resume nag", destination: .notificationsPage(.naggingOptions)),
        .init(title: "Show English Meanings", path: "Notifications → Prayer Notifications → More Options", keywords: "english translation meaning sunset dawn midday afternoon night maghrib notification wording name", destination: .notificationsPage(.prayerRemindersMore)),
        .init(title: "Say When Each Prayer Ends", path: "Notifications → Prayer Notifications → More Options", keywords: "end time ends until last time window expires runs out dhuhr asr maghrib isha islamic midnight notification wording", destination: .notificationsPage(.prayerRemindersMore)),
        .init(title: "Isha Ends At", path: "Notifications → Prayer Notifications → More Options", keywords: "isha end time ends islamic midnight fajr dawn until last time night notification wording", destination: .notificationsPage(.prayerRemindersMore)),
    ]

    /// The Sunnah Reminders' entry, where the Quran reader ships (`HAS_QURAN`): Al-Adhan has no such page.
    private static var sunnahReminderEntries: [SettingsSearchEntry] {
        #if HAS_QURAN
        return [.init(title: "Sunnah Reminders (Notifications)", path: "Notifications → Sunnah Reminders", keywords: "al-kahf friday al-mulk sleep muawwidhat hadith reminder", destination: .notificationsPage(.sunnahReminders))]
        #else
        return []
        #endif
    }

    /// The weather's entry, in Al-Islam alone (`HAS_WEATHER`): the companion apps have no switch to find.
    private static var weatherEntries: [SettingsSearchEntry] {
        #if HAS_WEATHER
        return [.init(title: "Weather on the Sky", path: "Prayer Settings → Sky", keywords: "weather temperature temp uv index humidity wind clouds rain snow fog forecast apple weather conditions feels like degrees", destination: .prayerPage(.sky))]
        #else
        return []
        #endif
    }

    static let adhanEntries: [SettingsSearchEntry] = weatherEntries + [
        .init(title: "Prayer Settings", path: "Al-Adhan", keywords: "salah salat times adhan", destination: .prayerSettings),
        .init(title: "Traveling Mode on the Adhan Tab", path: "Prayer Settings → Traveling Mode", keywords: "traveling travel card show hide remove put away qasr home city ask question adhan tab", destination: .prayerPage(.travelingMode)),
        .init(title: "Flight Mode on the Adhan Tab", path: "Prayer Settings → Flight Mode", keywords: "flight plane card show hide remove put away airport ask question adhan tab", destination: .prayerPage(.flightMode)),
        .init(title: "Prayer Tracker on the Adhan Tab", path: "Prayer Settings", keywords: "prayer tracker show hide remove collapse fold put away card streak checklist marks adhan tab", destination: .prayerSettings),
        .init(title: "At a Glance on the Adhan Tab", path: "Prayer Settings", keywords: "at a glance tiles show hide remove collapse fold put away qibla daylight fasting moon distance simple mode adhan tab", destination: .prayerSettings),
        .init(title: "Need a Hand? on the Adhan Tab", path: "Prayer Settings → Help & Tips", keywords: "need a hand help shortcuts questions show hide adhan tab need help praying traveling sky nagging", destination: .helpAndTips(.adhan), isAvailable: { !Settings.shared.hides(.pageHelpDoors) }),
        .init(title: "Prayer Times Layout", path: "Prayer Settings", keywords: "tiles glass filled cards simple grid list split two columns compact rows wrapping layout prayer times view display", destination: .prayerPage(.layout)),
        .init(title: "Countdown Look (Horizon, Dial or None)", path: "Prayer Settings → Layout", keywords: "countdown time left dial ring circle clock solar sun day horizon arc skyline sky plain none look", destination: .prayerPage(.layout)),
        .init(title: "Time Format", path: "Prayer Settings → Time Format", keywords: "time format clock 12 hour 24 hour military time am pm hide show meridiem", destination: .prayerPage(.timeFormat)),
        .init(title: "Traveling Mode (Qasr)", path: "Prayer Settings → Traveling Mode", keywords: "travel shorten combine journey safar 48 miles automatic", destination: .prayerPage(.travelingMode)),
        .init(title: "Show Full Prayers", path: "Prayer Settings → Traveling Mode", keywords: "full prayers qasr shorten combine traveling travel", destination: .prayerPage(.travelingMode)),
        .init(title: "Automatic Traveling Mode", path: "Prayer Settings → Traveling Mode", keywords: "automatic auto detect 48 miles 77 km home city away location turn on by itself", destination: .prayerPage(.travelingMode)),
        .init(title: "Set Home City", path: "Prayer Settings → Traveling Mode", keywords: "home city hometown where i live change home location traveling distance", destination: .prayerPage(.travelingMode)),
        .init(title: "Flight Mode", path: "Prayer Settings → Flight Mode", keywords: "plane airplane aeroplane flying flight in the air prayer times on a plane airport takeoff landing altitude sunset later qibla seat", destination: .prayerPage(.flightMode)),
        .init(title: "Turn On Flight Mode", path: "Prayer Settings → Flight Mode", keywords: "start flight plane flying now gps follow no airport one tap", destination: .prayerPage(.flightMode)),
        .init(title: "Choose Where You Land", path: "Prayer Settings → Flight Mode", keywords: "flight plane airport departure arrival ticket boarding pass destination from to where you land set up", destination: .prayerPage(.flightMode)),
        .init(title: "Turn On Automatically in the Air", path: "Prayer Settings → Flight Mode", keywords: "automatic detect flight mode plane gps speed altitude ask when i am flying turn on by itself airport notification revert", destination: .prayerPage(.flightMode)),
        .init(title: "Pause Flight Mode", path: "Prayer Settings → Flight Mode", keywords: "pause resume end stop turn off flight plane landed", destination: .prayerPage(.flightMode)),
        .init(title: "How Traveling Mode Works", path: "Prayer Settings → Traveling Mode", keywords: "explain why combined dhuhr asr maghrib isha one notification missing asr isha notification qasr jam plane guide learn", destination: .prayerPage(.travelingMode)),
        .init(title: "Optional Prayer Times", path: "Prayer Settings → Optional Prayers", keywords: "duha duhaa islamic midnight last third night tahajjud suhoor", destination: .prayerPage(.optionalPrayers)),
        .init(title: "Include Optional Prayers in Widgets", path: "Prayer Settings → Optional Prayers", keywords: "next prayer countdown widget apple watch complication duha duhaa islamic midnight isha end last third night", destination: .prayerPage(.optionalPrayers)),
        .init(title: "Manual Prayer Offsets", path: "Prayer Settings → Manual Offsets", keywords: "adjust minutes plus minus tune offset", destination: .prayerPage(.manualOffsets)),
        .init(title: "Hijri Date Offset", path: "Prayer Settings → Manual Offsets", keywords: "hijri adjust day moon date calendar", destination: .prayerPage(.manualOffsets)),
        .init(title: "Switch Hijri Date at Maghrib", path: "Prayer Settings → Manual Offsets", keywords: "hijri date sunset maghrib midnight islamic day", destination: .prayerPage(.manualOffsets)),
        .init(title: "Custom Prayer Names", path: "Prayer Settings → Custom Prayer Names", keywords: "rename spelling fadjr salah names", destination: .prayerPage(.customPrayerNames)),
        .init(title: "Transliteration Marks", path: "Prayer Settings → Custom Prayer Names", keywords: "diacritics dots macron letters prayer names zuhr asr isha exact", destination: .prayerPage(.customPrayerNames)),
        .init(title: "Show Sky (Sun Arc, Moon, Stars)", path: "Prayer Settings → Sky", keywords: "sky card sun arc moon phase stars countdown adhan tab", destination: .prayerPage(.sky)),
        .init(title: "Sky Fills the Screen", path: "Prayer Settings → Sky", keywords: "sky whole tab background full screen fill page gradient behind everything glass rows adhan tab color", destination: .prayerPage(.sky)),
        .init(title: "Skyline (Mosque, Pyramids, Palms)", path: "Prayer Settings → Sky", keywords: "skyline scene silhouette mosque pyramids palm trees sun moon horizon widgets", destination: .prayerPage(.sky)),
        .init(title: "Sky Colors", path: "Prayer Settings → Sky → Sky Colors", keywords: "background gradient sunrise sunset theme sky colors", destination: .prayerPage(.skyColors)),
    ]
}
#endif

// MARK: - Time Format

#if os(iOS)
/// The clock every time in the app is written on (`ClockFormat`): the phone's own, or 12 or 24 hours
/// whatever the phone uses, each shown as the same evening time; and whether AM and PM follow it.
struct TimeFormatView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    /// 5:31 in the evening, which every clock writes its own way.
    private static let sample = Calendar.current.date(bySettingHour: 17, minute: 31, second: 0, of: Date()) ?? Date()

    private var hours: ClockFormat.Hours { ClockFormat.Hours(rawValue: settings.clockHours) ?? .automatic }

    var body: some View {
        List {
            Group {
                Section {
                    SettingsChoiceTiles([.init(ClockFormat.Hours.automatic, String(localized: "Automatic")),
                                         .init(.twelve, String(localized: "12-Hour")),
                                         .init(.twentyFour, String(localized: "24-Hour"))],
                                        selected: hours, choose: { settings.clockHours = $0.rawValue }) { hours in
                        time(.init(hours: hours, showsPeriod: settings.clockShowsPeriod))
                    }
                } header: {
                    Text("CLOCK")
                } footer: {
                    Text("Automatic follows your iPhone. Every time in the app follows this, and so do your notifications, widgets and Apple Watch.")
                }

                // A 24-hour clock has no AM or PM to show.
                if ClockFormat.parts(Self.sample, style: .init(hours: hours)).period != nil {
                    Section(header: Text("AM AND PM")) {
                        VStack(alignment: .leading, spacing: 8) {
                            SettingsToggle(String(localized: "Show AM and PM"), isOn: $adhanSettings.clockShowsPeriod)
                            SettingsChoiceTiles([.init(false, String(localized: "Off")), .init(true, String(localized: "On"))]) { shows in
                                time(.init(hours: hours, showsPeriod: shows))
                            }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Time Format")
    }

    private func time(_ style: ClockFormat.Style) -> some View {
        Text(ClockFormat.string(Self.sample, style: style))
            .font(.system(.title3, design: .rounded).weight(.semibold).monospacedDigit())
            .lineLimit(1)
            .frame(minHeight: 44)
    }
}
#endif

// MARK: - Prayer calculation picker (merged from PrayerCalculationListView.swift; PrayerCalculationMethods.swift stays standalone - widgets compile it too)

/// The calculation-method picker: a searchable list, one row per method, each showing the angles it actually
/// uses. Built like `ReciterListView` on purpose - it is the same shape of problem (a long list of named
/// options where the user is hunting for one), and it deserves the same affordances.
///
/// It replaced a wheel `Picker`, which could show neither the angles nor a search field, and which offered
/// only the dozen methods the Adhan package's enum happened to contain.
struct PrayerCalculationListView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Prayer times and the location publish from `LiveState`, not `Settings` (see its comment).
    @ObservedObject private var live = LiveState.shared

    @State private var searchText = ""
    #if os(iOS)
    /// Fajr and Isha today by every method, for the pictures and beside each method's name.
    @State private var methodDay: MethodDay?

    /// What those times depend on, the chosen method aside: every method's are worked out together.
    private var methodDayKey: String {
        let place = live.currentLocation.map { "\($0.latitude),\($0.longitude)" } ?? ""
        return "\(place)|\(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970)|\(settings.highLatitudeRule)|\(settings.customFajrAngle)|\(settings.customIshaAngle)|\(settings.offsetFajr)|\(settings.offsetSunrise)|\(settings.offsetMaghrib)|\(settings.offsetIsha)"
    }

    @ViewBuilder
    private var picturesSection: some View {
        if let methodDay, let method = selectedID == PrayerCalculationCatalog.customID ? customMethod : PrayerCalculationCatalog.method(id: selectedID) {
            Section(header: Text("TODAY, BY YOUR METHOD")) {
                CalculationPictures(day: methodDay, method: method)
            }
        }
    }
    #endif

    private var customMethod: PrayerCalculationMethod {
        PrayerCalculationCatalog.custom(
            fajrAngle: settings.customFajrAngle,
            ishaAngle: settings.customIshaAngle
        )
    }

    private var selectedID: String {
        settings.canonicalPrayerCalculationMethod(settings.prayerCalculation)
    }

    private func normalized(_ value: String) -> String {
        value.foldedForLatinSearch
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var query: String { normalized(searchText) }
    private var isSearching: Bool { !query.isEmpty }

    /// Name, region and angles are all searchable: people look for "Karachi", for "Malaysia", and for "18".
    private func matches(_ method: PrayerCalculationMethod) -> Bool {
        guard isSearching else { return true }
        let haystack = [method.name, method.region ?? "", method.angleSummary, method.id]
            .map(normalized)
            .joined(separator: " ")
        return haystack.containsAny(of: LatinSpelling.alternatives(of: query))
    }

    private var results: [PrayerCalculationMethod] {
        PrayerCalculationCatalog.methods.filter(matches)
    }

    var body: some View {
        List {
            Group {
                automaticSection

                if isSearching {
                    searchResultsBanner

                    if results.isEmpty && !matches(customMethod) {
                        EmptyStateView("No calculation methods matched your search.", symbol: "magnifyingglass", size: .page)
                    } else {
                        ForEach(results) { methodRow($0) }
                        if matches(customMethod) { customSection }
                    }
                } else {
                    // Above the methods (2026-11-25): the madhab is one switch, and it sat under a
                    // list of twenty methods, three screens down.
                    madhabAndHighLatitudeSection

                    #if os(iOS)
                    picturesSection
                    #endif

                    Section(header: Text("METHODS")) {
                        ForEach(PrayerCalculationCatalog.methods) { methodRow($0) }
                    }

                    // Custom angles stay on screen while they are the method in use, whatever the
                    // switch says: a method the screen cannot show is a method nobody can change.
                    if settings.advanced(.prayerCalculation) || selectedID == PrayerCalculationCatalog.customID {
                        customSection
                    }
                    if settings.advanced(.prayerCalculation) {
                        explanationSection
                    }
                    // The custom angles drop out of the caption while custom IS the method in use:
                    // they are on screen already, so naming them as hidden reads as a lie.
                    AdvancedSettingsSection(
                        screen: .prayerCalculation,
                        hides: selectedID == PrayerCalculationCatalog.customID
                            ? String(localized: "the high latitude rule and the notes on angles")
                            : String(localized: "the custom method with its own Fajr and Isha angles, the high latitude rule and the notes on angles"))
                }
            }
            .themedListRowBackground()
        }
        .navigationTitle("Prayer Calculation")
        #if os(iOS)
        .task(id: methodDayKey) {
            if let made = await MethodDay.make(settings: settings, custom: customMethod) { methodDay = made }
        }
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it. With the bar first, the
        // Now Playing player landed UNDER it (Abu, 2026-10-07). The Quran tab's order is the same.
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: $searchText.animation(.easeInOut), placeholder: String(localized: "Search methods"))
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #elseif os(watchOS)
        .searchable(text: $searchText.animation(.easeInOut), prompt: Text("Search"))
        #endif
        #if os(watchOS)
        // The watch has no floating bottom bar to order against, so it is styled here.
        .applyConditionalListStyle()
        #endif
    }

    private var automaticSection: some View {
        Section(header: Text("AUTOMATIC").phoneHeader()) {
            SettingsToggle(String(localized: "Choose Automatically"), caption: String(localized: "The method customary where you are"), isOn: $adhanSettings.calculationAutomatic)
        }
    }

    private var searchResultsBanner: some View {
        HStack(spacing: 10) {
            Text("Search Results")
            Spacer()
            Text("\(results.count + (matches(customMethod) ? 1 : 0))")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(settings.accentColor.color)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .contentSurface()
                .padding(.vertical, -16)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.secondary)
    }

    private func methodRow(_ method: PrayerCalculationMethod) -> some View {
        let isSelected = selectedID == method.id

        return VStack(alignment: .leading, spacing: WatchMetric.pick(4, watch: 0)) {
            HStack {
                HighlightedSnippet(
                    source: method.name,
                    term: searchText,
                    font: WatchMetric.pick(Font.subheadline, watch: Font.caption2).weight(.semibold),
                    accent: settings.accentColor.color,
                    fg: isSelected ? settings.accentColor.color : .primary
                )

                Spacer(minLength: 8)

                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
                    .opacity(isSelected ? 1 : 0)
            }

            if let region = method.region {
                SettingsCaption(region)
                    .padding(.vertical, WatchMetric.pick(2, watch: 0))
            }

            // The name leads, as on every other row, then who uses it: that is what tells twenty names
            // apart. The angles and what they come to today are the detail under it (they led the row
            // until 2026-12-23, so a list of names opened with a column of gray pills).
            #if os(iOS)
            BesideOrBelow(spacing: 12) {
                Text(method.angleSummary)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            } value: {
                // One view whether or not the minutes are in yet: the layout asks for exactly two.
                ZStack {
                    if let times = methodDay?.times[method.id] {
                        Text(verbatim: "\(ClockFormat.string(times.fajr)) · \(ClockFormat.string(times.isha))")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? settings.accentColor.color : .secondary)
                            .accessibilityLabel(Text(verbatim: "\("Fajr".prayerDisplay) \(ClockFormat.spoken(times.fajr)), \("Isha".prayerDisplay) \(ClockFormat.spoken(times.isha))"))
                    }
                }
            }
            .padding(.top, 2)
            #else
            SettingsCaption(method.angleSummary)
            #endif
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture {
            settings.hapticFeedback()
            withAnimation(.easeInOut) {
                settings.setPrayerCalculationManually(method.id)
            }
        }
    }

    @ViewBuilder
    private var customSection: some View {
        Section {
            methodRow(customMethod)

            // Only editable while the custom method is the one in use - otherwise these steppers would be
            // silently adjusting angles that nothing is computing with.
            if selectedID == PrayerCalculationCatalog.customID {
                Stepper(value: $adhanSettings.customFajrAngle, in: 8...25, step: 0.5) {
                    SettingsStepperLabel(title: String(localized: "Fajr Angle"),
                                         value: IshaRule.degrees(settings.customFajrAngle))
                }

                Stepper(value: $adhanSettings.customIshaAngle, in: 8...25, step: 0.5) {
                    SettingsStepperLabel(title: String(localized: "Isha Angle"),
                                         value: IshaRule.degrees(settings.customIshaAngle))
                }
            }
        } header: {
            Text("CUSTOM")
        } footer: {
            if selectedID == PrayerCalculationCatalog.customID {
                Text("Only set your own angles if you know the values your local mosque uses. A wrong angle means praying at the wrong time.")
            }
        }
    }

    #if os(iOS)
    /// Today's Asr by the majority's shadow length and by the Hanafi one.
    private var asrTimes: (standard: Date, hanafi: Date)? {
        guard let inUse = settings.getPrayerTimes(for: Date(), fullPrayers: true)?.first(where: { $0.nameTransliteration == "Asr" })?.time,
              let other = settings.otherMadhabAsrTime(onSameDayAs: Date()) else { return nil }
        return settings.hanafiMadhab ? (standard: other, hanafi: inUse) : (standard: inUse, hanafi: other)
    }
    #endif

    /// The madhab + high-latitude controls. They lived inline on the PARENT settings screen (twice
    /// orphaned in refactors); they belong here with the rest of the calculation choices - and the
    /// settings-search index deep-links "hanafi"/"high latitude" to this screen.
    private var madhabAndHighLatitudeSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                SettingsToggle(String(localized: "Hanafi Calculation for Asr"), caption: String(localized: "A later Asr, as the Hanafi madhab holds"), isOn: $adhanSettings.hanafiMadhab)

                // Today's Asr each way, under the switch that moves it.
                #if os(iOS)
                if let asr = asrTimes {
                    SettingsChoiceTiles([.init(false, String(localized: "Off")), .init(true, String(localized: "On"))]) { hanafi in
                        Text(ClockFormat.string(hanafi ? asr.hanafi : asr.standard))
                            .font(.system(.title3, design: .rounded).weight(.semibold).monospacedDigit())
                            .lineLimit(1)
                            .frame(minHeight: 44)
                    }
                }
                #endif
            }

            if settings.advanced(.prayerCalculation) {
                Picker("High Latitude Rule", selection: $adhanSettings.highLatitudeRule) {
                    Section {
                        ForEach(Settings.highLatitudeRuleOptions, id: \.self) { option in
                            Text(option.localizedDisplay).tag(option)
                        }
                    } header: {
                        Text("High Latitude Rule")
                            .foregroundStyle(.secondary)
                    }
                }
                .onChange(of: settings.highLatitudeRule) { _ in settings.hapticFeedback() }
            }
        } header: {
            Text(settings.advanced(.prayerCalculation) ? String(localized: "MADHAB & HIGH LATITUDE") : String(localized: "MADHAB"))
                .phoneHeader()
        } footer: {
            if settings.advanced(.prayerCalculation) {
                Text(highLatitudeRuleCaption)
            }
        }
    }

    private var highLatitudeRuleCaption: String {
        // Not merely a high-latitude concern: on a short summer night the rule can shift Fajr and Isha as far
        // south as Cairo (~30°N). Only in winter, or near the equator, does the choice make no difference.
        var caption = String(localized: "When the night is short, the sun never sinks low enough for the twilight that defines Fajr and Isha, so they are estimated. This matters most far from the equator, but can shift summer times at any latitude.")
        if let location = live.currentLocation, location.latitude != 1000, location.longitude != 1000 {
            caption = String(localized: "\(caption) Automatic uses \(settings.recommendedHighLatitudeRuleLabel(atLatitude: location.latitude)) in \(location.displayCity).")
        }
        return caption
    }

    private var explanationSection: some View {
        Section(header: Text("ABOUT THESE ANGLES")) {
            SettingsCaption(String(localized: "Fajr begins at true dawn and Isha at nightfall. Neither is a clock time: both are defined by how far the sun has sunk below the horizon, and the bodies below differ on where exactly to draw that line. A larger angle means an earlier Fajr and a later Isha."))
                .padding(.vertical, 2)

            SettingsCaption(String(localized: "Umm Al-Qura and Qatar use a fixed interval after Maghrib for Isha instead of an angle, because at their latitude the twilight is consistent enough for a clock to be reliable."))
                .padding(.vertical, 2)

            SettingsCaption(String(localized: "Use the method your local mosque uses. If you do not know it, leave this on automatic."))
                .padding(.vertical, 2)
        }
    }
}

#if os(iOS)
// MARK: - Settings-search entries (kept in THIS file, next to the screen they describe)
extension SettingsSearchEntry {
    static let prayerCalculationEntries: [SettingsSearchEntry] = [
        .init(title: "Prayer Calculation Method", path: "Prayer Settings → Prayer Calculation", keywords: "method angles isna mwl muslim world league egypt karachi umm al-qura makkah moonsighting jakim malaysia brunei singapore indonesia turkey diyanet automatic country", destination: .prayerPage(.prayerCalculation)),
        .init(title: "Custom Calculation Angles", path: "Prayer Settings → Prayer Calculation", keywords: "fajr angle isha angle degrees custom", destination: .prayerPage(.prayerCalculation), advanced: true),
        .init(title: "High Latitude Rule", path: "Prayer Settings → Prayer Calculation", keywords: "midnight seventh night twilight northern latitude", destination: .prayerPage(.prayerCalculation), advanced: true),
        .init(title: "Hanafi Madhab (Asr Time)", path: "Prayer Settings → Prayer Calculation", keywords: "asr later shadow madhhab school shafi", destination: .prayerPage(.prayerCalculation)),
    ]
}
#endif

